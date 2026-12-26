import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import '../../core/coin.dart';
import '../../core/face.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../settle/settle.dart';
import 'pile.dart';
import 'receipt.dart';
import 'sheets.dart';
import 'tip.dart';

enum Step { who, receipt, split, tip }

/// Something on its way through the air into a mouth.
class _Flight {
  _Flight(this.dish, this.to, this.from, this.speed, this.r, this.time);
  final Dish dish;
  final String to;
  final Offset from, speed;
  final double r, time;
  double t = 0;
  late Offset at = from;

  /// Leaves the hand at the speed of the throw and ends exactly in [mouth].
  void tick(double dt, Offset mouth) {
    t += dt;
    final u = ramp(t, 0, time), e = u * u * (3 - 2 * u);
    final free = from + speed * (t * (1 - u) * (1 - u));
    at = Offset.lerp(free, mouth, e)!;
  }

  bool get landed => t >= time;
}

/// A price and a few crumbs that pop out when something is eaten.
class _Pop {
  _Pop(this.text, this.at, this.color);
  final String text;
  final Offset at;
  final Color color;
  double t = 0;
}

/// Who, what, who had what, and the tip. The friends stay on stage throughout.
class BillFlow extends StatefulWidget {
  const BillFlow({super.key});
  @override
  State<BillFlow> createState() => BillFlowState();
}

class BillFlowState extends State<BillFlow>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _frame = ValueNotifier(0);
  Duration _last = Duration.zero;
  double _time = 0;

  late final Store _store;
  late final Bill bill;
  bool _ready = false;
  Step step = Step.who;
  bool _forward = true;

  final faces = <String, Face>{};
  final pile = Pile();
  final _flights = <_Flight>[];
  final _pops = <_Pop>[];
  final _served = <Dish>[]; // for undo, latest last
  final _place = TextEditingController(), _scroll = ScrollController();
  final _coin = Face();
  double _pileShown = 0, _board = 1, _boardSpeed = 0;
  Plate? _held;
  Offset _grab = Offset.zero;
  bool _printing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _store = StoreScope.of(context);
    bill = Bill(id: _store.newId(), date: _store.clock());
    bill.people.add(_store.friends.first);
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _place.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // ---- Where everything goes ----

  Size get _size => MediaQuery.sizeOf(context);
  EdgeInsets get _pad => MediaQuery.paddingOf(context);
  double get _top => _pad.top + 56 + 86;
  double get _bar => math.max(_pad.bottom, 16) + 56 + 14;
  bool get done => bill.left == 0 && _flights.isEmpty && bill.dishes.isNotEmpty;
  bool _in(Friend f) => bill.people.any((p) => p.id == f.id);

  /// The centre and size of seat [i] of [n], and how wide its label may be.
  ({Offset at, double r, double wide}) _seat(int i, int n, Step step) {
    final w = _size.width, h = _size.height;
    if (step == Step.who) {
      final cols = n > 9 ? 4 : 3, rows = (n / cols).ceil();
      final cw = math.min((w - 32) / cols, 150.0);
      final free = h - _top - _bar - 30;
      final ch = math.min(free / rows, 178.0);
      final r = math.min(math.min(ch * .3, cw * .34), 42.0);
      final row = i ~/ cols;
      return (
        at: Offset(
          w / 2 + (i % cols - (cols - 1) / 2) * cw,
          // A little above the middle of the space there is.
          _top + 14 + r + (free - ch * rows) * .4 + row * ch,
        ),
        r: r,
        wide: cw - 6,
      );
    }
    if (step == Step.receipt) {
      final gap = math.min(42.0, (w - 48) / n);
      return (
        at: Offset(w / 2 + (i - (n - 1) / 2) * gap, _top + 16),
        r: math.min(17, gap * .42),
        wide: gap,
      );
    }
    // When the last dish is gone, the pile's space is theirs.
    final big = step == Step.split && done;
    final rows = n > (big ? 2 : 4) ? 2 : 1, per = (n / rows).ceil();
    final row = i ~/ per, inRow = row == rows - 1 ? n - per * row : per;
    final cw = math.min((w - 24) / per, big ? 170.0 : 130.0);
    final free = h - _top - _bar;
    final r = step == Step.tip
        ? 22.0
        : big
        ? math.min(math.min(cw * .3, 48.0), free / rows * .2)
        : math.min(cw * .36, rows > 1 ? 25.0 : 34.0);
    final line = big ? 3 * r + 66 : 2 * r + 58;
    final y = big
        ? _top + free / 2 - (rows - 1) * line / 2 - 26
        : _top + (step == Step.split ? 32 : 14) + r;
    return (
      at: Offset(w / 2 + (i % per - (inRow - 1) / 2) * cw, y + row * line),
      r: r,
      wide: cw - 4,
    );
  }

  double get _seatsEnd {
    final n = bill.people.length, s = _seat(n - 1, n, step);
    return s.at.dy + s.r + 54;
  }

  /// The board in the middle: what lands here is for everyone.
  double get _boardR => _size.height < 700 ? 34 : 46;
  Offset get boardAt => Offset(_size.width / 2, _seatsEnd + _boardR + 8);

  // ---- Every frame ----

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, .05);
    _last = now;
    if (!mounted) return;
    _time += dt;
    final still = calm(context), all = _store.friends;
    final n = step == Step.who ? all.length + 1 : bill.people.length;
    final food = _held?.at ?? _flights.firstOrNull?.at;
    final open = _held == null ? null : _nearest(_held!.at);
    final amounts = bill.plates, most = math.max(1, bill.food);

    var seat = 0;
    for (final (i, f) in all.indexed) {
      final sits = _in(f), shown = step == Step.who || sits;
      final face = faces[f.id] ??= Face(
        at: _seat(i, n, step).at + const Offset(0, 40),
      );
      if (_time < .25 + i * .05 && step == Step.who && !still) continue;
      final s = _seat(shown ? seat++ : 0, n, step);
      final bob = still ? 0.0 : math.sin(_time * 2 + i * 1.7) * s.r * .05;
      // The more they had, the rounder they get.
      final full = step == Step.split ? .3 * amounts[f.id].or0 / most : 0;
      final flying = _flights.where((x) => x.to == f.id).firstOrNull;
      final overBoard =
          _held != null && (_held!.at - boardAt).distance < _boardR + 24;
      face.tick(
        dt,
        home: shown ? s.at + Offset(0, bob) : face.at,
        size: shown ? s.r * (1 + full) : 0,
        gaze: food != null && step == Step.split
            ? _towards(face.at, food)
            : step == Step.tip
            ? _towards(face.at, _coin.at)
            : Offset(math.sin(_time * .7 + i * 2) * .5, 0),
        open: flying != null
            ? ramp(flying.t / flying.time, .1, .6)
            : overBoard
            ? .7
            : open == f.id
            ? 1 - ramp((_held!.at - face.at).distance, face.r + 20, 210)
            : 0,
        mood: step == Step.split && done ? .9 : .3,
        asleep: step == Step.who && !sits,
      );
    }

    _pileShown +=
        ((step == Step.split ? 1 : 0) - _pileShown) * (1 - math.exp(-dt * 12));
    if (step == Step.split) {
      final top = boardAt.dy + _boardR + 10;
      pile.box = Rect.fromLTRB(
        12,
        top,
        _size.width - 12,
        _size.height - math.max(_pad.bottom, 14),
      );
      pile.tick(dt);
    }
    final over = _held != null && (_held!.at - boardAt).distance < _boardR + 20;
    _boardSpeed += (((over ? 1.16 : 1) - _board) * 300 - _boardSpeed * 15) * dt;
    _board += _boardSpeed * dt;

    var fed = false;
    for (final x in [..._flights]) {
      final face = faces[x.to]!;
      x.tick(dt, face.at + Offset(0, face.r * .32));
      if (!x.landed) continue;
      _flights.remove(x);
      face.eat();
      HapticFeedback.mediumImpact();
      final p = bill.people.firstWhere((p) => p.id == x.to);
      _pops.add(
        _Pop(
          '+${money(bill.portions(x.dish)[x.to]!)}',
          face.at - Offset(0, face.r + 15),
          p.color,
        ),
      );
      fed = true;
    }
    for (final p in _pops) {
      p.t += dt;
    }
    _pops.removeWhere((p) => p.t > 1);

    final tipTop = _seatsEnd, tipEnd = _size.height - _bar - 186;
    final room = tipEnd - tipTop;
    _coin.tick(
      dt,
      home:
          Offset(_size.width / 2, (tipTop + tipEnd) / 2) +
          Offset(0, still ? 0 : math.sin(_time * 2.2) * 3),
      size: step == Step.tip
          ? math.min(room * .36, 74.0) * (.84 + bill.tip / 100)
          : 0,
      gaze: Offset((bill.tip - 15) / 18, .5),
      mood: ((bill.tip - 9) / 12).clamp(-1.0, 1.0),
    );
    if (fed) {
      if (done) _finishMeal();
      setState(() {});
    }
    _frame.value++;
  }

  Offset _towards(Offset from, Offset to) {
    final d = to - from;
    return d / math.max(d.distance, 80);
  }

  void _finishMeal() {
    HapticFeedback.heavyImpact();
    for (final (i, p) in bill.people.indexed) {
      faces[p.id]!
        ..hop(300.0 + i % 2 * 90)
        ..cheer(2);
    }
  }

  // ---- Who ----

  void toggle(Friend f) {
    final face = faces[f.id]!..poke(.8);
    if (f.isYou) {
      face.cheer(.7);
      return;
    }
    HapticFeedback.lightImpact();
    setState(() {
      if (_in(f)) {
        bill.people.removeWhere((p) => p.id == f.id);
        for (final d in bill.dishes) {
          d.eaters.remove(f.id);
        }
      } else {
        bill.people
          ..add(f)
          ..sort((a, b) => _order(a).compareTo(_order(b)));
        face
          ..hop(240)
          ..cheer(.8);
      }
    });
  }

  int _order(Friend f) => _store.friends.indexWhere((x) => x.id == f.id);

  Future<void> _editFriend([Friend? f]) async {
    HapticFeedback.lightImpact();
    final used = {for (final x in _store.friends) x.look};
    final free = [
      for (var i = 0; i < C.friends.length; i++)
        if (!used.contains(i)) i,
    ];
    final got = await showSheet<Object>(
      context,
      FriendSheet(
        friend: f ?? Friend(_store.newId(), '', free.firstOrNull ?? 0),
        isNew: f == null,
      ),
    );
    if (!mounted || got == null) return;
    if (got == false) {
      if (_in(f!)) toggle(f);
      _store.removeFriend(f.id);
      faces.remove(f.id);
    } else if (got is Friend) {
      _store.putFriend(got);
      final i = bill.people.indexWhere((p) => p.id == got.id);
      if (i >= 0) bill.people[i] = got;
      if (f == null) {
        // Pops up where the plus was, wide awake.
        final n = _store.friends.length;
        faces[got.id] = Face(at: _seat(n - 1, n + 1, Step.who).at);
        toggle(got);
      }
    }
    setState(() {});
  }

  // ---- The receipt ----

  Future<void> _addDish() async {
    HapticFeedback.lightImpact();
    final d = await showSheet<Dish>(context, DishSheet(id: _store.newId()));
    if (d == null || !mounted) return;
    setState(() => bill.dishes.add(d));
    _scrollDown();
  }

  void _scrollDown() => WidgetsBinding.instance.addPostFrameCallback((_) {
    Future.delayed(M.base, () {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: M.base,
        curve: M.out,
      );
    });
  });

  /// Prints the sample one line at a time.
  Future<void> _sample() async {
    if (_printing) return;
    _printing = true;
    if (_place.text.isEmpty) _place.text = 'Casa Luna';
    for (final d in sampleDishes()) {
      if (!mounted || step != Step.receipt) break;
      HapticFeedback.selectionClick();
      setState(() => bill.dishes.add(d));
      await Future<void>.delayed(const Duration(milliseconds: 110));
    }
    if (!mounted) return;
    setState(() => _printing = false);
  }

  void _removeDish(Dish d) {
    HapticFeedback.lightImpact();
    setState(() {
      bill.dishes.remove(d);
      _served.remove(d);
    });
  }

  /// The dishes jump off the receipt and fall into a pile.
  void _setTable() {
    final top = _top + 44 + 70, off = _scroll.hasClients ? _scroll.offset : 0;
    pile.plates.clear();
    for (final (i, d) in bill.dishes.indexed) {
      final y = (top + (i + .5) * Receipt.row - off).clamp(
        top,
        _size.height - _bar - 40,
      );
      pile.plates.add(
        Plate(d.id)
          ..gone = d.eaters.isNotEmpty
          ..place(Offset(55, y), Offset(260 + i % 3 * 190, -380 - i * 40)),
      );
    }
  }

  // ---- Who had what ----

  Dish _dish(String id) => bill.dishes.firstWhere((d) => d.id == id);

  String? _nearest(Offset p) {
    String? best;
    var far = double.infinity;
    for (final f in bill.people) {
      final d = (faces[f.id]!.at - p).distance;
      if (d < far) {
        far = d;
        best = f.id;
      }
    }
    return best;
  }

  void _dragStart(DragStartDetails d) {
    if (step != Step.split) return;
    Plate? hit;
    for (final p in pile.plates) {
      if (p.gone || (p.at - d.localPosition).distance > p.r + 8) continue;
      if (hit == null ||
          (p.at - d.localPosition).distance <
              (hit.at - d.localPosition).distance) {
        hit = p;
      }
    }
    if (hit == null) return;
    HapticFeedback.selectionClick();
    hit.held = true;
    _grab = hit.at - d.localPosition;
    _held = hit;
  }

  void _dragMove(DragUpdateDetails d) => _held?.at = d.localPosition + _grab;

  void _dragEnd(DragEndDetails d) {
    final p = _held;
    if (p == null) return;
    _held = null;
    p.held = false;
    final v = d.velocity.pixelsPerSecond;
    final target = _aim(p.at, v);
    if (target == null) {
      p.before = p.at - v * Pile.dt;
      return;
    }
    _serve(_dish(p.id), target, speed: v);
  }

  /// Who a plate let go at [p] with speed [v] is meant for.
  Set<String>? _aim(Offset p, Offset v) {
    final everyone = {for (final f in bill.people) f.id};
    // Dropped on the board, or sliding to a stop there. A fast throw that only
    // passes over it is on its way to someone.
    final stop = p + v * .09;
    bool over(Offset x) => (x - boardAt).distance < _boardR + 16;
    if (v.distance < 900 && (over(p) || over(stop))) {
      return everyone;
    }
    final near = _nearest(p)!, face = faces[near]!;
    if ((face.at - p).distance < face.r + 34) return {near};
    if (v.distance < 320 || v.dy > -120) return null;
    // Thrown: whoever is closest to the line it was thrown along.
    String? best;
    var off = .75;
    for (final f in bill.people) {
      final to = faces[f.id]!.at - p;
      final turn = (to.direction - v.direction).abs();
      final by = math.min(turn, math.pi * 2 - turn);
      if (by < off) {
        off = by;
        best = f.id;
      }
    }
    return best == null ? null : {best};
  }

  void _serve(Dish d, Set<String> who, {Offset speed = Offset.zero}) {
    final p = pile[d.id]!..gone = true;
    HapticFeedback.lightImpact();
    final fast = speed.distance > 2600 ? speed / speed.distance * 2600 : speed;
    setState(() {
      d.eaters
        ..clear()
        ..addAll(who);
      _served
        ..remove(d)
        ..add(d);
      for (final (i, id) in who.indexed) {
        final far = (faces[id]!.at - p.at).distance;
        _flights.add(
          _Flight(
            d,
            id,
            p.at,
            who.length == 1
                ? fast
                : Offset((i - (who.length - 1) / 2) * 420, 160),
            who.length == 1 ? p.r : p.r * .62,
            (.26 + far / 2400) + (who.length == 1 ? 0 : .12 + i * .07),
          ),
        );
      }
    });
  }

  void _giveBack(Dish d) {
    final from = d.eaters.isEmpty ? null : faces[d.eaters.first];
    HapticFeedback.mediumImpact();
    for (final id in d.eaters) {
      faces[id]!
        ..poke(1.2)
        ..mouth = 1;
    }
    setState(() {
      d.eaters.clear();
      _served.remove(d);
      _flights.removeWhere((x) => x.dish == d);
      pile[d.id]!
        ..gone = false
        ..r = 16
        ..place(from?.at ?? boardAt, const Offset(60, 420));
    });
  }

  Future<void> _pick(Dish d) async {
    HapticFeedback.lightImpact();
    final who = await showSheet<Set<String>>(
      context,
      EatersSheet(bill: bill, dish: d),
    );
    if (who != null && mounted) _serve(d, who);
  }

  void _tap(TapUpDetails t) {
    final p = t.localPosition;
    if (step == Step.split) {
      for (final x in pile.plates) {
        if (!x.gone && (x.at - p).distance < x.r) {
          _pick(_dish(x.id));
          return;
        }
      }
    }
    for (final f in step == Step.who ? _store.friends : bill.people) {
      final face = faces[f.id];
      if (face == null || (face.at - p).distance > math.max(face.r + 8, 24)) {
        continue;
      }
      if (step == Step.who) return toggle(f);
      face
        ..poke()
        ..cheer(.6);
      HapticFeedback.lightImpact();
      if (step == Step.split && !done) {
        final last = _served.where((d) => d.eaters.contains(f.id)).lastOrNull;
        if (last != null) _giveBack(last);
      }
      return;
    }
  }

  void _hold(LongPressStartDetails d) {
    if (step != Step.who) return;
    for (final f in _store.friends) {
      final face = faces[f.id];
      if (face != null && (face.at - d.localPosition).distance < face.r + 8) {
        _editFriend(f);
        return;
      }
    }
  }

  // ---- Moving between steps ----

  bool get _canGo => switch (step) {
    Step.who => bill.people.length > 1,
    Step.receipt => bill.dishes.isNotEmpty && !_printing,
    Step.split => done,
    Step.tip => true,
  };

  void _go(int by) {
    HapticFeedback.lightImpact();
    FocusScope.of(context).unfocus();
    final next = step.index + by;
    if (next < 0) {
      _leave();
      return;
    }
    if (next == Step.values.length) {
      bill.place = _place.text.trim();
      _store.addBill(bill);
      Navigator.pushReplacement(context, riseRoute<void>(Settle(bill: bill)));
      return;
    }
    _flights.clear();
    setState(() {
      _forward = by > 0;
      step = Step.values[next];
      if (step == Step.split) _setTable();
      if (step == Step.tip)
        _coin.at = Offset(_size.width / 2, _size.height * .6);
    });
  }

  Future<void> _leave() async {
    if (bill.dishes.isNotEmpty) {
      final sure = await showSheet<bool>(
        context,
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Leave this bill?', style: T.title),
            const SizedBox(height: 8),
            const Text('What you’ve entered won’t be saved.', style: T.small),
            const SizedBox(height: 22),
            Builder(
              builder: (c) => PillButton(
                'Keep going',
                dark: true,
                onTap: () => Navigator.pop(c, false),
              ),
            ),
            Builder(
              builder: (c) => TextButton(
                onPressed: () => Navigator.pop(c, true),
                style: TextButton.styleFrom(
                  foregroundColor: C.red,
                  minimumSize: const Size(0, 52),
                ),
                child: const Text('Leave'),
              ),
            ),
          ],
        ),
      );
      if (sure != true) return;
    }
    if (mounted) Navigator.pop(context);
  }

  // ---- The screen ----

  (String, String) get _words => switch (step) {
    Step.who => ('Who’s eating?', 'Tap everyone at the table.'),
    Step.receipt => ('What’s on the bill?', 'Add each dish and its price.'),
    Step.split =>
      done
          ? ('All eaten.', 'Every cent has a home.')
          : ('Who had what?', 'Throw each dish to whoever ate it.'),
    Step.tip => ('How was it?', 'Slide to set the tip.'),
  };

  @override
  Widget build(BuildContext context) {
    final (title, sub) = _words;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (did, _) {
          if (!did) _go(-1);
        },
        child: Scaffold(
          backgroundColor: C.page,
          resizeToAvoidBottomInset: false,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            dragStartBehavior: DragStartBehavior.down,
            onTapUp: _tap,
            onLongPressStart: step == Step.who ? _hold : null,
            onPanStart: step == Step.split ? _dragStart : null,
            onPanUpdate: step == Step.split ? _dragMove : null,
            onPanEnd: step == Step.split ? _dragEnd : null,
            onPanCancel: () {
              _held?.held = false;
              _held = null;
            },
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(painter: _Stage(this, repaint: _frame)),
                _header(),
                Positioned(
                  left: 24,
                  right: 24,
                  top: _pad.top + 60,
                  child: _switch(
                    '$title$_forward',
                    Column(
                      children: [
                        Text(title, style: T.title),
                        const SizedBox(height: 5),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            sub,
                            style: T.small.copyWith(fontSize: 15),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                ..._labels(),
                Positioned(
                  left: 20,
                  right: 20,
                  top: _top + 44,
                  bottom: _bar + 14,
                  child: _switch(
                    'paper${step == Step.receipt}',
                    step != Step.receipt
                        ? const SizedBox.shrink()
                        : Align(
                            alignment: Alignment.topCenter,
                            child: Receipt(
                              dishes: bill.dishes,
                              place: _place,
                              scroll: _scroll,
                              onAdd: _addDish,
                              onSample: _sample,
                              onRemove: _removeDish,
                            ),
                          ),
                    far: 60,
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: _bar + 14,
                  child: _switch(
                    'tip${step == Step.tip}',
                    step != Step.tip
                        ? const SizedBox.shrink()
                        : TipDial(
                            percent: bill.tip,
                            cents: bill.tipCents,
                            onChanged: (v) {
                              if (v == bill.tip) return;
                              HapticFeedback.selectionClick();
                              _coin.poke(.12);
                              setState(() => bill.tip = v);
                            },
                          ),
                    far: 40,
                  ),
                ),
                _button(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Steps move the way you are going, and give way to each other in place.
  Widget _switch(String key, Widget child, {double far = 24}) =>
      AnimatedSwitcher(
        duration: M.of(context, M.slow),
        reverseDuration: M.of(context, M.quick),
        // The old one is out of the way before the new one can be read.
        switchInCurve: const Interval(.25, 1, curve: M.out),
        layoutBuilder: (now, before) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final b in before) IgnorePointer(child: b),
            ?now,
          ],
        ),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: AnimatedBuilder(
            animation: a,
            child: child,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, far * (1 - a.value)),
              child: child,
            ),
          ),
        ),
        child: KeyedSubtree(key: ValueKey(key), child: child),
      );

  Widget _header() => Positioned(
    left: 8,
    right: 8,
    top: _pad.top,
    height: 56,
    child: Row(
      children: [
        IconButton(
          key: const ValueKey('back'),
          onPressed: () => _go(-1),
          tooltip: step == Step.who ? 'Close' : 'Back',
          constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          icon: AnimatedSwitcher(
            duration: M.quick,
            transitionBuilder: swap,
            child: Icon(
              step == Step.who ? Icons.close : Icons.arrow_back,
              key: ValueKey(step == Step.who),
              color: C.ink,
            ),
          ),
        ),
        Expanded(
          child: Semantics(
            label: 'Step ${step.index + 1} of ${Step.values.length}',
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final s in Step.values)
                  AnimatedContainer(
                    duration: M.of(context, M.base),
                    curve: M.out,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: s == step ? 26 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: s.index <= step.index
                          ? C.ink
                          : const Color(0xFFD9D9DD),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ),
        ),
        AnimatedOpacity(
          duration: M.quick,
          opacity: step == Step.split && _served.isNotEmpty ? 1 : 0,
          child: IconButton(
            key: const ValueKey('undo'),
            onPressed: step == Step.split && _served.isNotEmpty
                ? () => _giveBack(_served.last)
                : null,
            tooltip: 'Undo',
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
            icon: const Icon(Icons.undo, color: C.ink),
          ),
        ),
      ],
    ),
  );

  List<Widget> _labels() {
    final all = _store.friends, who = step == Step.who;
    final n = who ? all.length + 1 : bill.people.length;
    final eaten = bill.plates, shares = bill.shares;
    // What is still in the air is not theirs yet.
    for (final x in _flights) {
      eaten[x.to] = eaten[x.to]! - bill.portions(x.dish)[x.to]!;
    }
    var seat = 0;
    final out = <Widget>[];
    for (final f in all) {
      final sits = _in(f), shown = who || sits;
      final s = _seat(shown ? seat++ : 0, n, step);
      final y =
          s.at.dy + s.r * (step == Step.split ? (done ? 1.32 : 1.2) : 1) + 7;
      final visible = shown && step != Step.receipt;
      out.add(
        AnimatedPositioned(
          key: ValueKey('label-${f.id}'),
          duration: M.of(context, M.slow),
          curve: M.out,
          left: s.at.dx - s.wide / 2,
          top: y,
          width: s.wide,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: M.quick,
              opacity: visible ? 1 : 0,
              child: Enter(
                delay: 260 + wave(out.length),
                child: Column(
                  children: [
                    Text(
                      f.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: T.small.copyWith(
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                        color: sits ? C.ink : C.grey,
                      ),
                    ),
                    if (!who && sits)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Money(
                          (step == Step.tip ? shares : eaten)[f.id]!,
                          style: T.number.copyWith(
                            fontSize: step == Step.split && done ? 24 : 17,
                            letterSpacing: -.4,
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
    }
    if (who && all.length < Store.maxFriends) {
      final s = _seat(all.length, n, step), r = math.max(s.r, 22.0);
      out.add(
        AnimatedPositioned(
          key: const ValueKey('plus'),
          duration: M.of(context, M.slow),
          curve: M.out,
          left: s.at.dx - s.wide / 2,
          top: s.at.dy - r,
          width: s.wide,
          child: Enter(
            delay: 420,
            child: Press(
              key: const ValueKey('addFriend'),
              label: 'Add a friend',
              scale: .93,
              onTap: _editFriend,
              child: Column(
                children: [
                  Container(
                    width: r * 2,
                    height: r * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      border: Border.all(
                        color: const Color(0xFFCFCFD4),
                        width: 1.5,
                      ),
                    ),
                    child: const Icon(Icons.add, color: C.ink),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    'Add',
                    style: T.small.copyWith(
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return out;
  }

  Widget _button() {
    // The pile needs the space until the last dish is gone.
    final hide = step == Step.split && !done;
    final text = switch (step) {
      Step.who when bill.people.length < 2 => 'Pick at least one friend',
      Step.who => 'Table for ${bill.people.length}',
      Step.receipt when bill.dishes.isEmpty => 'Add a dish first',
      Step.receipt =>
        'Serve ${bill.dishes.length} ${plural(bill.dishes.length, 'dish', 'dishes')}',
      Step.split => 'Add a tip',
      Step.tip => 'Split ${money(bill.total)}',
    };
    return AnimatedPositioned(
      duration: M.of(context, M.slow),
      curve: M.out,
      left: math.max(24, (_size.width - 420) / 2),
      right: math.max(24, (_size.width - 420) / 2),
      bottom: hide ? -90 : math.max(_pad.bottom, 16),
      child: PillButton(
        text,
        key: const ValueKey('next'),
        dark: true,
        onTap: _canGo ? () => _go(1) : null,
      ),
    );
  }
}

extension on int? {
  int get or0 => this ?? 0;
}

/// Paints the friends, the pile and everything in the air.
class _Stage extends CustomPainter {
  _Stage(this.s, {super.repaint});
  final BillFlowState s;

  static final _text = <String, TextPainter>{};
  static TextPainter _word(String key, String text, TextStyle style) =>
      _text[key] ??= TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();

  static void _write(Canvas c, TextPainter p, Offset at, double scale) {
    c
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(scale);
    p.paint(c, Offset(-p.width / 2, -p.height / 2));
    c.restore();
  }

  static void _emoji(Canvas c, String e, Offset at, double size) => _write(
    c,
    _word(
      e,
      e,
      const TextStyle(
        fontSize: 64,
        height: 1.15,
        color: Colors.black,
        fontFamily: 'Inter',
        fontFamilyFallback: ['Apple Color Emoji', 'Noto Color Emoji'],
      ),
    ),
    at + Offset(0, size * .05),
    size / 64,
  );

  void _plate(Canvas c, Dish d, Offset at, double r, {bool held = false}) {
    c.drawCircle(
      at + Offset(0, held ? 14 : 4),
      r,
      Paint()
        ..color = Color(held ? 0x2E000000 : 0x1C000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, held ? 14 : 6),
    );
    c.drawCircle(at, r, Paint()..color = Colors.white);
    c.drawCircle(
      at,
      r * .9,
      Paint()
        ..color = C.line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    _emoji(c, d.emoji, at - Offset(0, r * .17), r * .88);
    if (r > 20) {
      final p = _word(
        '\$${d.cents}',
        money(d.cents),
        const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 26,
          letterSpacing: -.5,
          color: C.ink,
        ),
      );
      _write(
        c,
        p,
        at + Offset(0, r * .54),
        math.min(math.max(r * .3, 11) / 26, r * 1.45 / p.width),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final show = s._pileShown;
    if (show > .02 && s.bill.left > 0) _drawBoard(canvas, show);
    for (final f in s._store.friends) {
      final face = s.faces[f.id];
      if (face != null) paintFace(canvas, face, f.color, hair: f.look);
    }
    paintCoin(canvas, s._coin);
    if (show > .02) {
      final dishes = {for (final d in s.bill.dishes) d.id: d};
      for (final p in s.pile.plates) {
        if (p.gone || p == s._held || dishes[p.id] == null) continue;
        _plate(canvas, dishes[p.id]!, p.at, p.r * show);
      }
      final h = s._held;
      if (h != null) {
        _plate(canvas, dishes[h.id]!, h.at, h.r * 1.1, held: true);
      }
      for (final x in s._flights) {
        final left = 1 - ramp(x.t / x.time, .55, 1) * .72;
        if (x.r < 32 && x.dish.eaters.length > 1) {
          _emoji(canvas, x.dish.emoji, x.at, x.r * 1.25 * left);
        } else {
          _plate(canvas, x.dish, x.at, x.r * left);
        }
      }
    }
    for (final p in s._pops) {
      _drawPop(canvas, p);
    }
  }

  void _drawBoard(Canvas canvas, double show) {
    final at = s.boardAt, r = s._boardR * s._board * show;
    final hot = ramp(s._board, 1, 1.14);
    canvas.drawCircle(at, r, Paint()..color = Color.lerp(C.fill, C.coin, hot)!);
    // A dashed rim that turns slowly.
    final rim = Paint()
      ..color = Color.lerp(const Color(0xFFBDBDC4), C.ink, hot)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 18; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: at, radius: r),
        i * math.pi / 9 + s._time * .25,
        math.pi / 18,
        false,
        rim,
      );
    }
    final word = _word(
      'everyone',
      'Everyone',
      const TextStyle(
        fontFamily: 'Inter',
        fontWeight: FontWeight.w600,
        fontSize: 26,
        letterSpacing: -.3,
        color: C.ink,
      ),
    );
    _write(canvas, word, at, r * 1.45 / word.width);
  }

  void _drawPop(Canvas canvas, _Pop p) {
    final up = M.out.transform(ramp(p.t, 0, .7));
    final fade = ramp(p.t, 0, .08) * (1 - ramp(p.t, .65, 1));
    for (var i = 0; i < 7; i++) {
      final a = i * .9 + p.at.dx,
          k = Curves.easeOut.transform(ramp(p.t, 0, .5));
      canvas.drawCircle(
        p.at + const Offset(0, 46) + Offset(math.cos(a), math.sin(a)) * 52 * k,
        3.4 * (1 - k),
        Paint()..color = p.color,
      );
    }
    final word = TextPainter(
      text: TextSpan(
        text: p.text,
        style: TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w600,
          fontSize: 17,
          color: C.ink.withValues(alpha: fade),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    _write(canvas, word, p.at - Offset(0, 9 * up), .7 + .3 * up);
    word.dispose();
  }

  /// Lets a screen reader find the friends and dishes and act on them.
  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (_) => [
        if (s.step == Step.who)
          for (final f in s._store.friends)
            if (s.faces[f.id] case final face?)
              CustomPainterSemantics(
                rect: Rect.fromCircle(
                  center: face.at,
                  radius: math.max(face.r, 24),
                ),
                properties: SemanticsProperties(
                  label: f.name,
                  button: true,
                  selected: s._in(f),
                  onTap: () => s.toggle(f),
                  textDirection: TextDirection.ltr,
                ),
              ),
        if (s.step == Step.split)
          for (final p in s.pile.plates)
            if (!p.gone)
              CustomPainterSemantics(
                rect: Rect.fromCircle(center: p.at, radius: math.max(p.r, 24)),
                properties: SemanticsProperties(
                  label: '${s._dish(p.id).name}, ${money(s._dish(p.id).cents)}',
                  hint: 'Choose who had it',
                  button: true,
                  onTap: () => s._pick(s._dish(p.id)),
                  textDirection: TextDirection.ltr,
                ),
              ),
      ];

  @override
  bool shouldRebuildSemantics(_Stage o) => true;
  @override
  bool shouldRepaint(_Stage o) => true;
}
