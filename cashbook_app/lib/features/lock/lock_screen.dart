import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import 'lock_services.dart';

const pinLength = 4;

enum _Mode { loading, make, again, enter }

/// The lock (spec §3.6): fingerprint, with a 4-digit PIN as backup.
/// On the first open he makes the PIN (typed twice).
class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.pins,
    required this.biometrics,
    required this.onUnlocked,
    this.askFingerprint = true,
    this.now = DateTime.now,
  });

  /// The clock behind the wait after wrong PINs.
  final DateTime Function() now;

  /// False while the intro is still on top: the phone's prompt must wait.
  final bool askFingerprint;

  final PinStore pins;
  final Biometrics biometrics;
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  _Mode _mode = _Mode.loading;
  String _typed = '';
  String _first = '';
  String? _error;
  bool _hasFingerprint = false;

  /// How much longer the number pad waits after too many wrong PINs.
  Duration _wait = Duration.zero;
  Timer? _ticking;

  @override
  void dispose() {
    _ticking?.cancel();
    super.dispose();
  }

  /// Reads the wait and counts it down on the screen.
  Future<void> _checkWait() async {
    final left = await widget.pins.waitLeft(widget.now());
    if (!mounted) return;
    setState(() => _wait = left);
    _ticking?.cancel();
    if (left > Duration.zero) {
      _ticking = Timer(const Duration(seconds: 1), _checkWait);
    }
  }

  /// The fingerprint is asked for by itself only once.
  bool _asked = false;

  /// True while the phone is being asked something: taps wait.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final hasPin = await widget.pins.hasPin();
    final hasFingerprint = await widget.biometrics.available();
    if (!mounted) return;
    setState(() {
      _mode = hasPin ? _Mode.enter : _Mode.make;
      _hasFingerprint = hasFingerprint;
    });
    await _checkWait();
    _askByItself();
  }

  @override
  void didUpdateWidget(LockScreen old) {
    super.didUpdateWidget(old);
    _askByItself();
  }

  void _askByItself() {
    if (_asked || !widget.askFingerprint) return;
    if (_mode != _Mode.enter || !_hasFingerprint) return;
    _asked = true;
    // Ask once the screen is on show.
    WidgetsBinding.instance.addPostFrameCallback((_) => _fingerprint());
  }

  Future<void> _fingerprint() async {
    if (_busy || !mounted) return;
    _busy = true;
    final ok = await widget.biometrics.authenticate(
      AppL10n.of(context).fpReasonOpen,
    );
    _busy = false;
    if (!ok || !mounted) return;
    await widget.pins.clearTries();
    if (mounted) widget.onUnlocked();
  }

  Future<void> _forgot() async {
    if (_busy) return;
    final t = AppL10n.of(context);
    _busy = true;
    // Ask again: a fingerprint may have been added since the screen opened.
    final available = await widget.biometrics.available();
    final ok =
        available && await widget.biometrics.authenticate(t.fpReasonForgot);
    _busy = false;
    if (!mounted) return;
    setState(() {
      _typed = '';
      if (!available) {
        _error = t.fpNone;
      } else if (ok) {
        _error = null;
        _mode = _Mode.make;
      }
    });
  }

  void _digit(String d) {
    if (_busy || _mode == _Mode.loading || _typed.length >= pinLength) return;
    if (_mode == _Mode.enter && _wait > Duration.zero) return;
    setState(() {
      _typed += d;
      _error = null;
    });
    if (_typed.length == pinLength) _complete();
  }

  void _backspace() {
    if (_busy || _typed.isEmpty) return;
    setState(() => _typed = _typed.substring(0, _typed.length - 1));
  }

  Future<void> _complete() async {
    final t = AppL10n.of(context);
    final pin = _typed;
    if (_mode == _Mode.make) {
      setState(() {
        _first = pin;
        _typed = '';
        _mode = _Mode.again;
      });
    } else if (_mode == _Mode.again && pin != _first) {
      setState(() {
        _typed = '';
        _error = t.pinNoMatch;
        _mode = _Mode.make;
      });
    } else {
      _busy = true;
      final bool ok;
      if (_mode == _Mode.again) {
        await widget.pins.setPin(pin);
        ok = true;
      } else {
        ok = await widget.pins.attempt(pin, widget.now());
        if (!ok) await _checkWait();
      }
      _busy = false;
      if (!mounted) return;
      if (ok) {
        widget.onUnlocked();
      } else {
        setState(() {
          _typed = '';
          _error = t.pinWrong;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final scheme = Theme.of(context).colorScheme;
    final title = switch (_mode) {
      _Mode.loading => '',
      _Mode.make => t.pinMake,
      _Mode.again => t.pinAgain,
      _Mode.enter => t.pinEnter,
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  t.appName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 16),
                _dots(scheme.primary),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
                  child: Center(
                    child: Text(
                      _mode == _Mode.enter && _wait > Duration.zero
                          // Rounded up, so it never says "0 seconds".
                          ? t.pinWait((_wait.inMilliseconds / 1000).ceil())
                          : _error ?? '',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: scheme.error, fontSize: 15),
                    ),
                  ),
                ),
                // A number pad reads left to right in Urdu too.
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: _pad(t, scheme),
                ),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: _mode == _Mode.enter
                      ? TextButton(onPressed: _forgot, child: Text(t.pinForgot))
                      : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dots(Color color) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    textDirection: TextDirection.ltr,
    children: [
      for (var i = 0; i < pinLength; i++)
        Container(
          key: Key(i < _typed.length ? 'dot-on-$i' : 'dot-off-$i'),
          width: 18,
          height: 18,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: color, width: 2),
            color: i < _typed.length ? color : null,
          ),
        ),
    ],
  );

  Widget _pad(AppL10n t, ColorScheme scheme) {
    Widget key(String id, Widget child, VoidCallback onTap, [String? label]) =>
        Padding(
          padding: const EdgeInsets.all(5),
          child: Semantics(
            label: label,
            button: true,
            child: Material(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('pin-$id'),
                onTap: onTap,
                child: Center(child: child),
              ),
            ),
          ),
        );
    Widget digit(String d) => key(
      d,
      // The keys have a fixed size, so the number shrinks to fit large text.
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          d,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
      ),
      () => _digit(d),
    );
    final cells = [
      for (var i = 1; i <= 9; i++) digit('$i'),
      _mode == _Mode.enter && _hasFingerprint
          ? key(
              'fingerprint',
              const Icon(Icons.fingerprint, size: 34),
              _fingerprint,
              t.fpUse,
            )
          : const SizedBox(),
      digit('0'),
      key(
        'delete',
        const Icon(Icons.backspace_outlined),
        _backspace,
        t.deleteKey,
      ),
    ];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 300),
      child: Column(
        children: [
          for (var row = 0; row < 4; row++)
            SizedBox(
              height: 70,
              child: Row(
                children: [
                  for (var col = 0; col < 3; col++)
                    Expanded(child: cells[row * 3 + col]),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
