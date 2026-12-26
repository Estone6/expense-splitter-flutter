import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/face.dart';
import '../../core/money.dart';
import '../../core/motion.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

const _guesses = {
  '🍕': ['pizza', 'margherita', 'calzone', 'pepperoni'],
  '🍝': ['pasta', 'spaghetti', 'lasagn', 'carbonara', 'gnocchi', 'penne'],
  '🍔': ['burger', 'slider'],
  '🌮': ['taco', 'burrito', 'nacho', 'quesadilla'],
  '🍣': ['sushi', 'maki', 'nigiri', 'sashimi', 'roll'],
  '🍜': ['ramen', 'noodle', 'pho', 'soup', 'udon'],
  '🍛': ['curry', 'biryani', 'masala', 'dal', 'rice'],
  '🥗': ['salad', 'bowl', 'greens'],
  '🍟': ['fries', 'chips'],
  '🍗': ['chicken', 'wings'],
  '🥩': ['steak', 'beef', 'lamb', 'kebab'],
  '🐟': ['fish', 'salmon', 'tuna', 'prawn', 'shrimp'],
  '🥖': ['bread', 'focaccia', 'baguette', 'naan'],
  '🍰': ['cake', 'tiramisu', 'dessert', 'pie', 'brownie'],
  '🍨': ['ice cream', 'gelato', 'sorbet'],
  '☕': ['coffee', 'latte', 'espresso', 'cappuccino', 'tea', 'chai'],
  '🍺': ['beer', 'lager', 'ipa', 'ale'],
  '🍷': ['wine', 'red', 'white', 'rosé'],
  '🍹': ['cocktail', 'mojito', 'spritz', 'margarita'],
  '🍋': ['lemonade', 'juice', 'lassi', 'smoothie', 'soda', 'cola', 'water'],
};

/// The emoji that fits a dish's name, or a plate.
String emojiFor(String name) {
  final n = name.toLowerCase();
  for (final MapEntry(key: emoji, value: words) in _guesses.entries) {
    // From the start of a word, so "price" is not rice.
    if (words.any((w) => RegExp('(^|\\W)${RegExp.escape(w)}').hasMatch(n))) {
      return emoji;
    }
  }
  return '🍽️';
}

/// Name and price. The picture picks itself. Closes with the dish.
class DishSheet extends StatefulWidget {
  const DishSheet({super.key, required this.id});
  final String id;
  @override
  State<DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<DishSheet> {
  final _name = TextEditingController(), _price = TextEditingController();
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim(), cents = parseMoney(_price.text);
    if (name.isEmpty || cents == null) {
      HapticFeedback.heavyImpact();
      return setState(() => _tried = true);
    }
    HapticFeedback.lightImpact();
    Navigator.pop(context, Dish(widget.id, name, emojiFor(name), cents));
  }

  @override
  Widget build(BuildContext context) {
    final emoji = emojiFor(_name.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AnimatedSwitcher(
              duration: M.of(context, M.base),
              switchInCurve: Curves.easeOutBack,
              transitionBuilder: (child, a) =>
                  ScaleTransition(scale: a, child: child),
              child: EmojiDisc(emoji, C.coin, key: ValueKey(emoji), size: 60),
            ),
            const SizedBox(width: 16),
            const Expanded(child: Text('Add a dish', style: T.title)),
          ],
        ),
        const SizedBox(height: 20),
        Field(
          'What was it?',
          _name,
          key: const ValueKey('dishName'),
          hint: 'Garlic bread',
          maxLength: 40,
          action: TextInputAction.next,
          error: _tried && _name.text.trim().isEmpty ? 'Give it a name' : null,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        Field(
          'Price',
          _price,
          key: const ValueKey('dishPrice'),
          hint: '7.00',
          type: const TextInputType.numberWithOptions(decimal: true),
          action: TextInputAction.done,
          error: _tried && parseMoney(_price.text) == null
              ? 'Enter a price, like 7.50'
              : null,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: 22),
        PillButton(
          'Add to the bill',
          key: const ValueKey('saveDish'),
          dark: true,
          onTap: _save,
        ),
      ],
    );
  }
}

/// A new friend, or a change to one. Closes with the friend, or with false
/// when they should be removed.
class FriendSheet extends StatefulWidget {
  const FriendSheet({super.key, required this.friend, this.isNew = false});
  final Friend friend;
  final bool isNew;
  @override
  State<FriendSheet> createState() => _FriendSheetState();
}

class _FriendSheetState extends State<FriendSheet> {
  late final _name = TextEditingController(
    text: widget.isNew ? '' : widget.friend.name,
  );
  late int _look = widget.friend.look;
  bool _tried = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _tried = true);
    HapticFeedback.lightImpact();
    Navigator.pop<Object>(context, Friend(widget.friend.id, name, _look));
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        widget.isNew
            ? 'Who’s joining?'
            : widget.friend.isYou
            ? 'That’s you'
            : 'Change friend',
        style: T.title,
      ),
      const SizedBox(height: 18),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < C.friends.length; i++)
            Press(
              label: 'Look ${i + 1}',
              selected: i == _look,
              scale: .92,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _look = i);
              },
              child: AnimatedContainer(
                duration: M.quick,
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == _look ? C.fill : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: i == _look ? C.ink : C.line,
                    width: i == _look ? 1.5 : 1,
                  ),
                ),
                child: FaceBadge(Friend('', '', i), joy: i == _look ? 1 : .3),
              ),
            ),
        ],
      ),
      const SizedBox(height: 18),
      if (!widget.friend.isYou)
        Field(
          'Name',
          _name,
          key: const ValueKey('friendName'),
          hint: 'Maya',
          maxLength: 24,
          action: TextInputAction.done,
          error: _tried && _name.text.trim().isEmpty ? 'Enter a name' : null,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
      const SizedBox(height: 22),
      PillButton(
        widget.isNew ? 'Add to the table' : 'Save',
        key: const ValueKey('saveFriend'),
        dark: true,
        onTap: _save,
      ),
      if (!widget.isNew && !widget.friend.isYou)
        TextButton(
          onPressed: () => Navigator.pop<Object>(context, false),
          style: TextButton.styleFrom(
            foregroundColor: C.red,
            minimumSize: const Size(0, 52),
          ),
          child: const Text('Remove from my friends'),
        ),
    ],
  );
}

/// Tap to choose who shared one dish. Works without throwing anything.
class EatersSheet extends StatefulWidget {
  const EatersSheet({super.key, required this.bill, required this.dish});
  final Bill bill;
  final Dish dish;
  @override
  State<EatersSheet> createState() => _EatersSheetState();
}

class _EatersSheetState extends State<EatersSheet> {
  late final _who = {...widget.dish.eaters};

  @override
  Widget build(BuildContext context) {
    final each = _who.isEmpty ? 0 : (widget.dish.cents / _who.length).round();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            EmojiDisc(widget.dish.emoji, C.coin, size: 56),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.dish.name,
                    style: T.heading,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _who.length < 2
                        ? money(widget.dish.cents)
                        : '${money(widget.dish.cents)}, about ${money(each)} each',
                    style: T.small,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final p in widget.bill.people)
              Press(
                key: ValueKey('eater-${p.id}'),
                label: p.name,
                selected: _who.contains(p.id),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(
                    () => _who.contains(p.id)
                        ? _who.remove(p.id)
                        : _who.add(p.id),
                  );
                },
                child: AnimatedContainer(
                  duration: M.quick,
                  padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
                  decoration: BoxDecoration(
                    color: _who.contains(p.id) ? C.ink : C.fill,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FaceBadge(p, size: 40, joy: _who.contains(p.id) ? 1 : .3),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.strong.copyWith(
                            color: _who.contains(p.id) ? Colors.white : C.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
        PillButton(
          'Serve it',
          key: const ValueKey('serve'),
          dark: true,
          onTap: _who.isEmpty ? null : () => Navigator.pop(context, _who),
        ),
      ],
    );
  }
}
