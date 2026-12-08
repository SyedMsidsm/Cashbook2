import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../core/phone_tools.dart';
import 'categories.dart';

/// A backup is one .zip file: `data.json` with the accounts, entries, items,
/// repeats and categories, and the bill photos under `photos/`. Old searches, the PIN
/// and the settings stay on the phone (spec §6).

const _appId = 'com.abulhasan.cashbook';
const _format = 5;

/// Backups made before the bin, transfers and Cash Calculator still restore.
const _oldestFormat = 1;

/// Each table and the only columns a backup may fill, parents first.
const _tables = {
  'account_groups': ['id', 'name', 'sort_order'],
  'accounts': [
    'id', 'name', 'sort_order', 'created', 'deleted_at', 'group_id', //
    'pin_order', 'color', 'icon',
  ],
  'repeats': [
    'id', 'account_id', 'type', 'amount_paise', 'description', 'notes', //
    'every', 'month_day', 'next_at', 'paused', 'created', 'changed',
  ],
  'entries': [
    'id', 'account_id', 'type', 'amount_paise', 'at', //
    'description', 'notes', 'created', 'changed', 'deleted_at', //
    'transfer_id', 'repeat_id',
  ],
  'entry_items': ['id', 'entry_id', 'name', 'amount_paise'],
  'entry_photos': ['id', 'entry_id', 'file_path'],
  'categories': ['id', 'type', 'name', 'sort_order'],
  'cash_count': ['value', 'count'],
};

/// A photo's name is only ever a plain file name.
final _photoName = RegExp(r'^[A-Za-z0-9_-][A-Za-z0-9_.-]*$');

/// One transaction, so the tables agree with each other.
Future<Map<String, List<Map<String, Object?>>>> _rows(Database db) =>
    db.transaction(
      (txn) async => {
        for (final table in _tables.keys)
          table: await txn.query(
            table,
            orderBy: table == 'cash_count' ? 'value' : 'id',
          ),
      },
    );

/// Changes whenever anything a backup holds changes.
Future<String> backupSignature(Database db, BillPhotos photos) async {
  final data = await _rows(db);
  final there = [
    for (final row in data['entry_photos']!)
      photos.file(row['file_path']! as String).existsSync(),
  ];
  return '${sha256.convert(utf8.encode(jsonEncode([data, there])))}';
}

/// "Cash Book backup 2026-11-30 1405.zip"
String backupFileName(DateTime now) {
  String two(int n) => '$n'.padLeft(2, '0');
  return 'Cash Book backup ${now.year}-${two(now.month)}-${two(now.day)} '
      '${two(now.hour)}${two(now.minute)}.zip';
}

/// Writes the backup to [path].
Future<void> writeBackup(
  Database db,
  BillPhotos photos,
  String path,
  DateTime now,
) async {
  final data = await _rows(db);
  final output = OutputFileStream(path);
  final zip = ZipEncoder()..startEncode(output);
  try {
    zip.add(
      ArchiveFile.string(
        'data.json',
        jsonEncode({
          'app': _appId,
          'format': _format,
          'made': now.millisecondsSinceEpoch,
          ...data,
        }),
      ),
    );
    // Photos are read one at a time, so many of them don't fill the memory.
    // A photo file that has gone missing is left out, not a reason to fail.
    for (final row in data['entry_photos']!) {
      final name = row['file_path']! as String;
      final file = photos.file(name);
      if (!file.existsSync()) continue;
      zip.add(
        ArchiveFile.stream('photos/$name', InputFileStream(file.path))
          // JPEGs do not get smaller.
          ..compression = CompressionType.none,
      );
    }
    zip.endEncode();
  } finally {
    output.closeSync();
  }
}

/// What a chosen backup holds. Throws [FormatException] if the file is not a
/// whole backup of this app.
typedef Backup = ({
  int format,
  DateTime made,
  Map<String, List<Map<String, Object?>>> tables,
});

Backup _read(Archive zip) {
  final data = zip.findFile('data.json');
  if (data == null) throw const FormatException('no data');
  final json = jsonDecode(utf8.decode(data.content));
  final format = json is Map ? json['format'] : null;
  if (json is! Map ||
      json['app'] != _appId ||
      format is! int ||
      format < _oldestFormat ||
      format > _format) {
    throw const FormatException('not a backup of this app');
  }
  final tables = <String, List<Map<String, Object?>>>{};
  for (final MapEntry(key: table, value: columns) in _tables.entries) {
    // Old backups have no Cash Calculator (1) or repeat entries (1 and 2) or groups (1 to 3).
    final missing =
        (format == 1 && table == 'cash_count') ||
        (format < 3 && table == 'repeats') ||
        (format < 4 && table == 'account_groups');
    final rows = missing ? const [] : json[table];
    if (rows is! List) throw FormatException('no $table');
    tables[table] = [
      for (final row in rows)
        if (row is Map)
          {for (final column in columns) column: row[column]}
        else
          throw FormatException('bad $table'),
    ];
  }
  for (final row in tables['entry_photos']!) {
    final name = row['file_path'];
    if (name is! String || !_photoName.hasMatch(name)) {
      throw const FormatException('bad photo name');
    }
  }
  final made = json['made'];
  final live = tables['accounts']!.where((a) => a['deleted_at'] == null);
  if (live.isEmpty || made is! int) {
    throw const FormatException('empty backup');
  }
  return (
    format: format,
    made: DateTime.fromMillisecondsSinceEpoch(made),
    tables: tables,
  );
}

Future<T> _open<T>(String path, Future<T> Function(Archive) use) async {
  final input = InputFileStream(path);
  try {
    final Archive zip;
    try {
      zip = ZipDecoder().decodeStream(input);
    } catch (_) {
      throw const FormatException('not a zip file');
    }
    return await use(zip);
  } finally {
    input.closeSync();
  }
}

/// Looks inside a backup without changing anything.
Future<Backup> readBackup(String path) =>
    _open(path, (zip) async => _read(zip));

/// Replaces everything in the app with the backup at [path]: all of it or, if
/// anything is wrong, nothing.
Future<void> restoreBackup(Database db, BillPhotos photos, String path) =>
    _open(path, (zip) async {
      final backup = _read(zip);
      final tables = backup.tables;
      final wanted = {
        for (final row in tables['entry_photos']!) row['file_path']! as String,
      };
      // The photos come in first, beside the old ones, so that the entries
      // never point at a photo that is not there yet.
      final added = <String>[];
      try {
        photos.folder.createSync(recursive: true);
        for (final name in wanted) {
          final packed = zip.findFile('photos/$name');
          final file = photos.file(name);
          if (packed == null) continue;
          if (file.existsSync() && file.lengthSync() == packed.size) continue;
          if (!file.existsSync()) added.add(name);
          final out = OutputFileStream(file.path);
          try {
            packed.writeContent(out);
          } finally {
            out.closeSync();
          }
        }
        await db.transaction((txn) async {
          for (final table in _tables.keys.toList().reversed) {
            await txn.delete(table);
          }
          for (final table in _tables.keys) {
            for (final row in tables[table]!) {
              await txn.insert(table, row);
            }
          }
          if (backup.format == 1) await keepPastNames(txn);
        });
      } catch (_) {
        photos.delete(added);
        rethrow;
      }
      // Now the old photos that the backup does not use can go.
      try {
        photos.delete([
          for (final file in photos.folder.listSync().whereType<File>())
            if (!wanted.contains(file.uri.pathSegments.last))
              file.uri.pathSegments.last,
        ]);
      } on FileSystemException {
        // Only wasted space.
      }
    });
