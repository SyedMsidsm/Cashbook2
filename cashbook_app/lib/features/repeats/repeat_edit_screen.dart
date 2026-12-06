import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/text_direction.dart';
import '../../data/repeats.dart';
import '../../l10n/app_localizations.dart';
import '../shared/bottom_bar.dart';
import '../shared/confirm_delete.dart';
import 'repeat_picker.dart';

/// Changes one repeat. Entries it has already made are not touched; it stays
/// in its account.
class RepeatEditScreen extends StatefulWidget {
  const RepeatEditScreen({
    super.key,
    required this.db,
    required this.repeat,
    this.now = DateTime.now,
  });
  final Database db;
  final Repeat repeat;
  final DateTime Function() now;

  @override
  State<RepeatEditScreen> createState() => _RepeatEditScreenState();
}

class _RepeatEditScreenState extends State<RepeatEditScreen> {
  late bool _income = widget.repeat.income;
  late Every _every = widget.repeat.every;
  late int _monthDay = widget.repeat.monthDay;
  late DateTime _next = widget.repeat.next;
  late final _amount = TextEditingController(
    text: paiseToInput(widget.repeat.paise),
  );
  late final _description = TextEditingController(
    text: widget.repeat.description,
  );
  late final _notes = TextEditingController(text: widget.repeat.notes);
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _unsaved {
    final r = widget.repeat;
    return _income != r.income ||
        _every != r.every ||
        _monthDay != r.monthDay ||
        _next != r.next ||
        _amount.text.trim() != paiseToInput(r.paise) ||
        _description.text.trim() != r.description ||
        _notes.text.trim() != r.notes;
  }

  Future<void> _leave() async {
    if (_busy) return;
    if (_unsaved) {
      final t = AppL10n.of(context);
      final leave = await confirmDelete(
        context,
        t.leaveAsk,
        keep: t.keepEditing,
        delete: t.leave,
      );
      if (!leave || !mounted) return;
    }
    Navigator.pop(context);
  }

  /// A new day of the month moves the next date to that day.
  void _chose(Every? every, int monthDay) => setState(() {
    final changedDay = every == Every.month && monthDay != _monthDay;
    _every = every ?? _every;
    _monthDay = monthDay;
    if (changedDay) {
      final last = DateTime(_next.year, _next.month + 1, 0).day;
      _next = DateTime(
        _next.year,
        _next.month,
        monthDay < last ? monthDay : last,
        _next.hour,
        _next.minute,
      );
    }
  });

  Future<void> _pickDate() async {
    final today = DateUtils.dateOnly(widget.now());
    final day = await showDatePicker(
      context: context,
      initialDate: _next.isBefore(today) ? today : _next,
      // Never a day gone by.
      firstDate: today,
      lastDate: DateTime(2100, 12, 31),
    );
    if (day == null || !mounted) return;
    setState(() {
      _next = DateTime(day.year, day.month, day.day, _next.hour, _next.minute);
      if (_every == Every.month) _monthDay = day.day;
    });
  }

  Future<void> _save() async {
    if (_busy) return;
    final t = AppL10n.of(context);
    final paise = parseRupees(_amount.text);
    if (paise == null || paise == 0) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(
              _amount.text.trim().isEmpty ? t.amountFirst : t.amountWrong,
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }
    setState(() => _busy = true);
    await updateRepeat(
      widget.db,
      widget.repeat.id,
      income: _income,
      paise: paise,
      description: _description.text,
      notes: _notes.text,
      choice: (every: _every, monthDay: _monthDay),
      next: _next,
      now: widget.now(),
    );
    // One that is due today is added at once.
    await runRepeats(widget.db, widget.now());
    if (mounted) Navigator.pop(context);
  }

  InputDecoration _box(String label) => InputDecoration(
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
  );

  Widget _typed(Key key, TextEditingController controller, String label) =>
      FollowsTyping(
        controller: controller,
        builder: (direction) => TextField(
          key: key,
          controller: controller,
          textDirection: direction,
          textCapitalization: TextCapitalization.sentences,
          minLines: 1,
          maxLines: 3,
          decoration: _box(label),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    Widget type(bool income, String name, Color color) => ChoiceChip(
      key: Key(income ? 'repeat-income' : 'repeat-expense'),
      label: Text(name),
      selected: _income == income,
      selectedColor: color,
      labelStyle: _income == income
          ? const TextStyle(color: Colors.white)
          : null,
      checkmarkColor: Colors.white,
      onSelected: (_) => setState(() => _income = income),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              t.editRepeat,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 16,
                children: [
                  Wrap(
                    spacing: 12,
                    children: [
                      type(true, t.income, CbColors.green),
                      type(false, t.expense, CbColors.red),
                    ],
                  ),
                  TextField(
                    key: const Key('repeat-amount'),
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textDirection: TextDirection.ltr,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: _box(_income ? t.income : t.expense),
                  ),
                  _typed(
                    const Key('repeat-description'),
                    _description,
                    t.descriptionCategory,
                  ),
                  _typed(const Key('repeat-notes'), _notes, t.notes),
                  RepeatPicker(
                    every: _every,
                    monthDay: _monthDay,
                    allowNever: false,
                    onChanged: _chose,
                  ),
                  OutlinedButton.icon(
                    key: const Key('repeat-next'),
                    onPressed: _pickDate,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                    ),
                    icon: const Icon(Icons.calendar_month_outlined),
                    label: Text(t.repeatNext(repeatDate(_next))),
                  ),
                ],
              ),
            ),
          ),
        ),
        bottomNavigationBar: BottomBar(
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(
                key: const Key('repeat-save'),
                onPressed: _save,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
                child: Text(
                  t.save,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
