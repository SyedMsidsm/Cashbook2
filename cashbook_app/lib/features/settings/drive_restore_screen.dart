import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/drive_link.dart';
import '../../core/phone_tools.dart';
import '../../l10n/app_localizations.dart';
import 'busy_card.dart';
import 'restore_flow.dart';

/// The backups in his Drive, newest first. A tap fetches one and asks before
/// it replaces anything. Closes with true after a restore.
class DriveRestoreScreen extends StatefulWidget {
  const DriveRestoreScreen({
    super.key,
    required this.db,
    required this.tools,
    this.phone = false,
  });
  final Database db;
  final PhoneTools tools;

  /// True for the backups in his folder on the phone, not in Drive.
  final bool phone;

  @override
  State<DriveRestoreScreen> createState() => _DriveRestoreScreenState();
}

class _DriveRestoreScreenState extends State<DriveRestoreScreen> with Busy {
  List<DriveBackup>? _backups;
  String? _problem;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  void _tell(PlatformException e) {
    if (mounted) {
      final t = AppL10n.of(context);
      setState(
        () => _problem = widget.phone
            ? t.phoneFolderProblem
            : driveProblem(t, e.code),
      );
    }
  }

  Future<void> _load() async {
    setState(() => _problem = null);
    try {
      final backups = widget.phone
          ? await widget.tools.phoneFolder.list()
          : await widget.tools.drive.list();
      if (mounted) setState(() => _backups = backups);
    } on PlatformException catch (e) {
      _tell(e);
    }
  }

  Future<void> _restore(DriveBackup backup) async {
    var changed = false;
    await whileBusy(() async {
      setState(() => _problem = null);
      try {
        final folder = await widget.tools.shareFolder();
        final path = '${folder.path}/from-drive.zip';
        await work(
          () => widget.phone
              ? widget.tools.phoneFolder.download(backup.id, path)
              : widget.tools.drive.download(backup.id, path),
        );
        if (!mounted) return;
        changed = await askAndRestore(
          context,
          db: widget.db,
          tools: widget.tools,
          path: path,
          work: work,
        );
        // The fetched file holds his entries: it does not stay.
        await widget.tools.shareFolder();
      } on PlatformException catch (e) {
        _tell(e);
      }
    });
    if (!changed || !mounted) return;
    // Lets Back work again before leaving.
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) Navigator.pop(context, true);
  }

  static String _size(int bytes) => bytes >= 1024 * 1024
      ? '${bytes ~/ (1024 * 1024)} MB'
      : '${(bytes / 1024).ceil()} KB';

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final backups = _backups;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.phone ? t.phoneFolderRestore : t.driveRestore,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(8),
            children: [
              if (working || (backups == null && _problem == null))
                const LinearProgressIndicator(),
              if (_problem != null) ...[
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(
                    _problem!,
                    style: TextStyle(
                      fontSize: 16,
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
                if (backups == null)
                  TextButton(onPressed: _load, child: Text(t.tryAgain)),
              ],
              if (backups != null && backups.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.phone ? t.phoneFolderEmpty : t.driveEmpty,
                    textAlign: TextAlign.center,
                  ),
                ),
              for (final backup in backups ?? const <DriveBackup>[])
                Card(
                  child: ListTile(
                    key: Key('drive-${backup.id}'),
                    title: Text(backupTime(backup.made)),
                    subtitle: Text(_size(backup.size)),
                    trailing: const Icon(Icons.restore),
                    onTap: busy ? null : () => _restore(backup),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
