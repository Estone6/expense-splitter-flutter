import 'dart:math' as math;

/// Change this to use another currency.
const currency = r'$';

/// 128450 becomes $1,284.50.
String money(int cents) {
  final whole = '${cents.abs() ~/ 100}'.replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+$)'),
    (m) => '${m[1]},',
  );
  final rest = '${cents.abs() % 100}'.padLeft(2, '0');
  return '${cents < 0 ? '-' : ''}$currency$whole.$rest';
}

/// Reads what someone typed: 12, 12.5 and 12,50 all work. Null if it doesn't.
int? parseMoney(String text) {
  final t = text.replaceAll(currency, '').trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{0,5}(\.\d{0,2})?$').hasMatch(t)) return null;
  final v = double.tryParse(t);
  return v == null || v <= 0 ? null : (v * 100).round();
}

/// Shares [cents] out by [weights]. The shares always add up to [cents]: the
/// odd cents go to whoever was rounded down the most.
List<int> shareOut(int cents, List<int> weights) {
  final sum = weights.fold(0, (a, b) => a + b);
  if (sum == 0) return List.filled(weights.length, 0);
  final shares = [for (final w in weights) cents * w ~/ sum];
  final order = [for (var i = 0; i < weights.length; i++) i]
    ..sort((a, b) {
      final by = (cents * weights[b] % sum).compareTo(cents * weights[a] % sum);
      return by != 0 ? by : a.compareTo(b);
    });
  final left = cents - shares.fold(0, (a, b) => a + b);
  for (var i = 0; i < math.min(left, order.length); i++) {
    shares[order[i]]++;
  }
  return shares;
}

String plural(int n, String one, [String? many]) =>
    n == 1 ? one : many ?? '${one}s';
