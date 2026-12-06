import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/phone_link.dart';
import '../../core/phone_tools.dart';
import '../../data/drive_snapshot.dart';
import '../../l10n/app_localizations.dart';
import 'backup_card.dart';
import 'drive_card.dart';
import 'phone_card.dart';

/// Backup and Restore (spec §3.7, 3.8): where the nightly backup goes (Google
/// Drive, this phone, or both), and a copy as a file.
class BackupScreen extends StatefulWidget {
  const BackupScreen({
    super.key,
    required this.db,
    this.tools = const PhoneTools(),
    this.now = DateTime.now,
  });
  final Database db;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  PhoneStatus _phone = phoneDefault;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final status = await widget.tools.phoneFolder.status();
    if (mounted) setState(() => _phone = status);
  }

  Future<void> _choose(BackupTarget target) async {
    setState(
      () => _phone = (
        target: target,
        folder: _phone.folder,
        last: _phone.last,
        problem: _phone.problem,
      ),
    );
    // The night job needs a copy to send once a folder is in use.
    final path = _phone.folder != null && target != BackupTarget.drive
        ? await refreshSnapshot(widget.db, widget.tools, widget.now())
        : '';
    await widget.tools.phoneFolder.setTarget(target, path);
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final target = _phone.target;
    final names = {
      BackupTarget.drive: t.backupDrive,
      BackupTarget.phone: t.backupPhone,
      BackupTarget.both: t.backupBoth,
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.backupAndRestore,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Text(
                        t.backupWhere,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final MapEntry(:key, :value) in names.entries)
                            ChoiceChip(
                              key: Key('target-${key.name}'),
                              label: Text(value),
                              selected: key == target,
                              onSelected: (_) => _choose(key),
                            ),
                        ],
                      ),
                      if (target == BackupTarget.phone)
                        Text(
                          t.backupPhoneWarn,
                          key: const Key('phone-warning'),
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (target != BackupTarget.phone)
                DriveCard(db: widget.db, tools: widget.tools, now: widget.now),
              if (target != BackupTarget.drive)
                PhoneCard(
                  db: widget.db,
                  tools: widget.tools,
                  now: widget.now,
                  status: _phone,
                  onChanged: _read,
                ),
              BackupCard(db: widget.db, tools: widget.tools, now: widget.now),
            ],
          ),
        ),
      ),
    );
  }
}
