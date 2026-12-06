import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/period.dart';
import '../../l10n/app_localizations.dart';

/// "‹ 23-Nov-2026 ›" with a calendar, and the time on two lines beside it.
/// With extra-large text the time goes under the date.
class WhenRow extends StatelessWidget {
  const WhenRow({super.key, required this.at, required this.onChanged});
  final DateTime at;
  final ValueChanged<DateTime> onChanged;

  void _setDay(DateTime day) =>
      onChanged(DateTime(day.year, day.month, day.day, at.hour, at.minute));

  Future<void> _pickDate(BuildContext context) async {
    final day = await showDatePicker(
      context: context,
      initialDate: at,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100, 12, 31),
    );
    if (day != null && context.mounted) _setDay(day);
  }

  Future<void> _pickTime(BuildContext context) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(at),
    );
    if (time == null || !context.mounted) return;
    onChanged(DateTime(at.year, at.month, at.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final large = largeText(context);
    Widget framed(Widget child) => Container(
      height: large ? null : 60,
      constraints: const BoxConstraints(minHeight: 60),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFBDBDBD)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: child,
    );
    const bold = TextStyle(fontSize: 16, fontWeight: FontWeight.w600);
    Widget arrow(int by, IconData icon, String tip) => IconButton(
      tooltip: tip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 44, height: 48),
      icon: Icon(icon),
      onPressed: () => _setDay(DateTime(at.year, at.month, at.day + by)),
    );
    final date = framed(
      Row(
        children: [
          arrow(-1, Icons.chevron_left, t.dayBefore),
          Expanded(
            // The date and its calendar are one button.
            child: Tooltip(
              message: t.pickDate,
              child: InkWell(
                key: const Key('pick-date'),
                onTap: () => _pickDate(context),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        textDirection: TextDirection.ltr,
                        spacing: 6,
                        children: [
                          Text(
                            barDate(at),
                            key: const Key('entry-date'),
                            textDirection: TextDirection.ltr,
                            style: bold,
                          ),
                          const Icon(
                            Icons.calendar_month_outlined,
                            color: CbColors.zeroText,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          arrow(1, Icons.chevron_right, t.dayAfter),
        ],
      ),
    );
    final time = framed(
      TextButton.icon(
        key: const Key('entry-time'),
        onPressed: () => _pickTime(context),
        style: TextButton.styleFrom(
          minimumSize: const Size(44, 58),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: Theme.of(context).colorScheme.onSurface,
        ),
        iconAlignment: IconAlignment.end,
        icon: const Icon(Icons.schedule, color: CbColors.zeroText),
        label: Text(
          clockTime(at).replaceFirst(' ', large ? ' ' : '\n'),
          textAlign: TextAlign.center,
          textDirection: TextDirection.ltr,
          style: bold.copyWith(height: 1.25),
        ),
      ),
    );
    return large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 8,
            children: [date, time],
          )
        : Row(
            spacing: 6,
            children: [
              Expanded(child: date),
              time,
            ],
          );
  }
}
