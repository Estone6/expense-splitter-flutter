import 'dart:math' as math;
import 'dart:ui';

/// One dish, as a plate that falls, stacks and can be thrown.
class Plate {
  Plate(this.id);
  final String id;
  Offset at = Offset.zero, before = Offset.zero;
  double r = 14;
  bool held = false;

  /// On its way to someone, or eaten.
  bool gone = false;

  /// Has fallen past the top of the box, which then keeps it in.
  bool inside = false;

  void place(Offset p, [Offset speed = Offset.zero]) {
    at = p;
    before = p - speed * Pile.dt;
    inside = false;
  }
}

/// A small physics box: gravity, walls, and plates that push each other.
class Pile {
  static const dt = 1 / 120;
  final plates = <Plate>[];
  Rect box = Rect.zero;
  double _left = 0;

  Plate? operator [](String id) => plates.where((p) => p.id == id).firstOrNull;

  /// The size at which they fill about half the box.
  double get size => math
      .sqrt(
        box.width * box.height * .46 / (math.max(plates.length, 5) * math.pi),
      )
      .clamp(24, 47);

  void tick(double time) {
    // Equal small steps, so stacks hold still at any frame rate.
    for (_left += time; _left >= dt; _left -= dt) {
      _step();
    }
  }

  void _step() {
    for (final p in plates) {
      p.r += (size - p.r) * .06;
      if (p.held || p.gone) continue;
      var v = (p.at - p.before) * .992;
      // Never faster than a good throw, however hard it was shoved.
      if (v.distance > 13) v = v / v.distance * 13;
      if (v.distance < .015) v = Offset.zero;
      p.before = p.at;
      p.at += v + const Offset(0, 2300 * dt * dt);
    }
    final live = [
      for (final p in plates)
        if (!p.gone) p,
    ];
    for (var pass = 0; pass < 6; pass++) {
      for (final (i, a) in live.indexed) {
        for (final b in live.skip(i + 1)) {
          final gap = b.at - a.at, near = a.r + b.r + 3, far = gap.distance;
          if (far >= near || far == 0) continue;
          final push = gap / far * (near - far);
          if (!a.held) a.at -= push * (b.held ? 1 : .5);
          if (!b.held) b.at += push * (a.held ? 1 : .5);
        }
        _keepIn(a);
      }
    }
  }

  void _keepIn(Plate p) {
    if (p.held) return;
    final v = p.at - p.before;
    final x = p.at.dx.clamp(box.left + p.r, box.right - p.r);
    if (x != p.at.dx) {
      p.at = Offset(x, p.at.dy);
      p.before = Offset(x + v.dx * .35, p.before.dy);
    }
    p.inside |= p.at.dy > box.top + p.r;
    if (p.inside && p.at.dy < box.top + p.r) {
      p.at = Offset(p.at.dx, box.top + p.r);
      p.before = Offset(p.before.dx, p.at.dy + v.dy * .3);
    }
    if (p.at.dy > box.bottom - p.r) {
      p.at = Offset(p.at.dx, box.bottom - p.r);
      // A small bounce, and the floor slows it down.
      p.before = Offset(p.at.dx - v.dx * .9, p.at.dy + v.dy * .28);
    }
  }
}
