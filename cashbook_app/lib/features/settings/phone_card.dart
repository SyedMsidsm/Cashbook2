import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/phone_link.dart';
import '../../core/phone_tools.dart';
import '../../data/drive_snapshot.dart';
import '../../l10n/app_localizations.dart';
import 'busy_card.dart';
import 'drive_restore_screen.dart';
import 'restore_flow.dart';

/// The backup in a folder on the phone (spec 3.8): choose the folder once,
/// then every night, plus Back up now and Restore.
class PhoneCard extends StatefulWidget {
  const PhoneCard({
    super.key,
    required this.db,
    required this.tools,
    required this.now,
    required this.status,
    required this.onChanged,
  });
  final Database db;
  final PhoneTools tools;
  final DateTime Function() now;
  final PhoneStatus status;

  /// Called after the folder changes, so the screen reads the status again.
  final VoidCallback onChanged;

  @override
  State<PhoneCard> createState() => _PhoneCardState();
}

class _PhoneCardState extends State<PhoneCard> with Busy {
  String? _problem;

  PhoneLink get _phone => widget.tools.phoneFolder;

  Future<String> _copy({bool always = false}) => work(
    () =>
        refreshSnapshot(widget.db, widget.tools, widget.now(), always: always),
  );

  Future<void> _try(Future<void> Function() job) => whileBusy(() async {
    setState(() => _problem = null);
    final t = AppL10n.of(context);
    try {
      await job();
    } on PlatformException {
      if (mounted) setState(() => _problem = t.phoneFolderProblem);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _problem = t.backupFailed);
    }
    widget.onChanged();
  });

  Future<void> _choose() => _try(() async {
    final path = await _copy(always: true);
    await _phone.pickFolder(path);
  });

  Future<void> _backUp() => _try(() async {
    final t = AppL10n.of(context);
    final path = await _copy(always: true);
    await work(() => _phone.backUpNow(path));
    if (mounted) sayInSettings(context, t.phoneFolderSaved);
  });

  Future<void> _restore() async {
    final restored = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            DriveRestoreScreen(db: widget.db, tools: widget.tools, phone: true),
      ),
    );
    if (restored == true && mounted) await closeAfterRestore(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final s = widget.status;
    final problem =
        _problem ??
        (s.folder != null && s.problem ? t.phoneFolderProblem : null);
    return busyCard(
      title: t.phoneFolderTitle,
      children: [
        Text(t.phoneFolderHelp),
        Text(
          s.folder == null ? t.phoneFolderNone : s.folder!,
          key: const Key('phone-folder'),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        if (s.folder != null)
          Text(
            s.last == null
                ? t.neverBackedUp
                : t.lastBackup(backupTime(s.last!)),
            key: const Key('phone-last'),
          ),
        if (problem != null)
          Text(
            problem,
            key: const Key('phone-problem'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        mainButton(
          'phone-choose',
          s.folder == null ? t.phoneFolderChoose : t.phoneFolderChange,
          Icons.folder_open_outlined,
          _choose,
        ),
        if (s.folder != null) ...[
          mainButton(
            'phone-now',
            t.phoneFolderBackUp,
            Icons.save_alt_outlined,
            _backUp,
          ),
          quietButton(
            'phone-restore',
            t.phoneFolderRestore,
            Icons.restore,
            _restore,
          ),
        ],
      ],
    );
  }
}
