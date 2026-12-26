import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/coin.dart';
import 'core/motion.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'features/home.dart';
import 'features/welcome.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The table is laid out for a phone held upright.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(EvensApp(store: await Store.load()));
}

class EvensApp extends StatelessWidget {
  const EvensApp({super.key, required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: MaterialApp(
      title: 'Evens',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      home: const _Start(),
    ),
  );
}

/// First time: the coin to slice. After that: the logo, then home.
class _Start extends StatefulWidget {
  const _Start();
  @override
  State<_Start> createState() => _StartState();
}

class _StartState extends State<_Start> with SingleTickerProviderStateMixin {
  late final _logo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  bool _launching = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_logo.isAnimating || _logo.isCompleted) return;
    if (calm(context)) _logo.duration = const Duration(milliseconds: 1);
    _logo.forward().whenComplete(() {
      if (mounted) setState(() => _launching = false);
    });
  }

  @override
  void dispose() {
    _logo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final Widget page = !store.welcomed
        ? Welcome(key: const ValueKey('welcome'), onDone: store.welcome)
        : _launching
        ? ColoredBox(
            key: const ValueKey('launch'),
            color: Colors.white,
            child: Center(
              child: AnimatedBuilder(
                animation: _logo,
                builder: (_, __) => Logo(
                  size: 110,
                  t: Curves.easeOutBack.transform(ramp(_logo.value, .2, .85)),
                ),
              ),
            ),
          )
        : const Home(key: ValueKey('home'));
    return AnimatedSwitcher(
      duration: Duration(milliseconds: calm(context) ? 200 : 700),
      layoutBuilder: (now, before) =>
          Stack(fit: StackFit.expand, children: [...before, ?now]),
      transitionBuilder: (child, a) => child.key != page.key
          // The old screen waits, fully shown, underneath the new one.
          ? child
          : calm(context)
          ? FadeTransition(opacity: a, child: child)
          : CircleReveal(animation: a, y: .5, child: child),
      child: page,
    );
  }
}
