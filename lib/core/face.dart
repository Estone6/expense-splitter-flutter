import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'store.dart';
import 'theme.dart';

/// Someone at the table. Holds how they move and feel right now.
class Face {
  Face({this.at = Offset.zero, this.r = 0});
  Offset at, speed = Offset.zero;
  double r, rSpeed = 0;

  /// Squash. Above zero is wide and flat, below is tall and thin.
  double squash = 0, squashSpeed = 0;
  Offset look = Offset.zero;

  /// 0 is content, 1 is delighted. Below 0 is let down.
  double joy = .3;

  /// 1 is wide awake, 0 is asleep and grey.
  double awake = 1;

  /// How far the mouth is open for food.
  double mouth = 0, chew = 0;
  double blink = 0, _cheer = 0, _untilBlink = 1.4;

  void poke([double how = 1]) => squashSpeed += 7 * how;
  void cheer(double seconds) => _cheer = math.max(_cheer, seconds);
  void hop(double height) => speed += Offset(0, -height);
  void eat() {
    mouth = 1;
    chew = .75;
    cheer(1.3);
    poke(.9);
    speed += const Offset(0, -110);
  }

  /// Moves on by [dt] towards [home] and [size]. Springs all the way, so it
  /// can be sent somewhere else at any moment.
  void tick(
    double dt, {
    required Offset home,
    required double size,
    Offset gaze = Offset.zero,
    double open = 0,
    double mood = .3,
    bool asleep = false,
  }) {
    double ease(double from, double to, double rate) =>
        from + (to - from) * (1 - math.exp(-dt * rate));
    speed += ((home - at) * 120 - speed * 13) * dt;
    at += speed * dt;
    rSpeed += ((size - r) * 130 - rSpeed * 14) * dt;
    r = math.max(0, r + rSpeed * dt);
    squashSpeed += (-squash * 420 - squashSpeed * 11) * dt;
    squash = (squash + squashSpeed * dt).clamp(-.35, .35);
    look = Offset(ease(look.dx, gaze.dx, 10), ease(look.dy, gaze.dy, 10));
    awake = ease(awake, asleep ? 0 : 1, 9);
    mouth = ease(mouth, open, open > mouth ? 16 : 14);
    chew = math.max(0, chew - dt);
    _cheer = math.max(0, _cheer - dt);
    joy = ease(joy, _cheer > 0 ? 1 : mood, 10);
    _untilBlink -= dt;
    blink = math.sin(ramp(-_untilBlink, 0, .16) * math.pi);
    if (_untilBlink < -.16) _untilBlink = 2.1 + (at.dx * 3 + r * 7) % 2.6;
  }
}

/// Draws [f] in [color]. [hair] picks one of a few looks; null is a plain coin.
void paintFace(
  Canvas canvas,
  Face f,
  Color color, {
  int? hair,
  bool shade = true,
}) {
  final r = f.r;
  if (r < .5) return;
  final skin = Color.lerp(const Color(0xFFD9D9DE), color, f.awake)!;
  if (shade) {
    canvas.drawOval(
      Rect.fromCenter(
        center: f.at + Offset(0, r * 1.12),
        width: r * 1.35 * (1 + f.squash),
        height: r * .2,
      ),
      Paint()
        ..color = const Color(0x24000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .09 + .1),
    );
  }
  canvas
    ..save()
    ..translate(f.at.dx, f.at.dy);
  // Stretches the way it is flying.
  final pull = math.min(f.speed.distance / 5200, .22), way = f.speed.direction;
  canvas
    ..rotate(way)
    ..scale(1 + pull, 1 / (1 + pull))
    ..rotate(-way)
    ..scale(1 + f.squash, 1 - f.squash)
    ..scale(r);
  final dark = Color.lerp(skin, Colors.black, .42)!;
  if (hair != null) _hair(canvas, hair, dark);
  canvas.drawCircle(
    Offset.zero,
    1,
    Paint()
      ..shader = RadialGradient(
        center: const Alignment(-.35, -.45),
        radius: 1.15,
        colors: [
          Color.lerp(skin, Colors.white, .26)!,
          Color.lerp(skin, Colors.black, .05)!,
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
  );
  _features(canvas, f, hair);
  canvas.restore();
}

/// Behind the head, so only what sticks out shows.
void _hair(Canvas c, int style, Color dark) {
  final fill = Paint()..color = dark;
  final line = Paint()
    ..color = dark
    ..style = PaintingStyle.stroke
    ..strokeWidth = .13
    ..strokeCap = StrokeCap.round;
  switch (style % 5) {
    case 0: // a sprout
      for (final x in [-.26, 0.0, .26]) {
        c.drawPath(
          Path()
            ..moveTo(0, -.94)
            ..quadraticBezierTo(x * .4, -1.2, x, -1.27 + x.abs() * .35),
          line,
        );
      }
    case 1: // short and spiky
      for (var i = -2; i <= 2; i++) {
        c
          ..save()
          ..rotate(i * .3);
        c.drawPath(
          Path()
            ..moveTo(-.2, -.9)
            ..lineTo(0, -1.24)
            ..lineTo(.2, -.9)
            ..close(),
          fill,
        );
        c.restore();
      }
    case 2: // a bun
      c.drawCircle(const Offset(0, -1.12), .3, fill);
    case 3: // two buns
      c.drawCircle(const Offset(-.68, -.84), .29, fill);
      c.drawCircle(const Offset(.68, -.84), .29, fill);
    case 4: // curls
      for (var i = -3; i <= 3; i++) {
        final a = -math.pi / 2 + i * .33;
        c.drawCircle(Offset(math.cos(a), math.sin(a)) * .98, .21, fill);
      }
  }
}

void _features(Canvas canvas, Face f, int? hair) {
  canvas
    ..save()
    ..translate(f.look.dx * .17, f.look.dy * .15 - .02);
  final ink = Paint()..color = C.ink;
  final line = Paint()
    ..color = C.ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = .068
    ..strokeCap = StrokeCap.round;
  final happy = ramp(f.joy, .72, .95), asleep = 1 - f.awake;
  final gulp = f.chew > 0 && f.mouth < .5;
  for (final side in [-1.0, 1.0]) {
    final x = side * .31;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(side * .55, .2), width: .22, height: .14),
      Paint()..color = Colors.white.withValues(alpha: .34 * f.awake),
    );
    if (asleep > .5 || happy > .5) {
      // Smiling eyes curve up, sleeping eyes curve down.
      final bend = asleep > .5 ? .1 : -.13;
      canvas.drawPath(
        Path()
          ..moveTo(x - .11, -.08)
          ..quadraticBezierTo(x, -.08 + bend * 1.5, x + .11, -.08),
        line,
      );
    } else {
      final wide = 1 + .22 * f.mouth;
      final tall = .3 * (1 - f.blink) * (1 - happy) * wide + .035;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(x, -.1),
          width: .19 * wide,
          height: tall,
        ),
        ink,
      );
      if (tall > .15) {
        canvas.drawCircle(
          Offset(x + .035 + f.look.dx * .02, -.16),
          .038,
          Paint()..color = Colors.white,
        );
      }
      // Worried brows.
      final sad = ramp(-f.joy, .1, .8);
      if (sad > 0) {
        canvas.drawLine(
          Offset(x - .12, -.34 - side * .055 * sad),
          Offset(x + .12, -.34 + side * .055 * sad),
          line..color = C.ink.withValues(alpha: sad),
        );
        line.color = C.ink;
      }
    }
    if (hair == 1) {
      canvas.drawCircle(
        Offset(x, -.09),
        .245,
        Paint()
          ..color = C.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = .055,
      );
    }
  }
  if (hair == 1) {
    canvas.drawLine(const Offset(-.07, -.1), const Offset(.07, -.1), line);
  }

  if (f.mouth > .08) {
    // Open wide: a grin that drops, so it never looks like a frown.
    final m = f.mouth, wide = .17 + .12 * m, top = .15, deep = .1 + .46 * m;
    final hole = Path()
      ..moveTo(-wide, top)
      ..quadraticBezierTo(0, top + .05, wide, top)
      ..cubicTo(
        wide * 1.15,
        top + deep,
        wide * .6,
        top + deep * 1.2,
        0,
        top + deep * 1.2,
      )
      ..cubicTo(
        -wide * .6,
        top + deep * 1.2,
        -wide * 1.15,
        top + deep,
        -wide,
        top,
      )
      ..close();
    canvas
      ..drawPath(hole, ink)
      ..drawPath(hole, line)
      ..save()
      ..clipPath(hole)
      ..drawOval(
        Rect.fromCenter(
          center: Offset(0, top + deep * 1.25),
          width: wide * 1.5,
          height: deep * .8,
        ),
        Paint()..color = const Color(0xFFFF6F70),
      )
      ..restore();
  } else if (gulp) {
    // Chewing.
    final k = math.sin(f.chew * 26);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(.03 * k, .28),
        width: .2 + .07 * k,
        height: .1 - .04 * k,
      ),
      ink,
    );
  } else {
    final laugh = ramp(f.joy, .45, 1), wide = .15 + .08 * f.joy.abs();
    final sink = .22 * f.joy.clamp(-1.0, .5) * 1.1 + .22 * laugh;
    final y = .2 + .08 * ramp(-f.joy, 0, 1);
    final mouth = Path()
      ..moveTo(-wide, y)
      ..quadraticBezierTo(0, y + .07 * f.awake + sink, wide, y);
    if (laugh > .05) {
      canvas.drawPath(
        Path.from(mouth)..quadraticBezierTo(0, y + .05 * laugh, -wide, y),
        ink,
      );
    }
    canvas.drawPath(mouth, line);
  }
  canvas.restore();
}

/// A friend's face, sitting still. Changes of mood are animated.
class FaceBadge extends StatelessWidget {
  const FaceBadge(this.friend, {super.key, this.size = 44, this.joy = .3});
  final Friend friend;
  final double size, joy;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder(
      tween: Tween(end: joy),
      duration: M.of(context, M.base),
      curve: M.out,
      builder: (_, joy, __) => CustomPaint(
        size: Size.square(size),
        painter: _BadgePainter(friend, joy),
      ),
    ),
  );
}

class _BadgePainter extends CustomPainter {
  _BadgePainter(this.friend, this.joy);
  final Friend friend;
  final double joy;
  @override
  void paint(Canvas canvas, Size size) => paintFace(
    canvas,
    // Room above for the hair.
    Face(at: Offset(size.width / 2, size.height * .56), r: size.width * .42)
      ..joy = joy,
    friend.color,
    hair: friend.look,
    shade: false,
  );

  @override
  bool shouldRepaint(_BadgePainter o) =>
      o.joy != joy || o.friend.look != friend.look;
}

/// Overlapping faces in a row.
class FaceRow extends StatelessWidget {
  const FaceRow(
    this.friends, {
    super.key,
    this.size = 28,
    this.max = 5,
    this.joy = .3,
  });
  final List<Friend> friends;
  final double size, joy;
  final int max;
  @override
  Widget build(BuildContext context) {
    final show = friends.take(max).toList(), step = size * .78;
    return SizedBox(
      width: show.isEmpty ? 0 : size + step * (show.length - 1),
      height: size,
      child: Stack(
        children: [
          for (final (i, f) in show.indexed)
            Positioned(
              left: i * step,
              child: FaceBadge(f, key: ValueKey(f.id), size: size, joy: joy),
            ),
        ],
      ),
    );
  }
}
