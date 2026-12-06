import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/drive_link.dart';
import '../../core/phone_tools.dart';
import '../../data/drive_snapshot.dart';
import '../../l10n/app_localizations.dart';
import 'busy_card.dart';
import 'drive_restore_screen.dart';
import 'restore_flow.dart';

/// The Google Drive backup, as in Abul Hasan's Diary: connect once, then every
/// night, plus Back up now and Restore.
class DriveCard extends StatefulWidget {
  const DriveCard({
    super.key,
    required this.db,
    required this.tools,
    required this.now,
  });
  final Database db;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<DriveCard> createState() => _DriveCardState();
}

class _DriveCardState extends State<DriveCard> with Busy {
  DriveStatus? _status;

  /// What went wrong just now.
  String? _problem;

  DriveLink get _drive => widget.tools.drive;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final status = await _drive.status();
    if (mounted) setState(() => _status = status);
  }

  /// Runs a Drive job and tells him what went wrong with it.
  Future<void> _try(Future<void> Function() job) => whileBusy(() async {
    setState(() => _problem = null);
    try {
      await job();
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => _problem = driveProblem(AppL10n.of(context), e.code));
      }
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _problem = AppL10n.of(context).backupFailed);
    }
    await _read();
  });

  /// Returns once he is connected, or not.
  Future<void> _connectNow() async {
    // The copy for the first night is made straight away.
    final path = await work(
      () =>
          refreshSnapshot(widget.db, widget.tools, widget.now(), always: true),
    );
    if (!await _drive.connect(path)) await dropSnapshot(widget.tools);
  }

  Future<void> _connect() => _try(_connectNow);

  Future<void> _change() => _try(() async {
    await _drive.disconnect();
    await dropSnapshot(widget.tools);
    await _connectNow();
  });

  Future<void> _backUp() => _try(() async {
    final t = AppL10n.of(context);
    await work(() async {
      final path = await refreshSnapshot(
        widget.db,
        widget.tools,
        widget.now(),
        always: true,
      );
      await _drive.backupNow(path);
    });
    if (mounted) sayInSettings(context, t.driveSaved);
  });

  Future<void> _restore() async {
    final restored = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => DriveRestoreScreen(db: widget.db, tools: widget.tools),
      ),
    );
    if (restored == true && mounted) await closeAfterRestore(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final status = _status;
    final connected = status?.connected ?? false;
    final last = status?.lastSuccess;
    // A night's failure stays on show until a backup works again.
    final problem =
        _problem ??
        (connected && status?.problem != null
            ? driveProblem(t, status!.problem!)
            : null);
    const bold = TextStyle(fontWeight: FontWeight.w700);
    return busyCard(
      title: t.driveBackup,
      children: [
        Text(t.driveHelp),
        if (status != null)
          Text(
            !connected
                ? t.driveNone
                : t.driveConnected(status.account ?? t.googleAccount),
            key: const Key('drive-account'),
            style: bold,
          ),
        if (connected)
          Text(
            last == null ? t.neverBackedUp : t.lastBackup(backupTime(last)),
            key: const Key('drive-last'),
          ),
        if (problem != null)
          Text(
            problem,
            key: const Key('drive-problem'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        if (status != null && !connected)
          mainButton('drive-connect', t.driveConnect, Icons.link, _connect),
        if (connected) ...[
          mainButton(
            'drive-now',
            t.backUpNow,
            Icons.cloud_upload_outlined,
            _backUp,
          ),
          quietButton(
            'drive-restore',
            t.driveRestore,
            Icons.cloud_download_outlined,
            _restore,
          ),
          quietButton(
            'drive-change',
            t.changeAccount,
            Icons.switch_account_outlined,
            _change,
          ),
          // Samsung phones often stop apps at night.
          Text(t.batteryHelp),
          quietButton(
            'battery',
            t.batterySettings,
            Icons.battery_saver_outlined,
            () => _try(_drive.batterySettings),
          ),
        ],
      ],
    );
  }
}
