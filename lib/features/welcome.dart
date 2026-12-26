import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/coin.dart';
import '../core/face.dart';
import '../core/motion.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

/// The logo wakes up, and you slice it. Out come your friends.
class Welcome extends StatefulWidget {
  const Welcome({super.key, required this.onDone});
  final VoidCallback onDone;
  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  double _time = 0;

  final _coin = Face(r: 46);

  /// The logo's cut, which closes as the coin wakes up.
  double _logo = 1;

  /// Seconds since the slice, or below zero before it.
  double _cut = -1;
  double _angle = 0, _gap = 0, _gapSpeed = 0;
  final _friends = <Face>[];

  /// Where the finger has just been.
  final _trail = <(Offset, double)>[];
  bool _entered = false;
  Offset _entry = Offset.zero;

  static const _looks = [(0, 0), (1, 1), (2, 2), (3, 3)];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_time == 0) _coin.at = MediaQuery.sizeOf(context).center(Offset.zero);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  Offset get _middle {
    final s = MediaQuery.sizeOf(context);
    return Offset(s.width / 2, s.height * .42);
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    if (!mounted) return;
    _time += dt;
    final size = MediaQuery.sizeOf(context), still = calm(context);
    final awake = _time > .5, big = math.min(size.width * .27, 112.0);
    _logo = 1 - Curves.easeInOutCubic.transform(ramp(_time, .4, .75));
    final finger = _trail.isEmpty ? null : _trail.last.$1;
    _coin.tick(
      dt,
      home: awake
          ? _middle + Offset(0, still ? 0 : math.sin(_time * 2.2) * 4)
          : size.center(Offset.zero),
      size: awake ? big : 46,
      gaze: finger == null
          ? Offset(math.sin(_time * .9) * .5, 0)
          : _towards(_coin.at, finger),
      open: _cut >= 0 ? .6 : 0,
      mood: _cut < 0 && _entered ? -.3 : .3,
    );
    if (_cut >= 0) {
      final before = _cut;
      _cut += dt;
      _gapSpeed += ((.42 - _gap) * 200 - _gapSpeed * 14) * dt;
      _gap += _gapSpeed * dt;
      if (before < .42 && _cut >= .42) _burst();
      for (final (i, f) in _friends.indexed) {
        f.tick(
          dt,
          home: _seat(i, size) + Offset(0, math.sin(_time * 2.4 + i) * 3),
          size: math.min(size.width * .115, 48),
          gaze: Offset(math.sin(_time + i * 2) * .6, 0),
          mood: .4,
        );
      }
    }
    _trail.removeWhere((p) => _time - p.$2 > .16);
    _frame.value++;
  }

  Offset _towards(Offset from, Offset to) {
    final d = to - from;
    return d.distance < 1 ? Offset.zero : d / math.max(d.distance, 60);
  }

  Offset _seat(int i, Size s) {
    final gap = math.min(s.width * .235, 100.0);
    return _middle +
        Offset((i - 1.5) * gap, (i == 0 || i == 3 ? -14 : 14).toDouble());
  }

  void _burst() {
    HapticFeedback.mediumImpact();
    final away = Offset(-math.sin(_angle), math.cos(_angle));
    for (var i = 0; i < 4; i++) {
      final side = i < 2 ? -1.0 : 1.0;
      final flip = away.dx.abs() < .15 || away.dx > 0 ? 1 : -1;
      final f = Face(at: _coin.at + away * (side * flip * 60), r: 8)
        ..speed = Offset((i - 1.5) * 260, -520.0 - (i % 2) * 160)
        ..cheer(1.6);
      _friends.add(f);
    }
    setState(() {});
  }

  void _slice(double angle) {
    if (_cut >= 0 || _time < .7) return;
    HapticFeedback.heavyImpact();
    setState(() {
      _cut = 0;
      _angle = angle;
      _gapSpeed = 3;
    });
  }

  void _down(PointerDownEvent e) {
    _entered = false;
    _trail
      ..clear()
      ..add((e.localPosition, _time));
  }

  void _move(PointerMoveEvent e) {
    final p = e.localPosition;
    _trail.add((p, _time));
    if (_cut >= 0) return;
    final inside = (p - _coin.at).distance < _coin.r;
    if (inside && !_entered) {
      _entered = true;
      _entry = p - e.localDelta;
    }
    // Most of the way across is a cut. A nudge is only a nudge.
    if (_entered && (p - _entry).distance > _coin.r * 1.25) {
      _slice((p - _entry).direction);
    }
  }

  void _up(PointerEvent e) {
    if (_cut < 0 && (e.localPosition - _coin.at).distance < _coin.r) {
      _coin
        ..poke()
        ..cheer(.6);
      HapticFeedback.lightImpact();
    }
    _entered = false;
  }

  @override
  Widget build(BuildContext context) {
    final done = _friends.isNotEmpty;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Listener(
        key: const ValueKey('coin'),
        behavior: HitTestBehavior.opaque,
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _up,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CustomPaint(painter: _WelcomePainter(this, repaint: _frame)),
            SafeArea(
              minimum: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                children: [
                  const Spacer(flex: 66),
                  Enter(
                    delay: 750,
                    child: AnimatedSwitcher(
                      duration: M.slow,
                      reverseDuration: M.quick,
                      switchInCurve: const Interval(.3, 1, curve: M.out),
                      transitionBuilder: swap,
                      child: Column(
                        key: ValueKey(done),
                        children: [
                          Text(
                            done ? 'Fair and square.' : 'Slice the coin.',
                            textAlign: TextAlign.center,
                            style: T.title.copyWith(fontSize: 30),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            done
                                ? 'Feed your friends. Split the bill.'
                                : 'Swipe right across it.',
                            textAlign: TextAlign.center,
                            style: T.small.copyWith(fontSize: 16),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 22),
                  Enter(
                    delay: 900,
                    child: SizedBox(
                      width: 420,
                      child: PillButton(
                        done ? 'Let’s eat' : 'Slice it for me',
                        key: const ValueKey('next'),
                        dark: done,
                        onTap: () => done ? widget.onDone() : _slice(Logo.cut),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomePainter extends CustomPainter {
  _WelcomePainter(this.s, {super.repaint});
  final _WelcomeState s;

  @override
  void paint(Canvas canvas, Size size) {
    final c = s._coin, cut = s._cut;
    if (cut < 0) {
      paintCoin(
        canvas,
        c,
        gap: Logo.gap * s._logo,
        slide: Logo.slide * s._logo,
        face: s._logo < .02,
      );
    } else {
      // The halves spring apart, then shrink into the friends.
      final go = 1 - Curves.easeInBack.transform(ramp(cut, .3, .56));
      if (go > .02) {
        final r = c.r;
        c.r = r * go;
        paintCoin(
          canvas,
          c,
          angle: s._angle,
          gap: s._gap / math.max(go, .3),
          spin: s._gap * .3,
        );
        c.r = r;
      }
      for (final (i, f) in s._friends.indexed) {
        final (color, hair) = _WelcomeState._looks[i];
        paintFace(canvas, f, C.friends[color], hair: hair);
      }
      paintParty(canvas, size, c.at, cut - .42);
    }
    // The blade.
    final t = s._trail;
    if (t.length > 1) {
      for (var i = 1; i < t.length; i++) {
        final k = i / t.length;
        canvas.drawLine(
          t[i - 1].$1,
          t[i].$1,
          Paint()
            ..color = C.ink.withValues(alpha: .85 * k)
            ..strokeWidth = 5 * k
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_WelcomePainter o) => true;
}
