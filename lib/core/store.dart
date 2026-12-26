import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'money.dart';
import 'theme.dart';

class Friend {
  const Friend(this.id, this.name, this.look);
  final String id, name;

  /// Picks the colour and the hair.
  final int look;
  bool get isYou => id == 'you';
  Color get color => C.friends[look % C.friends.length];

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'look': look};
  factory Friend.fromJson(Map<String, dynamic> j) =>
      Friend(j['id'], j['name'], j['look']);
}

class Dish {
  Dish(this.id, this.name, this.emoji, this.cents, [Iterable<String>? eaters])
    : eaters = {...?eaters};
  final String id, name, emoji;
  final int cents;

  /// Everyone who had some. They split it equally.
  final Set<String> eaters;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'cents': cents,
    'eaters': [...eaters],
  };
  factory Dish.fromJson(Map<String, dynamic> j) => Dish(
    j['id'],
    j['name'],
    j['emoji'],
    j['cents'],
    List<String>.from(j['eaters']),
  );
}

class Bill {
  Bill({
    required this.id,
    required this.date,
    this.place = '',
    List<Friend>? people,
    List<Dish>? dishes,
    this.tip = 15,
    Set<String>? paid,
  }) : people = people ?? [],
       dishes = dishes ?? [],
       paid = paid ?? {};
  final String id;
  final DateTime date;
  String place;
  final List<Friend> people;
  final List<Dish> dishes;

  /// Percent.
  int tip;

  /// Friends who have paid you back.
  final Set<String> paid;

  int get food => dishes.fold(0, (a, d) => a + d.cents);
  int get tipCents => (food * tip / 100).round();
  int get total => food + tipCents;
  int get left =>
      dishes.where((d) => d.eaters.isEmpty).fold(0, (a, d) => a + d.cents);

  /// What each eater owes for one dish.
  Map<String, int> portions(Dish d) {
    final who = [
      for (final p in people)
        if (d.eaters.contains(p.id)) p.id,
    ];
    return Map.fromIterables(
      who,
      shareOut(d.cents, List.filled(who.length, 1)),
    );
  }

  /// What everyone's food came to, before the tip.
  Map<String, int> get plates {
    final sum = {for (final p in people) p.id: 0};
    for (final d in dishes) {
      portions(d).forEach((id, c) => sum[id] = sum[id]! + c);
    }
    return sum;
  }

  /// What everyone owes, with the tip shared by how much they had.
  Map<String, int> get shares {
    final p = plates, tips = shareOut(tipCents, [...p.values]);
    return {for (final (i, e) in p.entries.indexed) e.key: e.value + tips[i]};
  }

  List<Friend> get waiting {
    final s = shares;
    return [
      for (final p in people)
        if (!p.isYou && !paid.contains(p.id) && s[p.id]! > 0) p,
    ];
  }

  int get owed {
    final s = shares;
    return waiting.fold(0, (a, p) => a + s[p.id]!);
  }

  /// A message to paste into the group chat.
  String get message {
    final s = shares;
    return [
      '${place.isEmpty ? 'Our bill' : place}: ${money(total)} with tip',
      for (final p in waiting) '${p.name}: ${money(s[p.id]!)}',
    ].join('\n');
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'place': place,
    'people': [for (final p in people) p.toJson()],
    'dishes': [for (final d in dishes) d.toJson()],
    'tip': tip,
    'paid': [...paid],
  };
  factory Bill.fromJson(Map<String, dynamic> j) => Bill(
    id: j['id'],
    date: DateTime.parse(j['date']),
    place: j['place'],
    people: [for (final p in j['people']) Friend.fromJson(p)],
    dishes: [for (final d in j['dishes']) Dish.fromJson(d)],
    tip: j['tip'],
    paid: Set<String>.from(j['paid']),
  );
}

/// For trying the app without a real bill at hand.
List<Dish> sampleDishes() => [
  Dish('pizza', 'Margherita', '🍕', 1600),
  Dish('pasta', 'Truffle pasta', '🍝', 2200),
  Dish('salad', 'Garden salad', '🥗', 1150),
  Dish('wine', 'House red', '🍷', 900),
  Dish('cake', 'Tiramisu', '🍰', 850),
  Dish('bread', 'Garlic bread', '🥖', 700),
];

const _sampleFriends = [
  Friend('you', 'You', 0),
  Friend('leo', 'Leo', 1),
  Friend('priya', 'Priya', 2),
  Friend('sam', 'Sam', 3),
  Friend('noor', 'Noor', 4),
];

/// All app state, saved on the device as one JSON document.
/// To add a backend, replace [_save] and [load].
class Store extends ChangeNotifier {
  Store._(this._prefs, this.clock);
  static const _key = 'evens';
  static const maxFriends = 11;
  final SharedPreferences _prefs;
  final DateTime Function() clock;

  bool welcomed = false;
  List<Friend> friends = [..._sampleFriends];
  List<Bill> bills = [];

  static Future<Store> load({DateTime Function() clock = DateTime.now}) async {
    final s = Store._(await SharedPreferences.getInstance(), clock);
    final saved = s._prefs.getString(_key);
    if (saved == null) return s;
    try {
      final j = jsonDecode(saved) as Map<String, dynamic>;
      final friends = [for (final f in j['friends']) Friend.fromJson(f)];
      final bills = [for (final b in j['bills']) Bill.fromJson(b)];
      s
        ..welcomed = j['welcomed']
        ..friends = friends
        ..bills = bills;
    } catch (e) {
      // Damaged data must not lock anyone out. Keep a copy, start fresh.
      await s._prefs.setString('$_key-damaged', saved);
    }
    return s;
  }

  void _save() {
    _prefs.setString(
      _key,
      jsonEncode({
        'welcomed': welcomed,
        'friends': [for (final f in friends) f.toJson()],
        'bills': [for (final b in bills) b.toJson()],
      }),
    );
    notifyListeners();
  }

  String newId() => clock().microsecondsSinceEpoch.toRadixString(36);

  void welcome() {
    welcomed = true;
    _save();
  }

  /// Adds a friend, or replaces the one with the same id.
  void putFriend(Friend f) {
    final i = friends.indexWhere((x) => x.id == f.id);
    i < 0 ? friends.add(f) : friends[i] = f;
    _save();
  }

  /// Old bills keep their own copy, so nothing is lost there.
  void removeFriend(String id) {
    friends.removeWhere((f) => f.id == id && !f.isYou);
    _save();
  }

  void addBill(Bill b, [int at = 0]) {
    bills.insert(at.clamp(0, bills.length), b);
    _save();
  }

  int removeBill(Bill b) {
    final i = bills.indexOf(b);
    bills.remove(b);
    _save();
    return i;
  }

  void setPaid(Bill b, String id, bool paid) {
    paid ? b.paid.add(id) : b.paid.remove(id);
    _save();
  }

  int get owed => bills.fold(0, (a, b) => a + b.owed);

  /// Who owes you, across every bill, largest first.
  List<(Friend, int)> get debts {
    final sum = <String, int>{}, who = <String, Friend>{};
    for (final b in bills) {
      final s = b.shares;
      for (final p in b.waiting) {
        who[p.id] = p;
        sum[p.id] = (sum[p.id] ?? 0) + s[p.id]!;
      }
    }
    return [for (final e in sum.entries) (who[e.key]!, e.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));
  }
}

class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child})
    : super(notifier: store);
  static Store of(BuildContext c) =>
      c.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
