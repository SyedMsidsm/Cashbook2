import 'package:material_ui/material_ui.dart';

import '../../core/period.dart';
import '../../data/repeats.dart';
import '../../l10n/app_localizations.dart';

/// "Every month on day 5", or "Every day".
String repeatWords(AppL10n t, Every every, int monthDay) => switch (every) {
  Every.day => t.repeatDay,
  Every.week => t.repeatWeek,
  Every.month => t.repeatMonthOn(monthDay),
};

/// Never, every day, every week, or every month on a chosen day.
class RepeatPicker extends StatelessWidget {
  const RepeatPicker({
    super.key,
    required this.every,
    required this.monthDay,
    required this.onChanged,
    this.allowNever = true,
  });

  /// Null is "Never".
  final Every? every;
  final int monthDay;
  final void Function(Every? every, int monthDay) onChanged;
  final bool allowNever;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    Widget chip(Every? value, String name) => ChoiceChip(
      key: Key('repeat-${value?.name ?? 'never'}'),
      label: Text(name),
      selected: every == value,
      onSelected: (_) => onChanged(value, monthDay),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Text(
          t.repeat,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            if (allowNever) chip(null, t.repeatNever),
            chip(Every.day, t.repeatDay),
            chip(Every.week, t.repeatWeek),
            chip(Every.month, t.repeatMonth),
          ],
        ),
        if (every == Every.month) ...[
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(t.repeatOnDay),
              DropdownButton<int>(
                key: const Key('repeat-month-day'),
                value: monthDay,
                // Room for large text.
                itemHeight: null,
                items: [
                  for (var d = 1; d <= 31; d++)
                    DropdownMenuItem(value: d, child: Text('$d')),
                ],
                onChanged: (d) => onChanged(every, d ?? monthDay),
              ),
            ],
          ),
          if (monthDay > 28) Text(t.repeatShortMonths),
        ],
      ],
    );
  }
}

/// "5 Jan 2027", for "Next: ...".
String repeatDate(DateTime d) => dayTitle(d);
