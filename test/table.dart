// Shared by the tests: opens the app and walks to the pile of dishes.
import 'package:evens/core/store.dart';
import 'package:evens/features/bill/flow.dart';
import 'package:evens/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder key(String k) => find.byKey(ValueKey(k));
BillFlowState flow(WidgetTester t) => t.state(find.byType(BillFlow));

Future<void> wait(WidgetTester t, [int frames = 50]) async {
  for (var i = 0; i < frames; i++) {
    await t.pump(const Duration(milliseconds: 30));
  }
}

Future<Store> open(
  WidgetTester t, {
  Size size = const Size(393, 852),
  double text = 1,
  void Function(Store)? prepare,
}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  t.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(t.view.reset);
  addTearDown(t.platformDispatcher.clearAllTestValues);
  SharedPreferences.setMockInitialValues({});
  final s = await Store.load(clock: () => DateTime(2026, 3, 27));
  prepare?.call(s);
  await t.pumpWidget(EvensApp(store: s));
  await wait(t);
  return s;
}

Future<void> toSplit(WidgetTester t, {int friends = 2}) async {
  await t.tap(key('new'));
  await wait(t);
  final f = flow(t);
  for (final id in [...f.faces.keys].skip(1).take(friends)) {
    await t.tapAt(f.faces[id]!.at);
    await wait(t, 14);
  }
  await t.tap(key('next'));
  await wait(t);
  await t.tap(key('sample'));
  await wait(t);
  await t.tap(key('next'));
  await wait(t, 80);
}

/// Unkind names on a whole bill, from first tap to reopening it from home.
void crowdTests(Size size, double text) {
  const names = [
    'Aleksandra Wiśniewska-Kowalczyk', 'J', 'Đặng Thị Ngọc Hân', 'محمد', //
    'Bartholomew', '小林', 'Zoë 🌙',
  ];
  for (final n in [1, 3, 9]) {
    testWidgets('${n + 1} people at ${size.width} x$text', (t) async {
      final s = await open(
        t,
        size: size,
        text: text,
        prepare: (s) {
          s
            ..welcome()
            ..friends = [s.friends.first]
            ..putFriend(const Friend('z', 'Z', 1));
          for (var i = 1; i < n; i++) {
            s.putFriend(Friend('f$i', names[i % names.length], i));
          }
        },
      );
      await toSplit(t, friends: n);
      final f = flow(t), b = f.bill;
      expect(b.people.length, n + 1);
      for (final (i, d) in b.dishes.indexed) {
        final who = b.people[i % b.people.length].id, at = f.pile[d.id]!.at;
        await t.timedDragFrom(
          at,
          f.faces[who]!.at - at,
          const Duration(milliseconds: 300),
        );
        await wait(t, 36);
        expect(d.eaters, {who});
      }
      await wait(t);
      await t.tap(key('next'));
      await wait(t);
      await t.tap(key('next'));
      await wait(t);
      expect(s.owed, greaterThan(0));
      await t.tap(key('close'));
      await wait(t);
      await t.ensureVisible(key('bill-${b.id}'));
      await t.tap(key('bill-${b.id}'));
      await wait(t);
      await t.pumpWidget(const SizedBox());
    });
  }
}
