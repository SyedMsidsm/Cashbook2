import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import 'book_painter.dart';

/// How long the still picture stays when "reduce motion" is on.
const introStillFor = Duration(milliseconds: 800);

/// The approved intro (spec §4). Shown on a cold start only; tap to skip.
/// It leaves by sliding up, showing the lock screen underneath.
class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key, required this.onDone, this.onScreen});
  final VoidCallback onDone;

  /// Playing waits for this, or the start is lost behind the phone's own
  /// start-up screen.
  final Future<void>? onScreen;

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen>
    with TickerProviderStateMixin {
  // "preserve": "reduce motion" is handled here, not by speeding everything up.
  late final _play = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: introLength),
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
    animationBehavior: AnimationBehavior.preserve,
  );
  Timer? _still;
  bool _started = false;
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    final onScreen = widget.onScreen;
    if (onScreen == null) {
      _begin();
    } else {
      onScreen.then((_) {
        if (mounted && !_lift.isAnimating) _begin();
      });
    }
  }

  void _begin() {
    if (_reduceMotion) {
      // It simply appears.
      _play.value = 1;
      _still = Timer(introStillFor, widget.onDone);
    } else {
      _play.forward().then((_) => _leave());
    }
  }

  void _leave() {
    if (!mounted || _lift.isAnimating || _lift.isCompleted) return;
    _lift.forward().then((_) {
      if (mounted) widget.onDone();
    });
  }

  void _skip() {
    if (_reduceMotion) {
      _still?.cancel();
      widget.onDone();
    } else {
      _play.stop();
      _leave();
    }
  }

  @override
  void dispose() {
    _still?.cancel();
    _play.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: const Key('intro'),
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedBuilder(
        animation: Listenable.merge([_play, _lift]),
        builder: (context, _) {
          final ms = _play.value * introLength;
          return FractionalTranslation(
            translation: Offset(
              0,
              -const Cubic(.7, 0, .25, 1).transform(_lift.value),
            ),
            child: ColoredBox(
              color: CbColors.blue,
              // The app's name as in the approved preview, in both languages.
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: LayoutBuilder(
                  builder: (context, box) => _scene(box, ms),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// The preview's picture, 100 wide and 178 high, as large as the screen
  /// takes. [u] is one of those units.
  Widget _scene(BoxConstraints box, double ms) {
    final u = min(box.maxWidth, box.maxHeight * 9 / 16) / 100;
    // His name arrives large in the middle, then settles under the logo.
    final settled = introPart(ms, 1200, 550, const Cubic(.6, 0, .2, 1));
    final app = introPart(ms, 2500, 450);
    return Center(
      child: SizedBox(
        width: 100 * u,
        height: 178 * u,
        child: Stack(
          children: [
            Positioned(
              left: 18 * u,
              top: 39 * u,
              child: CustomPaint(
                size: Size.square(64 * u),
                painter: BahiPainter(ms),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 114 * u,
              child: Transform.translate(
                offset: Offset(0, -27 * u * (1 - settled)),
                child: Transform.scale(
                  scale: 1.3 - .3 * settled,
                  child: _fitted(_hisName(u, ms)),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 128 * u,
              child: Opacity(
                opacity: app,
                child: Transform.translate(
                  offset: Offset(0, 3 * u * (1 - app)),
                  child: _fitted(
                    _words('Cash Book', 13.5 * u, FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Made smaller rather than ever running off the picture.
  Widget _fitted(Widget words) => Center(
    child: FittedBox(fit: BoxFit.scaleDown, child: words),
  );

  /// The letters come one by one while the gold line is written under them.
  Widget _hisName(double u, double ms) {
    const name = "Abul Hassan's";
    final line = introPart(ms, 200, 950, const Cubic(.45, 0, .35, 1));
    return Semantics(
      label: name,
      excludeSemantics: true,
      child: IntrinsicWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < name.length; i++) _letter(name, i, u, ms),
              ],
            ),
            Transform(
              transform: Matrix4.diagonal3Values(line, 1, 1),
              child: Container(
                key: const Key('name-line'),
                height: 1.1 * u,
                decoration: BoxDecoration(
                  color: CbColors.nameLine,
                  borderRadius: BorderRadius.circular(u),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _letter(String name, int i, double u, double ms) {
    // It pops in: a little past its place, and back.
    final popped = introPart(
      ms,
      100 + i * 55,
      420,
      const Cubic(.2, 1.5, .4, 1),
    );
    return Opacity(
      key: Key('letter-$i'),
      opacity: popped.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, 7 * u * (1 - popped)),
        child: Transform.scale(
          scale: .6 + .4 * popped,
          // A space on its own would take no room.
          child: _words(name[i] == ' ' ? ' ' : name[i], 9 * u, FontWeight.w700),
        ),
      ),
    );
  }

  Widget _words(String text, double size, FontWeight weight) => Text(
    text,
    textScaler: TextScaler.noScaling,
    style: TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      fontWeight: weight,
      fontVariations: [FontVariation.weight(weight.value.toDouble())],
      color: Colors.white,
      height: 1.2,
      decoration: TextDecoration.none,
    ),
  );
}
