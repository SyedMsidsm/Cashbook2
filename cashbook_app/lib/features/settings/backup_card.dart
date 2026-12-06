import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/phone_tools.dart';
import '../../data/backup.dart';
import '../../l10n/app_localizations.dart';
import 'busy_card.dart';
import 'restore_flow.dart';

const _lastKey = 'last_backup';
const _store = FlutterSecureStorage();

/// A backup as a file: saved with the phone's own Save screen, and restored
/// from a file he picks. No account and no internet are needed.
class BackupCard extends StatefulWidget {
  const BackupCard({
    super.key,
    required this.db,
    required this.tools,
    required this.now,
  });
  final Database db;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends State<BackupCard> with Busy {
  DateTime? _last;

  @override
  void initState() {
    super.initState();
    _store.read(key: _lastKey).then((value) {
      final ms = int.tryParse(value ?? '');
      if (ms != null && mounted) {
        setState(() => _last = DateTime.fromMillisecondsSinceEpoch(ms));
      }
    });
  }

  Future<void> _save() => whileBusy(() async {
    final t = AppL10n.of(context);
    try {
      final now = widget.now();
      final folder = await widget.tools.shareFolder();
      final name = backupFileName(now);
      final path = '${folder.path}/$name';
      await work(
        () async =>
            writeBackup(widget.db, await widget.tools.billPhotos(), path, now),
      );
      final saved = await widget.tools.saveCopy(path, name);
      // The copy inside the app has done its job.
      await widget.tools.shareFolder();
      if (!saved) return;
      await _store.write(key: _lastKey, value: '${now.millisecondsSinceEpoch}');
      if (!mounted) return;
      setState(() => _last = now);
      sayInSettings(context, t.backupSaved);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) sayInSettings(context, t.backupFailed);
    }
  });

  Future<void> _restore() async {
    var changed = false;
    await whileBusy(() async {
      final path = await widget.tools.pickPath();
      if (path == null || !mounted) return;
      changed = await askAndRestore(
        context,
        db: widget.db,
        tools: widget.tools,
        path: path,
        work: work,
      );
    });
    if (changed && mounted) await closeAfterRestore(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final last = _last;
    return busyCard(
      title: t.fileBackup,
      children: [
        Text(t.fileBackupHelp),
        Text(
          last == null ? t.neverSaved : t.lastSaved(backupTime(last)),
          key: const Key('last-backup'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        quietButton('back-up', t.saveACopy, Icons.save_alt, _save),
        quietButton('restore', t.restoreFile, Icons.restore, _restore),
      ],
    );
  }
}
