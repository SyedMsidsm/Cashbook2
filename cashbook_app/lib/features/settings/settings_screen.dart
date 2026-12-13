import 'package:material_ui/material_ui.dart';

import '../../core/period.dart';
import '../../core/settings.dart';
import '../../core/widget_link.dart';
import 'widgets_screen.dart';
import '../../l10n/app_localizations.dart';

/// Settings (spec §3.4): theme, text size, voice typing, amounts on the home
/// screen widgets and when it locks again.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.settings,
    this.widgets = const WidgetLink(),
  });
  final AppSettings settings;
  final WidgetLink widgets;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.settings,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _choices(
                  t.theme,
                  {
                    ThemeMode.light: t.themeLight,
                    ThemeMode.dark: t.themeDark,
                    ThemeMode.system: t.themePhone,
                  },
                  settings.theme,
                  settings.setTheme,
                ),
                _choices(
                  t.openOn,
                  {
                    PeriodKind.all: t.periodAll,
                    PeriodKind.day: t.periodDaily,
                    PeriodKind.week: t.periodWeekly,
                    PeriodKind.month: t.periodMonthly,
                    PeriodKind.year: t.periodYearly,
                  },
                  settings.openOn,
                  settings.setOpenOn,
                  id: 'open-',
                ),
                _choices(
                  t.textSize,
                  {
                    TextSize.small: t.sizeSmall,
                    TextSize.medium: t.sizeMedium,
                    TextSize.large: t.sizeLarge,
                    TextSize.extraLarge: t.sizeExtraLarge,
                  },
                  settings.textSize,
                  settings.setTextSize,
                ),
                _choices(
                  t.voiceTyping,
                  {
                    VoiceLanguage.english: t.voiceEnglish,
                    VoiceLanguage.urdu: t.voiceUrdu,
                  },
                  settings.voice,
                  settings.setVoice,
                ),
                _choices(
                  t.introSetting,
                  {false: t.introPlay, true: t.introSkip},
                  settings.skipIntro,
                  settings.setSkipIntro,
                  id: 'intro-',
                ),
                _choices(
                  t.widgetAmounts,
                  {false: t.widgetAmountsHide, true: t.widgetAmountsShow},
                  settings.widgetAmounts,
                  settings.setWidgetAmounts,
                  note: t.widgetAmountsNote,
                  id: 'widgets-',
                ),
                Card(
                  child: ListTile(
                    key: const Key('add-widgets'),
                    leading: const Icon(Icons.widgets_outlined),
                    title: Text(
                      t.addWidgets,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(t.addWidgetsNote),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => WidgetsScreen(widgets: widgets),
                      ),
                    ),
                  ),
                ),
                _notices(context, t),
                _choices(
                  t.lockAfter,
                  {for (final m in lockChoices) m: t.minutes(m)},
                  settings.lockMinutes,
                  settings.setLockMinutes,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One switch for each of the 13 notifications; two have an hour.
  Widget _notices(BuildContext context, AppL10n t) {
    final names = [
      t.notice1,
      t.notice2,
      t.notice3,
      t.notice4,
      t.notice5,
      t.notice6,
      t.notice7,
      t.notice8,
      t.notice9,
      t.notice10,
      t.notice11,
      t.notice12,
      t.notice13,
    ];
    // His own time of day, picked on the phone's clock.
    Widget time(String title, int minutes, ValueChanged<int> on) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Wrap(
        spacing: 12,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(title),
          OutlinedButton(
            key: Key('time-$title'),
            onPressed: () async {
              final picked = await showTimePicker(
                context: context,
                initialTime: TimeOfDay(
                  hour: minutes ~/ 60,
                  minute: minutes % 60,
                ),
              );
              if (picked != null) on(picked.hour * 60 + picked.minute);
            },
            child: Text(
              TimeOfDay(
                hour: minutes ~/ 60,
                minute: minutes % 60,
              ).format(context),
            ),
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Text(
                t.notices,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(t.noticesNote),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('notice-test'),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(t.noticeTest),
                  onPressed: () async {
                    await widgets.askNotices();
                    await widgets.notice(
                      'test',
                      t.noticeTestTitle,
                      t.noticeTestText,
                    );
                  },
                ),
              ),
            ),
            for (final (i, name) in names.indexed) ...[
              SwitchListTile(
                key: Key('notice-n${i + 1}'),
                title: Text(name),
                value: settings.notices.contains('n${i + 1}'),
                onChanged: (on) {
                  settings.setNotice('n${i + 1}', on);
                  if (on) widgets.askNotices();
                },
              ),
              if (i == 3 && settings.notices.contains('n4'))
                time(
                  t.noticeReminderAt,
                  settings.reminderMinutes,
                  settings.setReminderMinutes,
                ),
              if (i == 11 && settings.notices.contains('n12'))
                time(
                  t.noticeCashAt,
                  settings.cashMinutes,
                  settings.setCashMinutes,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _choices<T>(
    String title,
    Map<T, String> names,
    T chosen,
    ValueChanged<T> onChosen, {
    String? note,
    String id = '',
  }) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
          if (note != null) Text(note),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final MapEntry(:key, :value) in names.entries)
                ChoiceChip(
                  key: Key('choice-$id$key'),
                  label: Text(value),
                  selected: key == chosen,
                  onSelected: (_) => onChosen(key),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
