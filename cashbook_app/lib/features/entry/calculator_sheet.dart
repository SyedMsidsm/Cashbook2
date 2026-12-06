import 'package:material_ui/material_ui.dart';

import '../../core/calculator.dart';
import '../../core/money.dart';
import '../../l10n/app_localizations.dart';

/// Type a sum, then "Use this amount". Returns whole paise, or null.
Future<int?> showCalculator(BuildContext context, String start) =>
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CalculatorSheet(start: start),
    );

class _CalculatorSheet extends StatefulWidget {
  const _CalculatorSheet({required this.start});
  final String start;

  @override
  State<_CalculatorSheet> createState() => _CalculatorSheetState();
}

class _CalculatorSheetState extends State<_CalculatorSheet> {
  late final _sum = TextEditingController(text: widget.start);

  @override
  void dispose() {
    _sum.dispose();
    super.dispose();
  }

  /// Puts a sign where the cursor is.
  void _insert(String sign) {
    final text = _sum.text;
    final at = _sum.selection.isValid
        ? _sum.selection
        : TextSelection.collapsed(offset: text.length);
    _sum.value = TextEditingValue(
      text: text.replaceRange(at.start, at.end, sign),
      selection: TextSelection.collapsed(offset: at.start + sign.length),
    );
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final result = calculate(_sum.text);
    // An amount cannot be zero or less.
    final usable = result != null && result > 0 ? result : null;
    void use() {
      if (usable != null) Navigator.pop(context, usable);
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Text(
            t.calculator,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          TextField(
            key: const Key('calc-sum'),
            controller: _sum,
            autofocus: true,
            // The big number keypad; the signs are the buttons below.
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 22),
            decoration: InputDecoration(
              labelText: t.typeSum,
              hintText: '120+80-15',
              hintTextDirection: TextDirection.ltr,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => use(),
          ),
          // Signs read left to right in Urdu too.
          Row(
            textDirection: TextDirection.ltr,
            spacing: 8,
            children: [
              for (final sign in const ['+', '−', '×', '÷'])
                Expanded(
                  child: FilledButton.tonal(
                    key: Key('calc-$sign'),
                    onPressed: () => _insert(sign),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(44, 52),
                      padding: EdgeInsets.zero,
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(sign, style: const TextStyle(fontSize: 26)),
                    ),
                  ),
                ),
            ],
          ),
          Text(
            result == null ? t.sumHelp : '= ${formatRupees(result)}',
            key: const Key('calc-result'),
            textDirection: result == null ? null : TextDirection.ltr,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          FilledButton(
            onPressed: usable == null ? null : use,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(t.useAmount, style: const TextStyle(fontSize: 17)),
          ),
        ],
      ),
    );
  }
}
