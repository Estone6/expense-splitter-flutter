import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/coin.dart';
import '../../core/face.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'strip.dart';

/// One slip each. Tear a slip off when that friend has paid you back.
class Settle extends StatefulWidget {
  const Settle({super.key, required this.bill});
  final Bill bill;
  @override
  State<Settle> createState() => _SettleState();
}

class _SettleState extends State<Settle> with SingleTickerProviderStateMixin {
  late final _even = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
    value: widget.bill.waiting.isEmpty ? 1 : 0,
  );
  Bill get _bill => widget.bill;

  @override
  void dispose() {
    _even.dispose();
    super.dispose();
  }

  void _pay(Friend f, bool paid) {
    final store = StoreScope.of(context);
    paid ? HapticFeedback.mediumImpact() : HapticFeedback.lightImpact();
    store.setPaid(_bill, f.id, paid);
    if (_bill.waiting.isEmpty) {
      HapticFeedback.heavyImpact();
      calm(context) ? _even.value = 1 : _even.forward(from: 0);
    } else {
      _even.animateBack(0, duration: M.quick);
    }
  }

  Future<void> _copy() async {
    final bar = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _bill.message));
    HapticFeedback.lightImpact();
    bar
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(content: Text('Copied. Paste it in the group chat.')),
      );
  }

  void _delete() {
    final store = StoreScope.of(context), bar = ScaffoldMessenger.of(context);
    HapticFeedback.lightImpact();
    final at = store.removeBill(_bill);
    Navigator.pop(context, true);
    bar
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: const Text('Bill deleted'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => store.addBill(_bill, at),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    StoreScope.of(context);
    final pad = MediaQuery.paddingOf(context),
        w = MediaQuery.sizeOf(context).width;
    final side = ((w - 480) / 2).clamp(20.0, 999.0);
    final shares = _bill.shares, even = _bill.waiting.isEmpty;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Scaffold(
        backgroundColor: C.page,
        // Docked, so messages float above it instead of over it.
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                side + 4,
                8,
                side + 4,
                math.max(pad.bottom, 16),
              ),
              child: AnimatedSwitcher(
                duration: M.quick,
                child: even
                    ? PillButton(
                        'Done',
                        key: const ValueKey('done'),
                        dark: true,
                        onTap: () => Navigator.pop(context),
                      )
                    : PillButton(
                        'Copy a message for the group',
                        key: const ValueKey('copy'),
                        dark: true,
                        onTap: _copy,
                      ),
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(8, pad.top, 8, 0),
              child: SizedBox(
                height: 56,
                child: Row(
                  children: [
                    IconButton(
                      key: const ValueKey('close'),
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, color: C.ink),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: _delete,
                      tooltip: 'Delete this bill',
                      icon: const Icon(Icons.delete_outline, color: C.ink),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 150,
              child: AnimatedBuilder(
                animation: _even,
                builder: (_, __) => Stack(
                  clipBehavior: Clip.none,
                  fit: StackFit.expand,
                  children: [
                    Opacity(
                      opacity: 1 - ramp(_even.value, 0, .06),
                      child: _amount(),
                    ),
                    if (_even.value > 0)
                      CustomPaint(painter: _EvenPainter(_even.value)),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 78,
              child: AnimatedSwitcher(
                duration: M.of(context, M.slow),
                reverseDuration: M.quick,
                switchInCurve: const Interval(.35, 1, curve: M.out),
                transitionBuilder: swap,
                child: Column(
                  key: ValueKey(even),
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        even ? 'You’re all even.' : 'Tear off who’s paid.',
                        style: T.title.copyWith(fontSize: 25),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Text(
                        '${_bill.place.isEmpty ? 'Your bill' : _bill.place}, ${money(_bill.total)} with ${_bill.tip}% tip',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.small.copyWith(fontSize: 15),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                clipBehavior: Clip.hardEdge,
                padding: EdgeInsets.fromLTRB(0, 6, 0, pad.bottom + 20),
                child: Column(
                  children: [
                    for (final (i, f) in _bill.people.indexed)
                      Enter(
                        key: ValueKey(f.id),
                        delay: 200 + wave(i),
                        from: const Offset(0, 40),
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: side),
                          child: Strip(
                            friend: f,
                            cents: shares[f.id]!,
                            dishes: [
                              for (final d in _bill.dishes)
                                if (d.eaters.contains(f.id)) d,
                            ],
                            paid:
                                f.isYou ||
                                shares[f.id] == 0 ||
                                _bill.paid.contains(f.id),
                            onPaid: f.isYou || shares[f.id] == 0
                                ? null
                                : (v) => _pay(f, v),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _amount() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Text('Still to come back', style: T.small),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Money(
            _bill.owed,
            style: T.number.copyWith(fontSize: 58, letterSpacing: -2),
          ),
        ),
      ),
    ],
  );
}

/// The two halves of the coin find each other again.
class _EvenPainter extends CustomPainter {
  _EvenPainter(this.t);
  final double t;
  @override
  void paint(Canvas canvas, Size size) {
    final s = t * 3; // seconds
    final close = Curves.easeInCubic.transform(ramp(s, .05, .42));
    final hit = s - .42, r = 50.0;
    final coin = Face(at: size.center(const Offset(0, 4)), r: r)
      ..joy = 1
      ..squash = hit > 0 ? .24 * math.exp(-6 * hit) * math.cos(20 * hit) : 0;
    canvas.saveLayer(
      null,
      Paint()..color = Colors.white.withValues(alpha: ramp(s, 0, .12)),
    );
    paintCoin(
      canvas,
      coin,
      gap: 1.7 * (1 - close),
      slide: Logo.slide * (1 - close),
      spin: .5 * (1 - close),
    );
    canvas.restore();
    if (t < 1) paintParty(canvas, size, coin.at, hit);
  }

  @override
  bool shouldRepaint(_EvenPainter o) => o.t != t;
}
