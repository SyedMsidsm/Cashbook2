import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import 'core/app_theme.dart';
import 'core/phone_tools.dart';
import 'core/settings.dart';
import 'core/phone_link.dart';
import 'data/drive_snapshot.dart';
import 'data/widget_data.dart';
import 'features/home/home_screen.dart';
import 'features/intro/intro_screen.dart';
import 'features/lock/lock_controller.dart';
import 'features/lock/lock_screen.dart';
import 'features/lock/lock_services.dart';
import 'l10n/app_localizations.dart';

/// The whole app: intro (cold start only), then the lock, then the cash book.
class CashBookApp extends StatefulWidget {
  const CashBookApp({
    super.key,
    required this.db,
    this.pins = const PinStore(),
    this.biometrics = const Biometrics(),
    this.lock,
    this.settings,
    this.onScreen,
    this.now = DateTime.now,
    this.tools = const PhoneTools(),
  });

  final PhoneTools tools;

  /// The clock behind "Today" and the opening month.
  final DateTime Function() now;

  final Future<Database> db;
  final PinStore pins;
  final Biometrics biometrics;
  final LockController? lock;

  /// Completes when the app's first picture is on the screen; null is "now".
  final Future<void>? onScreen;

  /// Null reads them from the phone; the tests give their own.
  final AppSettings? settings;

  @override
  State<CashBookApp> createState() => _CashBookAppState();
}

class _CashBookAppState extends State<CashBookApp> with WidgetsBindingObserver {
  late final LockController _lock = widget.lock ?? LockController();
  late final AppSettings _settings = widget.settings ?? AppSettings();
  bool _intro = true;

  /// A widget's tap, until the intro and the lock are out of the way.
  String? _tap;

  /// The same tap, handed on to the cash book.
  final _open = ValueNotifier<String?>(null);

  @override
  void initState() {
    super.initState();
    // Registered before MaterialApp's own observer, so Back reaches us first.
    WidgetsBinding.instance.addObserver(this);
    _settings.addListener(_useSettings);
    _lock.addListener(_handOn);
    _useSettings();
    if (widget.settings == null) {
      _settings.load().then((_) {
        _drawWidgets();
        // Saved choices arrive a moment after the start; the intro has barely begun.
        if (mounted && _settings.skipIntro && _intro) {
          setState(() => _intro = false);
          _handOn();
        }
      });
    } else {
      _intro = !_settings.skipIntro;
      _drawWidgets();
    }
    _takeTap();
  }

  Future<void> _takeTap() async {
    try {
      final tap = await widget.tools.widgets.takeTap();
      if (tap == null || !mounted) return;
      _tap = tap;
      _handOn();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  void _handOn() {
    final tap = _tap;
    if (tap == null || _intro || _lock.locked) return;
    _tap = null;
    // Not in the middle of a build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _open.value = tap;
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  /// The widgets are seen when the app is not, so they are drawn as he leaves
  /// (and once at the start).
  Future<void> _drawWidgets() async {
    try {
      final db = await widget.db;
      if (!mounted) return;
      final data = await widgetData(
        db,
        widget.now(),
        amounts: _settings.widgetAmounts,
      );
      // What Android needs to show the notifications that are on.
      data['notify'] = {
        'on': _settings.notices.toList(),
        'reminder': _settings.reminderMinutes,
        'cash': _settings.cashMinutes,
      };
      await widget.tools.widgets.update(data);
    } on MissingPluginException {
      // Not on a phone.
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  void _useSettings() {
    _lock.after = Duration(minutes: _settings.lockMinutes);
    // Which notifications are on is read by Android from the widgets' data.
    _drawWidgets();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _settings.removeListener(_useSettings);
    _lock.removeListener(_handOn);
    _open.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // "inactive" is left out: the fingerprint prompt itself causes it.
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      _lock.left();
      _copyForTonight();
      _drawWidgets();
    } else if (state == AppLifecycleState.resumed) {
      _lock.returned();
      _takeTap();
    }
  }

  /// The night's Drive backup runs without the app, so the copy it sends is
  /// made now, as he leaves.
  Future<void> _copyForTonight() async {
    try {
      if (!(await widget.tools.drive.status()).connected &&
          !PhoneLink.needsCopy(await widget.tools.phoneFolder.status())) {
        return;
      }
      await refreshSnapshot(await widget.db, widget.tools, widget.now());
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  @override
  Future<bool> didPopRoute() async {
    if (!_lock.locked) return false;
    // Back on the lock screen leaves the app; it never touches what's behind.
    await SystemNavigator.pop();
    return true;
  }

  /// His text size, on top of the phone's own. A big phone font counts only up
  /// to [mostPhoneText]: past it the home screen broke apart. For bigger text
  /// he has Settings → Text size.
  MediaQueryData _sized(MediaQueryData media) {
    final scale = _settings.textSize.scale;
    final phone = media.textScaler.scale(14) / 14;
    if (scale == 1 && phone <= mostPhoneText) return media;
    return media.copyWith(
      textScaler: TextScaler.linear(min(phone, mostPhoneText) * scale),
    );
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: _settings, builder: _app);

  Widget _app(BuildContext context, Widget? _) {
    return MaterialApp(
      onGenerateTitle: (context) => AppL10n.of(context).appName,
      debugShowCheckedModeBanner: false,
      // `delegates` (plural) = Material, widget and Cupertino texts together.
      localizationsDelegates: const [
        AppL10n.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      // The app is in English; he can still type Urdu in it.
      supportedLocales: const [Locale('en')],
      themeMode: _settings.theme,
      theme: appTheme(Brightness.light),
      darkTheme: appTheme(Brightness.dark),
      home: HomeScreen(
        db: widget.db,
        now: widget.now,
        tools: widget.tools,
        settings: _settings,
        open: _open,
      ),
      // The lock sits above every screen and dialog.
      builder: (context, child) => MediaQuery(
        data: _sized(MediaQuery.of(context)),
        child: ListenableBuilder(
          listenable: _lock,
          builder: (context, _) => Stack(
            fit: StackFit.expand,
            children: [
              // Hidden, not removed: he comes back to where he was.
              Offstage(
                offstage: _lock.locked,
                child: TickerMode(
                  enabled: !_lock.locked,
                  child: ExcludeFocus(excluding: _lock.locked, child: child!),
                ),
              ),
              // Behind the intro too, so the intro slides up to show it.
              if (_lock.locked)
                LockScreen(
                  askFingerprint: !_intro,
                  now: widget.now,
                  pins: widget.pins,
                  biometrics: widget.biometrics,
                  onUnlocked: _lock.unlock,
                ),
              if (_intro)
                IntroScreen(
                  onScreen: widget.onScreen,
                  onDone: () {
                    setState(() => _intro = false);
                    _handOn();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
