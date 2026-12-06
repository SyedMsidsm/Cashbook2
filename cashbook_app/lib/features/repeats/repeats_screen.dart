import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/text_direction.dart';
import '../../data/repeats.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';
import 'repeat_edit_screen.dart';
import 'repeat_picker.dart';

/// ☰ › Repeat entries (spec §3.8): every repeat, to edit, pause or delete.
class RepeatsScreen extends StatefulWidget {
  const RepeatsScreen({super.key, required this.db, this.now = DateTime.now});
  final Database db;
  final DateTime Function() now;

  @override
  State<RepeatsScreen> createState() => _RepeatsScreenState();
}

class _RepeatsScreenState extends State<RepeatsScreen> {
  List<Repeat>? _repeats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repeats = await listRepeats(widget.db);
    if (mounted) setState(() => _repeats = repeats);
  }

  Future<void> _edit(Repeat repeat) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            RepeatEditScreen(db: widget.db, repeat: repeat, now: widget.now),
      ),
    );
    await _load();
  }

  Future<void> _pause(Repeat repeat) async {
    await setRepeatPaused(widget.db, repeat.id, !repeat.paused, widget.now());
    // One that is due today is added at once.
    await runRepeats(widget.db, widget.now());
    await _load();
  }

  Future<void> _delete(Repeat repeat) async {
    final t = AppL10n.of(context);
    final sure = await confirmDelete(
      context,
      t.deleteRepeatAsk(_words(t, repeat)),
    );
    if (!sure) return;
    await deleteRepeat(widget.db, repeat.id);
    await _load();
  }

  String _words(AppL10n t, Repeat r) => r.description.isNotEmpty
      ? r.description
      : (r.income ? t.income : t.expense);

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final repeats = _repeats;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            t.repeatEntries,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      body: repeats == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(repeats.isEmpty ? t.noRepeats : t.repeatsHelp),
                  ),
                  for (final r in repeats) _card(t, r),
                ],
              ),
            ),
    );
  }

  Widget _card(AppL10n t, Repeat r) => Card(
    key: Key('repeat-card-${r.id}'),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          UserText(
            _words(t, r),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          Text(
            '${r.income ? '+' : '−'}${formatRupees(r.paise)}',
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: balanceColor(context, r.income ? 1 : -1),
            ),
          ),
          UserText(r.accountName),
          Text(repeatWords(t, r.every, r.monthDay)),
          Text(r.paused ? t.repeatPaused : t.repeatNext(repeatDate(r.next))),
          Wrap(
            alignment: WrapAlignment.end,
            children: [
              TextButton.icon(
                key: Key('repeat-pause-${r.id}'),
                onPressed: () => _pause(r),
                icon: Icon(r.paused ? Icons.play_arrow : Icons.pause),
                label: Text(r.paused ? t.repeatResume : t.repeatPause),
              ),
              TextButton.icon(
                key: Key('repeat-edit-${r.id}'),
                onPressed: () => _edit(r),
                icon: const Icon(Icons.edit_outlined),
                label: Text(t.edit),
              ),
              TextButton.icon(
                key: Key('repeat-delete-${r.id}'),
                onPressed: () => _delete(r),
                icon: const Icon(Icons.delete_outline),
                label: Text(t.delete),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
