import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/text_direction.dart';
import '../../data/entries.dart';
import '../../l10n/app_localizations.dart';

/// Details take half the width, Income and Expense a quarter each. With
/// large text the two amounts go under the details, half the width each.
Widget _columns(
  BuildContext context,
  Widget details,
  Widget income,
  Widget expense,
) {
  final large = largeText(context);
  final amounts = [
    for (final cell in [income, expense])
      Expanded(
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 6),
          // A very big amount gets smaller rather than being cut off.
          child: Align(
            alignment: AlignmentDirectional.topEnd,
            child: FittedBox(fit: BoxFit.scaleDown, child: cell),
          ),
        ),
      ),
  ];
  return large
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            details,
            Row(children: amounts),
          ],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: details),
            ...amounts,
          ],
        );
}

/// Date · Income · Expense. It stays at the top while the list scrolls.
class ColumnHeader extends StatelessWidget {
  const ColumnHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    Widget head(String text, [Color? color]) => Text(
      text,
      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: color),
    );
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: _columns(
        context,
        head(t.columnDate),
        head(t.income, balanceColor(context, 1)),
        head(t.expense, balanceColor(context, -1)),
      ),
    );
  }
}

/// The days, newest first, each with its entries.
class EntrySliver extends StatelessWidget {
  const EntrySliver({
    super.key,
    required this.entries,
    required this.onTap,
    required this.onLongPress,
    this.selected,
  });

  /// A tap opens the entry to change it, or ticks it while selecting.
  final ValueChanged<Entry> onTap;

  /// Press and hold starts selecting.
  final ValueChanged<Entry> onLongPress;

  /// The ticked entries' ids; null when not selecting.
  final Set<int>? selected;

  /// Newest first.
  final List<Entry> entries;

  @override
  Widget build(BuildContext context) {
    final days = <DateTime, List<Entry>>{};
    for (final e in entries) {
      (days[DateUtils.dateOnly(e.at)] ??= []).add(e);
    }
    // Each day is its own group, so its title stays at the top until the next
    // day's title pushes it away.
    return SliverMainAxisGroup(
      slivers: [
        for (final MapEntry(key: day, value: of) in days.entries)
          SliverMainAxisGroup(
            slivers: [
              // With little room (huge text, keyboard up) it scrolls as usual:
              // two pinned rows would not fit.
              SliverLayoutBuilder(
                builder: (context, room) => room.viewportMainAxisExtent < 360
                    ? SliverToBoxAdapter(child: _dayRow(context, day))
                    : PinnedHeaderSliver(child: _dayRow(context, day)),
              ),
              SliverList.builder(
                itemCount: of.length,
                itemBuilder: (context, i) => _entryRow(context, of[i]),
              ),
            ],
          ),
      ],
    );
  }

  Widget _dayRow(BuildContext context, DateTime day) => Container(
    key: Key('day-${day.year}-${day.month}-${day.day}'),
    color: Theme.of(context).brightness == Brightness.dark
        ? Theme.of(context).colorScheme.surfaceContainerHighest
        : CbColors.dayRow,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    margin: const EdgeInsets.only(bottom: 4),
    // Left to right inside, but on the reading side of the screen.
    alignment: AlignmentDirectional.centerStart,
    child: Text(
      dayTitle(day),
      textDirection: TextDirection.ltr,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    ),
  );

  /// While selecting, a tick box stands in front of the row.
  Widget _ticked(bool ticked, Widget row) => selected == null
      ? row
      : Row(
          children: [
            Semantics(
              checked: ticked,
              child: Icon(
                ticked ? Icons.check_box : Icons.check_box_outline_blank,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: row),
          ],
        );

  Widget _entryRow(BuildContext context, Entry e) {
    final t = AppL10n.of(context);
    final details = entryDetails(e);
    Widget amount(bool shown, int sign) => Text(
      shown ? formatRupees(e.paise) : '',
      textDirection: TextDirection.ltr,
      style: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: balanceColor(context, sign),
      ),
    );
    final ticked = selected?.contains(e.id) ?? false;
    return Padding(
      key: Key('entry-${e.id}'),
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: ticked
            ? Theme.of(context).colorScheme.primaryContainer
            : Theme.of(context).cardTheme.color,
        child: InkWell(
          onTap: () => onTap(e),
          onLongPress: () => onLongPress(e),
          child: Container(
            constraints: const BoxConstraints(minHeight: 62),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: _columns(
              context,
              // The tick box takes room from the words only, so the amounts
              // stay full size and under their headings.
              _ticked(
                ticked,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UserText(
                      details.isNotEmpty
                          ? details
                          : (e.income ? t.income : t.expense),
                      style: const TextStyle(fontSize: 16, height: 1.3),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      textDirection: TextDirection.ltr,
                      mainAxisSize: MainAxisSize.min,
                      spacing: 6,
                      children: [
                        Text(
                          clockTime(e.at),
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                        ),
                        // Added by a repeat.
                        if (e.repeat != null)
                          Icon(
                            Icons.repeat,
                            size: 16,
                            semanticLabel: t.repeatMark,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              amount(e.income, 1),
              amount(!e.income, -1),
            ),
          ),
        ),
      ),
    );
  }
}

/// Always at the bottom: Income and Expense, then the period's totals.
class TotalsBar extends StatelessWidget {
  const TotalsBar({
    super.key,
    required this.income,
    required this.expense,
    this.onAdd,
  });

  /// True for the Income button. Null shows the totals without the buttons.
  final ValueChanged<bool>? onAdd;

  /// Whole paise.
  final int income;
  final int expense;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final balance = income - expense;
    Widget button(String key, String text, Color color, bool adds) => Expanded(
      child: FilledButton(
        key: Key(key),
        onPressed: () => onAdd!(adds),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
    final large = largeText(context);
    Widget total(String key, String name, int paise, Color color) {
      final label = Text(
        name,
        textAlign: large ? TextAlign.start : TextAlign.center,
        style: TextStyle(
          fontSize: 13,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
      final amount = FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          formatRupees(paise),
          key: Key(key),
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      );
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: large ? 10 : 4,
          vertical: large ? 3 : 8,
        ),
        child: large
            ? Row(
                children: [
                  Expanded(child: label),
                  const SizedBox(width: 8),
                  Flexible(flex: 2, child: amount),
                ],
              )
            : Column(children: [label, amount]),
      );
    }

    final threeTotals = [
      total('total-income', t.totalIncome, income, balanceColor(context, 1)),
      total(
        'total-expense',
        t.totalExpense,
        expense,
        balanceColor(context, -1),
      ),
      total(
        'total-balance',
        t.balance,
        balance,
        balanceColor(context, balance),
      ),
    ];
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onAdd != null) ...[
              Row(
                children: [
                  button('add-income', t.income, CbColors.green, true),
                  const SizedBox(width: 10),
                  button('add-expense', t.expense, CbColors.red, false),
                ],
              ),
              const SizedBox(height: 10),
            ],
            Material(
              color: Theme.of(context).cardTheme.color,
              borderRadius: BorderRadius.circular(8),
              child: large
                  ? Column(children: threeTotals)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final one in threeTotals) Expanded(child: one),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
