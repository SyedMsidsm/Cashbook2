import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import 'period.dart';

/// The most the phone's own text size may enlarge the app.
const mostPhoneText = 1.1;

/// The text sizes of the design. They multiply the phone's own text size.
enum TextSize {
  small(0.9),
  medium(1),
  large(1.12),
  extraLarge(1.25);

  const TextSize(this.scale);
  final double scale;
}

/// The language the microphone listens in; the app itself stays in English.
enum VoiceLanguage {
  english('en-IN'),
  urdu('ur-IN');

  const VoiceLanguage(this.tag);
  final String tag;
}

/// How long the app may be left before it locks again, in minutes (spec §3.6).
const lockChoices = [1, 5, 15];

/// The 13 notifications, n1 to n13 (see design-drafts). These start on.
final noticeKinds = [for (var i = 1; i <= 13; i++) 'n$i'];
const noticesAtStart = {'n1', 'n2', 'n5', 'n7'};

/// His choices (spec §3.4), kept on the phone.
class AppSettings extends ChangeNotifier {
  ThemeMode theme = ThemeMode.system;
  TextSize textSize = TextSize.medium;
  int lockMinutes = lockChoices.first;
  VoiceLanguage voice = VoiceLanguage.english;

  /// Whether the home screen widgets show amounts. Off at first: the home
  /// screen can be read without the PIN.
  bool widgetAmounts = false;

  /// Whether the logo animation is skipped when the app opens.
  bool skipIntro = false;

  /// The period the cash book opens on.
  PeriodKind openOn = PeriodKind.month;

  Future<void>? _loading;

  /// Done once the saved choices are read (at once if none are being read).
  Future<void> get ready =>
      _loading?.then((_) {}, onError: (_) {}) ?? Future.value();

  /// Which notifications are on, and the time of day (in minutes after
  /// midnight) of the two that have a time: the daily reminder and the cash count.
  Set<String> notices = {...noticesAtStart};
  int reminderMinutes = 21 * 60;
  int cashMinutes = 20 * 60;

  static const _store = FlutterSecureStorage();

  /// What cannot be read keeps its starting value.
  Future<void> load() => _loading = _read();

  Future<void> _read() async {
    final saved = await _store.readAll();
    theme = ThemeMode.values.asNameMap()[saved['theme']] ?? theme;
    textSize = TextSize.values.asNameMap()[saved['text_size']] ?? textSize;
    final minutes = int.tryParse(saved['lock_minutes'] ?? '');
    if (lockChoices.contains(minutes)) lockMinutes = minutes!;
    voice = VoiceLanguage.values.asNameMap()[saved['voice']] ?? voice;
    widgetAmounts = saved['widget_amounts'] == 'show';
    skipIntro = saved['skip_intro'] == 'skip';
    openOn = PeriodKind.values.asNameMap()[saved['open_on']] ?? openOn;
    final on = saved['notices'];
    if (on != null) notices = {...on.split(',').where(noticeKinds.contains)};
    final r = int.tryParse(saved['reminder_minutes'] ?? '');
    if (r != null && r >= 0 && r < 24 * 60) reminderMinutes = r;
    final c = int.tryParse(saved['cash_minutes'] ?? '');
    if (c != null && c >= 0 && c < 24 * 60) cashMinutes = c;
    notifyListeners();
  }

  Future<void> setTheme(ThemeMode value) {
    theme = value;
    notifyListeners();
    return _store.write(key: 'theme', value: value.name);
  }

  Future<void> setTextSize(TextSize value) {
    textSize = value;
    notifyListeners();
    return _store.write(key: 'text_size', value: value.name);
  }

  Future<void> setVoice(VoiceLanguage value) {
    voice = value;
    notifyListeners();
    return _store.write(key: 'voice', value: value.name);
  }

  Future<void> setWidgetAmounts(bool show) {
    widgetAmounts = show;
    notifyListeners();
    return _store.write(key: 'widget_amounts', value: show ? 'show' : 'hide');
  }

  Future<void> setSkipIntro(bool skip) {
    skipIntro = skip;
    notifyListeners();
    return _store.write(key: 'skip_intro', value: skip ? 'skip' : 'play');
  }

  Future<void> setOpenOn(PeriodKind value) {
    openOn = value;
    notifyListeners();
    return _store.write(key: 'open_on', value: value.name);
  }

  Future<void> setNotice(String kind, bool on) {
    on ? notices.add(kind) : notices.remove(kind);
    notifyListeners();
    return _store.write(key: 'notices', value: notices.join(','));
  }

  Future<void> setReminderMinutes(int minutes) {
    reminderMinutes = minutes;
    notifyListeners();
    return _store.write(key: 'reminder_minutes', value: '$minutes');
  }

  Future<void> setCashMinutes(int minutes) {
    cashMinutes = minutes;
    notifyListeners();
    return _store.write(key: 'cash_minutes', value: '$minutes');
  }

  Future<void> setLockMinutes(int value) {
    lockMinutes = value;
    notifyListeners();
    return _store.write(key: 'lock_minutes', value: '$value');
  }
}
