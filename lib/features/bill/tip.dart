import 'package:flutter/material.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/theme.dart';

/// The tip, from nothing to 30%. The coin above shows how it feels about it.
class TipDial extends StatelessWidget {
  const TipDial({
    super.key,
    required this.percent,
    required this.cents,
    required this.onChanged,
  });
  final int percent, cents;
  final ValueChanged<int> onChanged;
  static const max = 30, inset = 18.0;

  String get _word => switch (percent) {
    0 => 'Nothing at all?',
    < 8 => 'It was fine.',
    < 14 => 'Pretty good.',
    < 20 => 'Really good.',
    < 26 => 'Loved it.',
    _ => 'Best meal ever.',
  };

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('$percent%', style: T.number.copyWith(fontSize: 50, height: 1.1)),
      const SizedBox(height: 4),
      Text(
        '$_word ${money(cents)} tip',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: T.small.copyWith(
          fontSize: 15,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      const SizedBox(height: 16),
      LayoutBuilder(
        builder: (_, box) {
          void at(Offset p) => onChanged(
            ((p.dx - inset) / (box.maxWidth - inset * 2) * max).round().clamp(
              0,
              max,
            ),
          );
          return Semantics(
            slider: true,
            label: 'Tip',
            value: '$percent percent',
            increasedValue: '${(percent + 1).clamp(0, max)} percent',
            decreasedValue: '${(percent - 1).clamp(0, max)} percent',
            onIncrease: () => onChanged((percent + 1).clamp(0, max)),
            onDecrease: () => onChanged((percent - 1).clamp(0, max)),
            child: GestureDetector(
              key: const ValueKey('tip'),
              behavior: HitTestBehavior.opaque,
              onHorizontalDragDown: (d) => at(d.localPosition),
              onHorizontalDragUpdate: (d) => at(d.localPosition),
              child: SizedBox(
                height: 64,
                width: double.infinity,
                child: TweenAnimationBuilder(
                  tween: Tween(end: percent / max),
                  // Only smooths the hop from one percent to the next.
                  duration: M.of(context, const Duration(milliseconds: 90)),
                  builder: (_, v, __) => CustomPaint(painter: _DialPainter(v)),
                ),
              ),
            ),
          );
        },
      ),
    ],
  );
}

class _DialPainter extends CustomPainter {
  _DialPainter(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    const inset = TipDial.inset, max = TipDial.max;
    final w = size.width - inset * 2, x = inset + w * v, y = size.height / 2;
    // Ticks that rise around the thumb, like a wave under a finger.
    for (var i = 0; i <= max; i++) {
      final tx = inset + w * i / max;
      final near = 1 - ramp((tx - x).abs(), 0, 62), five = i % 5 == 0;
      final h = (five ? 9.0 : 5.0) + 15 * near * near;
      canvas.drawLine(
        Offset(tx, y - h),
        Offset(tx, y + h),
        Paint()
          ..color = tx <= x ? C.ink : const Color(0xFFC4C4CA)
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(
      Offset(x, y + 3),
      17,
      Paint()
        ..color = const Color(0x40000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(Offset(x, y), 17, Paint()..color = C.coin);
    canvas.drawCircle(
      Offset(x, y),
      17,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(_DialPainter o) => o.v != v;
}
