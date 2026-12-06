import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../../core/text_direction.dart';
import '../../data/entries.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';

/// "Add Items": lines of item and amount. "Use the total" returns the lines;
/// closing it any other way returns null and changes nothing.
Future<List<Item>?> showItems(BuildContext context, List<Item> items) =>
    showModalBottomSheet<List<Item>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ItemsSheet(items: items),
    );

class _Line {
  _Line([Item? item]) {
    if (item == null) return;
    name = item.name;
    amount = paiseToInput(item.paise);
  }
  final key = UniqueKey();
  String name = '';
  String amount = '';

  bool get empty => name.trim().isEmpty && amount.trim().isEmpty;

  /// An item with no amount counts as 0; null if the amount cannot be read.
  int? get paise => amount.trim().isEmpty ? 0 : parseRupees(amount);
}

class _ItemsSheet extends StatefulWidget {
  const _ItemsSheet({required this.items});
  final List<Item> items;

  @override
  State<_ItemsSheet> createState() => _ItemsSheetState();
}

class _ItemsSheetState extends State<_ItemsSheet> {
  /// Three empty lines to start with.
  late final List<_Line> _lines = widget.items.isEmpty
      ? [_Line(), _Line(), _Line()]
      : [for (final item in widget.items) _Line(item)];

  Future<void> _remove(_Line line) async {
    final t = AppL10n.of(context);
    if (!line.empty) {
      final name = line.name.trim();
      final sure = await confirmDelete(
        context,
        t.deleteLineAsk(name.isEmpty ? line.amount.trim() : name),
      );
      if (!sure || !mounted) return;
    }
    setState(() => _lines.remove(line));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final filled = _lines.where((l) => !l.empty).toList();
    final readable = filled.every((l) => l.paise != null);
    final total = filled.fold(0, (sum, l) => sum + (l.paise ?? 0));
    final ok = readable && total <= maxPaise;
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
        spacing: 10,
        children: [
          Text(
            t.items,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          for (final line in _lines) _row(t, line),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => setState(() => _lines.add(_Line())),
              icon: const Icon(Icons.add),
              label: Text(t.addLine),
            ),
          ),
          Text(
            ok ? t.itemsTotalIs(formatRupees(total)) : t.amountWrong,
            key: const Key('items-total'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          FilledButton(
            onPressed: ok
                ? () => Navigator.pop<List<Item>>(context, [
                    for (final l in filled)
                      (name: l.name.trim(), paise: l.paise!),
                  ])
                : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
            ),
            child: Text(t.useTotal, style: const TextStyle(fontSize: 17)),
          ),
        ],
      ),
    );
  }

  Widget _row(AppL10n t, _Line line) => Row(
    key: line.key,
    children: [
      Expanded(
        flex: 3,
        child: TextFormField(
          initialValue: line.name,
          textCapitalization: TextCapitalization.sentences,
          textDirection: directionOf(line.name),
          decoration: InputDecoration(
            labelText: t.item,
            border: const OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => line.name = v),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        flex: 2,
        child: TextFormField(
          initialValue: line.amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          textDirection: TextDirection.ltr,
          decoration: const InputDecoration(
            labelText: '₹',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => setState(() => line.amount = v),
        ),
      ),
      IconButton(
        tooltip: t.deleteLine,
        icon: const Icon(Icons.close),
        onPressed: () => _remove(line),
      ),
    ],
  );
}
