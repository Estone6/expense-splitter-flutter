import 'package:flutter/material.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// The bill as a paper slip. New lines print themselves in.
class Receipt extends StatelessWidget {
  const Receipt({
    super.key,
    required this.dishes,
    required this.place,
    required this.scroll,
    required this.onAdd,
    required this.onSample,
    required this.onRemove,
  });
  final List<Dish> dishes;
  final TextEditingController place;
  final ScrollController scroll;
  final VoidCallback onAdd, onSample;
  final ValueChanged<Dish> onRemove;

  static const row = 50.0;

  @override
  Widget build(BuildContext context) => PhysicalShape(
    clipper: const SlipClipper(),
    clipBehavior: Clip.antiAlias,
    color: Colors.white,
    elevation: 7,
    shadowColor: const Color(0x55000000),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: TextField(
            key: const ValueKey('place'),
            controller: place,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.words,
            maxLength: 28,
            style: T.heading,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Where did you eat?',
              hintStyle: T.heading.copyWith(color: C.grey),
              border: InputBorder.none,
            ),
          ),
        ),
        const Dashes(),
        Flexible(
          child: SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Reflow(
              children: [
                for (final d in dishes)
                  _Line(d, key: ValueKey(d.id), onRemove: () => onRemove(d)),
                if (dishes.isEmpty)
                  Padding(
                    key: const ValueKey('none'),
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: TextButton(
                      key: const ValueKey('sample'),
                      onPressed: onSample,
                      style: TextButton.styleFrom(
                        foregroundColor: C.ink,
                        minimumSize: const Size(0, 48),
                        textStyle: const TextStyle(
                          fontFamily: 'Inter',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                      child: const Text('Try a sample bill'),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Dashes(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
          child: Row(
            children: [
              Press(
                key: const ValueKey('addDish'),
                label: 'Add a dish',
                onTap: onAdd,
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.only(left: 10, right: 16),
                  decoration: BoxDecoration(
                    color: C.coin,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 22, color: C.ink),
                      SizedBox(width: 4),
                      Text(
                        'Dish',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: C.ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Money(
                    dishes.fold(0, (a, d) => a + d.cents),
                    style: T.number,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line(this.dish, {super.key, required this.onRemove});
  final Dish dish;
  final VoidCallback onRemove;
  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: Receipt.row),
    child: Padding(
      padding: const EdgeInsets.only(left: 20, right: 8),
      child: Row(
        children: [
          SizedBox(width: 30, height: 30, child: Emoji(dish.emoji, 24)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              dish.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, color: C.ink),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            money(dish.cents),
            style: T.strong.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove ${dish.name}',
            icon: const Icon(Icons.close, size: 18, color: C.grey),
          ),
        ],
      ),
    ),
  );
}

/// Paper with a torn, zigzag bottom.
class SlipClipper extends CustomClipper<Path> {
  const SlipClipper();
  @override
  Path getClip(Size s) {
    const tooth = 8.0;
    final n = (s.width / 14).round(), w = s.width / n;
    final p = Path()
      ..moveTo(0, 20)
      ..arcToPoint(const Offset(20, 0), radius: const Radius.circular(20))
      ..lineTo(s.width - 20, 0)
      ..arcToPoint(Offset(s.width, 20), radius: const Radius.circular(20))
      ..lineTo(s.width, s.height - tooth);
    for (var i = n; i > 0; i--) {
      p
        ..lineTo((i - .5) * w, s.height)
        ..lineTo((i - 1) * w, s.height - tooth);
    }
    return p..close();
  }

  @override
  bool shouldReclip(SlipClipper o) => false;
}

/// A dashed line across the paper.
class Dashes extends StatelessWidget {
  const Dashes({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(double.infinity, 1),
    painter: _DashPainter(),
  );
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = const Color(0xFFCFCFD4)
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    for (var x = 20.0; x < size.width - 20; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4, 0), pen);
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => false;
}
