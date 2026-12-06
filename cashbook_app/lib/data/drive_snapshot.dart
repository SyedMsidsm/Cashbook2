import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

import '../core/phone_tools.dart';
import 'backup.dart';

/// The copy of the cash book that the night job sends to Drive. It is made
/// when he leaves the app, because the night job runs without the app.
const _signatureKey = 'snapshot_signature';
const _store = FlutterSecureStorage();

/// The copy being made right now, if any.
Future<void>? _running;

/// Brings the copy up to date and returns where it is. Nothing is rewritten if
/// nothing changed, unless [always]. Only one runs at a time.
Future<String> refreshSnapshot(
  Database db,
  PhoneTools tools,
  DateTime now, {
  bool always = false,
}) async {
  while (_running != null) {
    await _running;
  }
  final job = _refresh(db, tools, now, always);
  _running = job.then((_) {}, onError: (_) {});
  try {
    return await job;
  } finally {
    _running = null;
  }
}

Future<String> _refresh(
  Database db,
  PhoneTools tools,
  DateTime now,
  bool always,
) async {
  final path = await tools.snapshotPath();
  final file = File(path);
  final photos = await tools.billPhotos();
  final signature = await backupSignature(db, photos);
  // Beside the copy, so the night job can tell whether it already sent it.
  final mark = File('$path.sig');
  if (!always &&
      file.existsSync() &&
      await _store.read(key: _signatureKey) == signature) {
    if (!mark.existsSync()) mark.writeAsStringSync(signature);
    return path;
  }
  file.parent.createSync(recursive: true);
  // Written beside the old one first, so a half-made copy is never sent.
  final fresh = '$path.new';
  await writeBackup(db, photos, fresh, now);
  // No mark while the copy is being swapped: then the night job sends it.
  if (mark.existsSync()) mark.deleteSync();
  File(fresh).renameSync(path);
  mark.writeAsStringSync(signature);
  await _store.write(key: _signatureKey, value: signature);
  return path;
}

/// Removes the copy, for when Drive is no longer connected.
Future<void> dropSnapshot(PhoneTools tools) async {
  final path = await tools.snapshotPath();
  for (final file in [File(path), File('$path.sig')]) {
    if (file.existsSync()) file.deleteSync();
  }
  await _store.delete(key: _signatureKey);
}
