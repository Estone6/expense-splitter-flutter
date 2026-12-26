import 'package:evens/core/store.dart';
import 'package:evens/features/settle/settle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Finder key(String k) => find.byKey(ValueKey(k));
  Future<Store> open(WidgetTester t) async {
    t.view.physicalSize = const Size(393, 852);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    SharedPreferences.setMockInitialValues({});
    final s = await Store.load(clock: () => DateTime(2026, 3, 27));
    final b = Bill(
      id: 'b',
      date: s.clock(),
      place: 'Casa Luna',
      people: s.friends.take(3).toList(),
      dishes: sampleDishes().take(3).toList(),
      tip: 20,
    );
    for (final (i, d) in b.dishes.indexed) {
      d.eaters.add(b.people[i].id);
    }
    s.addBill(b);
    await t.pumpWidget(
      StoreScope(
        store: s,
        child: MaterialApp(home: Settle(bill: b)),
      ),
    );
    await t.pumpAndSettle();
    return s;
  }

  testWidgets('a slip swiped off is paid, and a tap brings it back', (t) async {
    final s = await open(t), b = s.bills.first;
    expect(b.owed, 2640 + 1380);
    await t.fling(find.text('Leo'), const Offset(200, 0), 900);
    await t.pumpAndSettle();
    expect(b.paid, {'leo'});
    await t.tap(find.text('Leo paid you back'));
    await t.pumpAndSettle();
    expect(b.paid, isEmpty);
  });

  testWidgets('a slip can be grabbed anywhere', (t) async {
    final s = await open(t);
    final blank = t.getCenter(key('paid-leo')) - const Offset(200, 0);
    await t.flingFrom(blank, const Offset(180, 0), 900);
    await t.pumpAndSettle();
    expect(s.bills.first.paid, {'leo'});
  });

  testWidgets('a small pull springs back', (t) async {
    final s = await open(t);
    await t.drag(find.text('Leo'), const Offset(60, 0));
    await t.pumpAndSettle();
    expect(s.bills.first.paid, isEmpty);
  });

  testWidgets('when the last one pays, everyone is even', (t) async {
    final s = await open(t);
    await t.tap(key('paid-leo'));
    await t.pumpAndSettle();
    await t.tap(key('paid-priya'));
    await t.pumpAndSettle();
    expect(find.text('You’re all even.'), findsOneWidget);
    expect(key('done'), findsOneWidget);
    expect(s.owed, 0);
  });

  testWidgets('messages never cover the main button', (t) async {
    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await open(t);
    await t.tap(key('copy'));
    await t.pumpAndSettle();
    expect(copied, contains(r'Leo: $26.40'));
    final message = t.getRect(find.byType(SnackBar));
    expect(message.bottom, lessThanOrEqualTo(t.getRect(key('copy')).top));
  });
}
