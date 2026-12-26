import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'table.dart';

void main() {
  testWidgets('slicing the coin leads home', (t) async {
    final s = await open(t);
    final g = await t.startGesture(const Offset(50, 420));
    for (var i = 0; i < 10; i++) {
      await g.moveBy(const Offset(30, -10));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await wait(t);
    expect(find.text('Fair and square.'), findsOneWidget);
    await t.tap(key('next'));
    await wait(t);
    expect(s.welcomed, isTrue);
    expect(find.text('Nobody owes you.'), findsOneWidget);
  });

  testWidgets('a whole bill, thrown, shared, undone and settled', (t) async {
    final s = await open(t, prepare: (s) => s.welcome());
    await toSplit(t);
    final f = flow(t), b = f.bill;
    expect(b.people.map((p) => p.id), ['you', 'leo', 'priya']);

    // A fling that ends well short of the face still gets there.
    var from = f.pile['pizza']!.at;
    await t.flingFrom(from, (f.faces['leo']!.at - from) * .4, 1500);
    await wait(t);
    expect(b.dishes.first.eaters, {'leo'});

    // The board feeds everyone.
    from = f.pile['bread']!.at;
    await t.timedDragFrom(
      from,
      f.boardAt - from,
      const Duration(milliseconds: 500),
    );
    await wait(t);
    expect(b.dishes.last.eaters, {'you', 'leo', 'priya'});

    // A drop in the pile goes nowhere.
    await t.timedDragFrom(
      f.pile['wine']!.at,
      const Offset(20, 10),
      const Duration(milliseconds: 400),
    );
    await wait(t);
    expect(b.left, 7400 - 1600 - 700);

    await t.tap(key('undo'));
    await wait(t);
    expect(b.dishes.last.eaters, isEmpty);

    // Without throwing anything: tap a dish, choose who.
    for (final d in b.dishes.where((d) => d.eaters.isEmpty).toList()) {
      await t.tapAt(f.pile[d.id]!.at);
      await wait(t, 30);
      await t.tap(key('eater-priya'));
      await t.pump();
      await t.tap(key('serve'));
      await wait(t);
    }
    expect(f.done, isTrue);
    await t.tap(key('next'));
    await wait(t);
    await t.tap(key('next'));
    await wait(t);
    expect(s.bills.single, b);
    expect(b.shares.values.reduce((x, y) => x + y), b.total);
    expect(find.text('Tear off who’s paid.'), findsOneWidget);
    await t.tap(key('close'));
    await wait(t);
    expect(find.text('Casa Luna'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('leaving someone out gives their dishes back', (t) async {
    await open(t, prepare: (s) => s.welcome());
    await toSplit(t);
    final f = flow(t), from = f.pile['pizza']!.at;
    await t.flingFrom(from, (f.faces['leo']!.at - from) * .5, 1500);
    await wait(t);
    await t.tap(key('back'));
    await wait(t);
    await t.tap(key('back'));
    await wait(t);
    await t.tapAt(f.faces['leo']!.at);
    await wait(t);
    expect(f.bill.left, 7400);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('works with reduced motion', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    await open(t, prepare: (s) => s.welcome());
    await toSplit(t);
    expect(flow(t).pile.plates.length, 6);
    await t.pumpWidget(const SizedBox());
  });
}
