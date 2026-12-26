import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'face.dart';
import 'motion.dart';
import 'theme.dart';

/// The coin, whole or cut in two. [gap] is how far apart the halves are, as a
/// share of its size. [slide] moves them along the cut, as in the logo.
void paintCoin(
  Canvas canvas,
  Face coin, {
  double angle = Logo.cut,
  double gap = 0,
  double slide = 0,
  double spin = 0,
  bool face = true,
}) {
  if (coin.r < .5) return;
  void body(Canvas c) {
    if (face) {
      paintFace(c, coin, C.coin, shade: gap == 0 && slide == 0);
    } else {
      c.drawCircle(coin.at, coin.r, Paint()..color = C.coin);
    }
  }

  if (gap.abs() < .001 && slide.abs() < .001) return body(canvas);
  final along = Offset(math.cos(angle), math.sin(angle));
  final away = Offset(-along.dy, along.dx), r = coin.r;
  for (final side in [-1.0, 1.0]) {
    final by = away * (side * gap * r) + along * (side * slide * r);
    canvas
      ..save()
      ..translate(coin.at.dx + by.dx, coin.at.dy + by.dy)
      ..rotate(side * spin)
      ..rotate(angle)
      ..clipRect(
        side < 0
            ? Rect.fromLTRB(-r * 1.6, -r * 1.6, r * 1.6, 0)
            : Rect.fromLTRB(-r * 1.6, 0, r * 1.6, r * 1.6),
      )
      ..rotate(-angle)
      ..translate(-coin.at.dx, -coin.at.dy);
    body(canvas);
    canvas.restore();
  }
}

/// The logo: a coin cut fairly in two.
class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 40, this.t = 1});
  final double size;

  /// 0 is a whole coin, 1 is cut.
  final double t;
  static const cut = -.62, slide = .2, gap = .05;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter(t));
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) => paintCoin(
    canvas,
    Face(at: size.center(Offset.zero), r: size.width * .42),
    gap: Logo.gap * t,
    slide: Logo.slide * t,
    face: false,
  );
  @override
  bool shouldRepaint(_LogoPainter o) => o.t != t;
}

/// Paper scraps thrown up from [from]. [t] is seconds since they left.
void paintParty(Canvas canvas, Size size, Offset from, double t) {
  if (t <= 0 || t > 2.6) return;
  final rnd = math.Random(4);
  for (var i = 0; i < 90; i++) {
    final a = rnd.nextDouble() * math.pi * 2, v = 90 + rnd.nextDouble() * 420;
    final drag = (1 - math.exp(-2.2 * t)) / 2.2, sway = rnd.nextDouble() * 6;
    final p =
        from +
        Offset(
          math.cos(a) * v * drag + math.sin(t * 4 + sway) * 10 * t,
          (math.sin(a) * v - 330) * drag + 190 * t * t,
        );
    canvas
      ..save()
      ..translate(p.dx, p.dy)
      ..rotate(sway + t * (rnd.nextDouble() * 8 - 4))
      ..scale(1, math.cos(t * 7 + sway));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -6, 8, 12),
        const Radius.circular(2),
      ),
      Paint()
        ..color = [
          ...C.friends.take(5),
          C.coin,
        ][i % 6].withValues(alpha: ramp(t, 0, .06) * (1 - ramp(t, 1.9, 2.6))),
    );
    canvas.restore();
  }
}
