import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/face.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// One friend's slip. Swipe it off, or tap the circle, when they have paid.
class Strip extends StatefulWidget {
  const Strip({
    super.key,
    required this.friend,
    required this.cents,
    required this.dishes,
    required this.paid,
    required this.onPaid,
  });
  final Friend friend;
  final int cents;
  final List<Dish> dishes;
  final bool paid;

  /// Null when there is nothing to pay back.
  final ValueChanged<bool>? onPaid;
  @override
  State<Strip> createState() => _StripState();
}

class _StripState extends State<Strip> with TickerProviderStateMixin {
  /// How far the slip has been pulled, in pixels.
  late final _x = AnimationController.unbounded(vsync: this);

  /// 1 is a full slip, 0 is a slim line that says paid.
  late final _open = AnimationController(
    vsync: this,
    value: widget.paid ? 0 : 1,
  );
  bool _gone = false, _ripped = false;

  @override
  void dispose() {
    _x.dispose();
    _open.dispose();
    super.dispose();
  }

  void _move(DragUpdateDetails d) {
    if (_gone) return;
    final v = _x.value + d.delta.dx;
    _x.value = v < 0 ? v * .5 : v;
    // The holes let go one after the other. You feel when it's free.
    final ripped = _x.value > 90;
    if (ripped && !_ripped) HapticFeedback.mediumImpact();
    _ripped = ripped;
  }

  void _end(DragEndDetails d) {
    if (_gone) return;
    final v = d.velocity.pixelsPerSecond.dx;
    if (_x.value + project(v) > context.size!.width * .5) {
      _tear(v);
    } else {
      springTo(_x, 0, M.flick, velocity: v);
    }
  }

  Future<void> _tear([double speed = 0]) async {
    if (_gone || widget.onPaid == null) return;
    setState(() => _gone = true);
    final still = calm(context), w = MediaQuery.sizeOf(context).width;
    if (!still) {
      final far = w * 1.25 - _x.value;
      await _x.animateTo(
        w * 1.25,
        duration: Duration(
          milliseconds: (far / (speed.clamp(1500, 4000)) * 1000).round(),
        ),
        curve: speed > 700 ? Curves.linear : Curves.easeIn,
      );
    }
    if (!mounted) return;
    widget.onPaid!(true);
    await _open.animateTo(0, duration: M.of(context, M.base), curve: M.out);
    if (!mounted) return;
    _x.value = 0;
    setState(() => _gone = false);
  }

  void _untear() {
    widget.onPaid!(false);
    _open.animateTo(1, duration: M.of(context, M.slow), curve: M.out);
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_x, _open]),
    builder: (context, _) {
      final open = _open.value, pull = _x.value;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          // What is left when the slip is gone.
          if (open < 1 || pull > 0)
            Positioned.fill(
              child: Opacity(
                opacity: 1 - open,
                child: OverflowBox(
                  minHeight: 0,
                  maxHeight: double.infinity,
                  child: _paid(),
                ),
              ),
            ),
          ClipRect(
            clipper: const _Sides(),
            child: SizedBox(
              height: _slim + (_tall - _slim) * open,
              child: open == 0
                  ? const SizedBox(width: double.infinity)
                  : Opacity(
                      opacity: ramp(open, .1, .8),
                      child: Transform(
                        // Hinges at the far bottom corner, like paper would.
                        alignment: Alignment.bottomRight,
                        transform: Matrix4.identity()
                          ..translateByDouble(pull, pull.abs() * .05, 0, 1)
                          ..rotateZ(pull.clamp(0, 500) * .00042),
                        child: OverflowBox(
                          minHeight: _tall,
                          maxHeight: _tall,
                          alignment: Alignment.topCenter,
                          child: _slip(pull),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      );
    },
  );

  static const _slim = 60.0, _tall = 104.0;

  Widget _slip(double pull) => GestureDetector(
    // The blank paper between the words can be grabbed too.
    behavior: HitTestBehavior.opaque,
    onHorizontalDragStart: widget.onPaid == null
        ? null
        : (_) {
            if (!_gone) _x.stop();
          },
    onHorizontalDragUpdate: widget.onPaid == null ? null : _move,
    onHorizontalDragEnd: widget.onPaid == null ? null : _end,
    child: PhysicalShape(
      clipper: const StubClipper(),
      color: Colors.white,
      elevation: 3 + ramp(pull, 0, 90) * 9,
      shadowColor: const Color(0x55000000),
      child: SizedBox(
        height: _tall,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 14, 12),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Row(
              children: [
                FaceBadge(
                  widget.friend,
                  size: MediaQuery.sizeOf(context).width < 350 ? 44 : 58,
                  joy: ramp(pull, 0, 110) * .7 + .3,
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.friend.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.strong,
                      ),
                      const SizedBox(height: 5),
                      Text(
                        widget.dishes.map((d) => d.emoji).join(' '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        semanticsLabel: widget.dishes
                            .map((d) => d.name)
                            .join(', '),
                        style: const TextStyle(fontSize: 19, height: 1.2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 88),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      money(widget.cents),
                      style: T.number.copyWith(fontSize: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Press(
                  key: ValueKey('paid-${widget.friend.id}'),
                  label: '${widget.friend.name} has paid',
                  scale: .9,
                  onTap: _tear,
                  child: SizedBox(
                    width: 44,
                    height: 48,
                    child: Center(
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFF8E8E96),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _paid() => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.2,
    child: Press(
      key: ValueKey('undo-${widget.friend.id}'),
      onTap: widget.paid && widget.onPaid != null ? _untear : null,
      child: SizedBox(
        height: _slim,
        child: Row(
          children: [
            const SizedBox(width: 20),
            FaceBadge(widget.friend, size: 42, joy: widget.paid ? 1 : .3),
            const SizedBox(width: 13),
            Expanded(
              child: Text(
                widget.friend.isYou
                    ? 'You paid the bill'
                    : widget.cents == 0
                    ? '${widget.friend.name} had nothing'
                    : '${widget.friend.name} paid you back',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15, color: C.ink),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              money(widget.cents),
              style: T.strong.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 13),
            AnimatedScale(
              scale: widget.paid ? 1 : 0,
              duration: M.of(context, M.slow),
              curve: Curves.easeOutBack,
              child: const Icon(Icons.check_circle, size: 30, color: C.green),
            ),
            const SizedBox(width: 21),
          ],
        ),
      ),
    ),
  );
}

/// Lets a slip fly out sideways, but not over its neighbours' space.
class _Sides extends CustomClipper<Rect> {
  const _Sides();
  @override
  Rect getClip(Size s) =>
      Rect.fromLTRB(-999, -60, s.width + 999, s.height + 90);
  @override
  bool shouldReclip(_Sides o) => false;
}

/// A slip with a row of half holes along the top and bottom.
class StubClipper extends CustomClipper<Path> {
  const StubClipper();
  @override
  Path getClip(Size s) {
    const r = 3.5;
    final n = ((s.width - 24) / 14).floor(), gap = (s.width - 24) / n;
    final p = Path()..moveTo(0, 0);
    for (var i = 0; i < n; i++) {
      final x = 12 + (i + .5) * gap;
      p
        ..lineTo(x - r, 0)
        ..arcToPoint(
          Offset(x + r, 0),
          radius: const Radius.circular(r),
          clockwise: false,
        );
    }
    p
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height);
    for (var i = n - 1; i >= 0; i--) {
      final x = 12 + (i + .5) * gap;
      p
        ..lineTo(x + r, s.height)
        ..arcToPoint(
          Offset(x - r, s.height),
          radius: const Radius.circular(r),
          clockwise: false,
        );
    }
    return p
      ..lineTo(0, s.height)
      ..close();
  }

  @override
  bool shouldReclip(StubClipper o) => false;
}
