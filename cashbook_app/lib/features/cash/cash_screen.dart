import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../data/cash_count.dart';
import '../../l10n/app_localizations.dart';
import '../shared/bottom_bar.dart';
import '../shared/confirm_delete.dart';

/// Cash Calculator (spec §3.7): count the notes and coins. The counts are
/// remembered until Clear.
class CashScreen extends StatefulWidget {
  const CashScreen({super.key, required this.db, required this.onUse});
  final Database db;

  /// Opens a new entry with the total filled in.
  final Future<void> Function(bool income, int paise) onUse;

  @override
  State<CashScreen> createState() => _CashScreenState();
}

class _CashScreenState extends State<CashScreen> {
  final _fields = {for (final v in noteValues) v: TextEditingController()};
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    readCounts(widget.db).then((counts) {
      if (!mounted) return;
      for (final MapEntry(:key, :value) in counts.entries) {
        _fields[key]?.text = '$value';
      }
      setState(() => _ready = true);
    });
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Map<int, int> get _counts => {
    for (final MapEntry(:key, :value) in _fields.entries)
      key: int.tryParse(value.text) ?? 0,
  };

  void _changed(int value, String text) {
    saveCount(widget.db, value, int.tryParse(text) ?? 0);
    setState(() {});
  }

  Future<void> _clear() async {
    final t = AppL10n.of(context);
    final sure = await confirmDelete(
      context,
      t.clearCountsAsk,
      keep: t.cancel,
      delete: t.clear,
    );
    if (!sure) return;
    await clearCounts(widget.db);
    if (!mounted) return;
    for (final field in _fields.values) {
      field.clear();
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final counts = _counts;
    final total = cashTotal(counts);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.cashCalculator,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            key: const Key('clear-counts'),
            // White on the blue bar.
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              disabledForegroundColor: Colors.white60,
            ),
            onPressed: total == 0 ? null : _clear,
            child: Text(t.clear),
          ),
        ],
      ),
      body: !_ready
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(8),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    spacing: 8,
                    children: [
                      for (final v in noteValues) _row(t, v, counts[v]!),
                    ],
                  ),
                ),
              ),
            ),
      bottomNavigationBar: !_ready ? null : BottomBar(child: _total(t, total)),
    );
  }

  /// "₹500  × [ 3 ]  ₹1,500"
  Widget _row(AppL10n t, int value, int count) => Row(
    textDirection: TextDirection.ltr,
    spacing: 8,
    children: [
      Expanded(
        flex: 2,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            '₹$value  ×',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
      ),
      Expanded(
        flex: 2,
        child: Semantics(
          label: t.noteCount(value),
          child: TextField(
            key: Key('count-$value'),
            controller: _fields[value],
            keyboardType: TextInputType.number,
            textInputAction: value == noteValues.last
                ? TextInputAction.done
                : TextInputAction.next,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter('$mostNotes'.length),
            ],
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
            ),
            onChanged: (text) => _changed(value, text),
          ),
        ),
      ),
      Expanded(
        flex: 3,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerRight,
          child: Text(
            formatRupees(value * count * 100),
            key: Key('line-$value'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ),
    ],
  );

  Widget _total(AppL10n t, int total) {
    Widget use(bool income, String words, Color color) => Expanded(
      child: FilledButton(
        key: Key(income ? 'use-income' : 'use-expense'),
        onPressed: total == 0 ? null : () => widget.onUse(income, total),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          words,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          spacing: 8,
          children: [
            // With large text the total drops under its name.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 12,
                children: [
                  Text(t.grandTotal, style: const TextStyle(fontSize: 17)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatRupees(total),
                      key: const Key('cash-total'),
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Row(
              spacing: 12,
              children: [
                use(true, t.useAsIncome, CbColors.green),
                use(false, t.useAsExpense, CbColors.red),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
