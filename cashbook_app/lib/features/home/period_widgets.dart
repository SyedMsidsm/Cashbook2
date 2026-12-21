import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/period.dart';
import '../../l10n/app_localizations.dart';

/// All · Daily · Weekly · Monthly · Yearly. The chosen one is outlined.
class PeriodChips extends StatelessWidget {
  const PeriodChips({super.key, required this.kind, required this.onChosen});
  final PeriodKind kind;
  final ValueChanged<PeriodKind> onChosen;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final scheme = Theme.of(context).colorScheme;
    final names = {
      PeriodKind.all: t.periodAll,
      PeriodKind.day: t.periodDaily,
      PeriodKind.week: t.periodWeekly,
      PeriodKind.month: t.periodMonthly,
      PeriodKind.year: t.periodYearly,
    };
    return LayoutBuilder(
      // With large text the row scrolls sideways.
      builder: (context, box) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: box.maxWidth - 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final MapEntry(key: k, value: name) in names.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Semantics(
                    selected: k == kind,
                    child: OutlinedButton(
                      key: Key('period-${k.name}'),
                      onPressed: () => onChosen(k),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(44, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        foregroundColor: scheme.onSurface,
                        backgroundColor: k != kind
                            ? Theme.of(context).cardTheme.color
                            : dark
                            ? scheme.primaryContainer
                            : CbColors.chosenChip,
                        side: k == kind
                            ? const BorderSide(
                                color: CbColors.zeroText,
                                width: 2,
                              )
                            : const BorderSide(color: Color(0xFFBDBDBD)),
                      ),
                      child: Text(name),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The blue bar with ‹ ›, for example "01-Nov-2026 -> 30-Nov-2026".
class PeriodBar extends StatelessWidget {
  const PeriodBar({
    super.key,
    required this.period,
    required this.today,
    required this.onStep,
  });
  final Period period;
  final DateTime today;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final range = period.range;
    final String label;
    if (range == null) {
      label = t.allEntries;
    } else if (period.kind == PeriodKind.day &&
        DateUtils.isSameDay(range.$1, today)) {
      label = t.today;
    } else {
      final DateTime(:year, :month, :day) = range.$2;
      label =
          '${barDate(range.$1)} -> ${barDate(DateTime(year, month, day - 1))}';
    }
    // Dates read left to right in Urdu too.
    final isDates = label.contains('->');
    final text = Text(
      // With large text the two dates go on two lines.
      largeText(context) ? label.replaceFirst('-> ', '->\n') : label,
      key: const Key('period-label'),
      textAlign: TextAlign.center,
      textDirection: isDates ? TextDirection.ltr : null,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
    );
    Widget arrow(int by, IconData icon, String tip) => IconButton(
      tooltip: tip,
      color: Colors.white,
      icon: Icon(icon),
      onPressed: () => onStep(by),
    );
    return Container(
      color: CbColors.blue,
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          if (range != null) arrow(-1, Icons.chevron_left, t.earlier),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              // The dates get smaller rather than break in two.
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: text),
              ),
            ),
          ),
          if (range != null) arrow(1, Icons.chevron_right, t.later),
        ],
      ),
    );
  }
}

/// A header that leaves as the list scrolls down and returns on the first
/// scroll up. With little room (huge text, keyboard up) it just scrolls.
class FloatingWhenRoom extends StatelessWidget {
  const FloatingWhenRoom({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // Its own background: the list passes underneath when it comes back.
    final solid = ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: child,
    );
    return SliverLayoutBuilder(
      builder: (context, room) => room.viewportMainAxisExtent < 360
          ? SliverToBoxAdapter(child: solid)
          : SliverFloatingHeader(child: solid),
    );
  }
}

/// Stays at the top while the list scrolls. With little room it just scrolls.
class PinnedWhenRoom extends StatelessWidget {
  const PinnedWhenRoom({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, room) => room.viewportMainAxisExtent < 360
        ? SliverToBoxAdapter(child: child)
        : PinnedHeaderSliver(child: child),
  );
}
