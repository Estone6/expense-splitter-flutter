import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/coin.dart';
import '../core/face.dart';
import '../core/money.dart';
import '../core/motion.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'bill/flow.dart';
import 'settle/settle.dart';

/// What you are owed, who by, and every bill so far.
class Home extends StatelessWidget {
  const Home({super.key});

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context), pad = MediaQuery.paddingOf(context);
    final w = MediaQuery.sizeOf(context).width;
    final side = ((w - 520) / 2).clamp(20.0, 999.0);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.4,
      child: Scaffold(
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
                pad.bottom > 16 ? pad.bottom : 16,
              ),
              child: Builder(
                builder: (context) => PillButton(
                  'Split a bill',
                  key: const ValueKey('new'),
                  dark: true,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    openCircle<void>(context, const BillFlow());
                  },
                ),
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(side, pad.top + 12, side, 10),
              child: const Row(
                children: [
                  Logo(size: 34),
                  SizedBox(width: 10),
                  Flexible(
                    child: FittedBox(child: Text('Evens', style: T.title)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: store.bills.isEmpty
                  ? const _Empty()
                  : SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(side, 8, side, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Enter(child: _Owed(store)),
                          const SizedBox(height: 26),
                          const Text('Bills', style: T.heading),
                          const SizedBox(height: 12),
                          Reflow(
                            children: [
                              for (final (i, b) in store.bills.indexed)
                                Padding(
                                  key: ValueKey(b.id),
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: Enter(
                                    delay: 60 + wave(i),
                                    child: _BillTile(b),
                                  ),
                                ),
                            ],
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
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Enter(
            child: SizedBox(
              height: 130,
              width: 200,
              child: Stack(
                children: [
                  for (final (i, f) in StoreScope.of(
                    context,
                  ).friends.take(3).indexed)
                    Positioned(
                      left: i * 58,
                      top: i == 1 ? 0 : 34,
                      child: FaceBadge(f, size: 84, joy: i == 1 ? 1 : .3),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Enter(
            delay: 60,
            child: Text(
              'Nobody owes you.',
              textAlign: TextAlign.center,
              style: T.title,
            ),
          ),
          const SizedBox(height: 8),
          const Enter(
            delay: 100,
            child: Text(
              'Go and eat something together.',
              textAlign: TextAlign.center,
              style: T.small,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Owed extends StatelessWidget {
  const _Owed(this.store);
  final Store store;
  @override
  Widget build(BuildContext context) {
    final debts = store.debts;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            debts.isEmpty ? 'Everyone has paid you back' : 'You’re owed',
            style: T.small.copyWith(fontSize: 15),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Money(
              store.owed,
              style: T.number.copyWith(fontSize: 48, letterSpacing: -1.6),
            ),
          ),
          if (debts.isNotEmpty) const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (f, cents) in debts)
                Container(
                  key: ValueKey(f.id),
                  padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                  decoration: BoxDecoration(
                    color: C.fill,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FaceBadge(f, size: 36),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 14, color: C.ink),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        money(cents),
                        style: T.strong.copyWith(fontSize: 14),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile(this.bill);
  final Bill bill;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final owed = bill.owed, d = bill.date;
    return Builder(
      builder: (context) => Press(
        key: ValueKey('bill-${bill.id}'),
        onTap: () {
          HapticFeedback.lightImpact();
          openMorph<bool>(context, Settle(bill: bill));
        },
        child: Panel(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              EmojiDisc(
                bill.dishes.firstOrNull?.emoji ?? '🍽️',
                C.coin,
                size: 50,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bill.place.isEmpty ? 'Dinner' : bill.place,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.strong,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${_months[d.month - 1]} ${d.day}, ${money(bill.total)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.small,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  FaceRow(bill.people, max: 4, joy: owed == 0 ? 1 : .3),
                  const SizedBox(height: 5),
                  Text(
                    owed == 0 ? 'All even' : '${money(owed)} due',
                    style: T.small.copyWith(
                      fontWeight: FontWeight.w600,
                      color: owed == 0 ? C.green : C.ink,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
