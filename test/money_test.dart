import 'dart:math';
import 'package:evens/core/money.dart';
import 'package:evens/core/store.dart';
import 'package:evens/features/bill/sheets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('money is written and read back', () {
    expect(money(128450), r'$1,284.50');
    expect(money(5), r'$0.05');
    expect(money(-250), r'-$2.50');
    expect(parseMoney('12.5'), 1250);
    expect(parseMoney('12,50'), 1250);
    expect(parseMoney(r'$7'), 700);
    for (final bad in ['', '0', 'abc', '1.234', '-3', '.', '1.2.3']) {
      expect(parseMoney(bad), isNull, reason: bad);
    }
  });

  test('shares always add up to the last cent', () {
    expect(shareOut(1000, [1, 1, 1]), [334, 333, 333]);
    expect(shareOut(100, [0, 0]), [0, 0]);
    final rnd = Random(1);
    for (var i = 0; i < 3000; i++) {
      final w = List.generate(1 + rnd.nextInt(11), (_) => rnd.nextInt(5000));
      w[0]++;
      final c = rnd.nextInt(100000), s = shareOut(c, w);
      expect(s.reduce((a, b) => a + b), c);
    }
  });

  test('a whole bill splits to exactly its total', () {
    final rnd = Random(2);
    for (var i = 0; i < 500; i++) {
      final n = 2 + rnd.nextInt(9);
      final people = [for (var p = 0; p < n; p++) Friend('$p', '$p', p)];
      final b = Bill(
        id: '',
        date: DateTime(2026),
        tip: rnd.nextInt(31),
        people: people,
        dishes: [
          for (var d = 0; d <= i % 12; d++)
            Dish('$d', '', '', 1 + rnd.nextInt(9999), {
              people[rnd.nextInt(n)].id,
              people[rnd.nextInt(n)].id,
            }),
        ],
      );
      expect(b.shares.values.reduce((a, c) => a + c), b.total);
    }
  });

  test('everything is still there after a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final a = await Store.load();
    a
      ..welcome()
      ..putFriend(const Friend('m', 'Maya', 5))
      ..addBill(
        Bill(
          id: 'x',
          date: DateTime(2026, 3),
          place: 'Casa',
          people: a.friends.take(2).toList(),
          dishes: [
            Dish('d', 'Pizza', '🍕', 1600, ['leo']),
          ],
        ),
      );
    final c = await Store.load();
    expect(c.welcomed, isTrue);
    expect(c.friends.last.name, 'Maya');
    expect(c.owed, 1840);
    c.setPaid(c.bills.first, 'leo', true);
    expect((await Store.load()).owed, 0);
  });

  test('damaged data does not lock you out', () async {
    SharedPreferences.setMockInitialValues({'evens': '{oops'});
    expect((await Store.load()).friends, isNotEmpty);
  });

  test('dishes find their picture', () {
    expect(emojiFor('Garlic Bread'), '🥖');
    expect(emojiFor('Mango lassi'), '🍋');
    expect(emojiFor('Price of entry'), '🍽️');
  });
}
