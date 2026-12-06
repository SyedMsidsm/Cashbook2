import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';

/// The intro's moments, in milliseconds, copied from the approved preview
/// logo-concepts/name-intro.html: his name first, then the logo is drawn.
const introLength = 3000;

/// When the logo starts to be drawn, after his name has arrived.
const logoFrom = 1250;

/// How far through the part that starts at [from] and lasts [length] we are.
double introPart(
  double ms,
  int from,
  int length, [
  Curve curve = Curves.ease,
]) => curve.transform(((ms - from) / length).clamp(0.0, 1.0));

/// One piece of the logo, the bahi (a ledger closed with its flap), on a
/// 256 x 256 square. The app icon (drawable/ic_book.xml) has the same shapes.
typedef _Piece = ({Path path, Color color});

List<_Piece> _pieces() {
  const corner = Radius.circular(12);
  final book = Path()
    ..fillType = PathFillType.evenOdd
    ..moveTo(64, 36)
    ..lineTo(192, 36)
    ..arcToPoint(const Offset(204, 48), radius: corner)
    ..lineTo(204, 57)
    ..lineTo(110, 128)
    ..lineTo(204, 199)
    ..lineTo(204, 208)
    ..arcToPoint(const Offset(192, 220), radius: corner)
    ..lineTo(64, 220)
    ..arcToPoint(const Offset(52, 208), radius: corner)
    ..lineTo(52, 48)
    ..arcToPoint(const Offset(64, 36), radius: corner)
    ..close()
    // The spine's slit.
    ..addRect(const Rect.fromLTRB(76, 36, 88, 220));
  final flap = Path()
    ..moveTo(204, 73)
    ..lineTo(204, 183)
    ..lineTo(131, 128)
    ..close();
  Path ring(double r) => Path()
    // From the top, so that it is drawn from there.
    ..addArc(
      Rect.fromCircle(center: const Offset(136, 128), radius: r),
      -pi / 2,
      2 * pi - .001,
    );
  return [
    (path: book, color: CbColors.cream),
    (path: flap, color: CbColors.gold),
    (path: ring(22), color: CbColors.gold),
    // The knot's eye shows the blue through.
    (path: ring(9), color: CbColors.blue),
  ];
}

/// The first [part] (0 to 1) of everything [path] goes along.
Path _upTo(Path path, double part) {
  final lines = path.computeMetrics().toList();
  var left = lines.fold(0.0, (sum, line) => sum + line.length) * part;
  final drawn = Path();
  for (final line in lines) {
    if (left <= 0) break;
    drawn.addPath(line.extractPath(0, min(left, line.length)), Offset.zero);
    left -= line.length;
  }
  return drawn;
}

/// The logo being drawn by hand, then filled in.
class BahiPainter extends CustomPainter {
  const BahiPainter(this.ms);

  /// Milliseconds since the intro began.
  final double ms;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 256);
    final pieces = _pieces();

    final filled = introPart(ms, 2350, 450);
    if (filled > 0) {
      for (final (i, piece) in pieces.indexed) {
        // A blue gap round the knot parts it from the flap.
        if (i == 2) {
          canvas.drawCircle(
            const Offset(136, 128),
            28,
            Paint()..color = CbColors.blue.withValues(alpha: filled),
          );
        }
        canvas.drawPath(
          piece.path,
          Paint()..color = piece.color.withValues(alpha: filled),
        );
      }
    }

    // The outlines, one after another; they fade once the colour is in.
    final fading = 1 - introPart(ms, 2600, 300);
    if (fading <= 0) return;
    for (final (i, piece) in pieces.indexed) {
      final drawn = introPart(ms, logoFrom + i * 220, 600, Curves.easeInOut);
      if (drawn <= 0) continue;
      canvas.drawPath(
        _upTo(piece.path, drawn),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeJoin = StrokeJoin.round
          ..color = piece.color.withValues(alpha: fading),
      );
    }
  }

  @override
  bool shouldRepaint(BahiPainter old) => old.ms != ms;
}
