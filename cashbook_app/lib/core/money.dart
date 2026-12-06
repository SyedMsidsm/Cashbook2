import 'package:intl/intl.dart';

/// The most one amount can be: ₹99,99,99,999.99.
const maxPaise = 99999999999;

/// Whole paise as rupees with Indian grouping and English digits, never going
/// through a decimal number: 50203500 -> "₹5,02,035", -5850 -> "−₹58.50".
String formatRupees(int paise) {
  final p = paise.abs();
  final whole = NumberFormat.decimalPattern('en_IN').format(p ~/ 100);
  final rest = p % 100 == 0 ? '' : '.${'${p % 100}'.padLeft(2, '0')}';
  return '${paise < 0 ? '−' : ''}₹$whole$rest';
}

/// What is typed in an amount box ("45", "58.5", ".50", "1,200") -> paise.
/// Null if it is empty, unreadable, has more than 2 decimals or is too big.
int? parseRupees(String text) {
  final t = text.replaceAll(RegExp(r'[,\s₹]'), '');
  final m = RegExp(r'^(\d{0,12})(?:\.(\d{0,2}))?$').firstMatch(t);
  if (m == null) return null;
  final whole = m.group(1)!;
  final fraction = m.group(2) ?? '';
  if (whole.isEmpty && fraction.isEmpty) return null;
  final paise =
      int.parse(whole.isEmpty ? '0' : whole) * 100 +
      int.parse(fraction.padRight(2, '0'));
  return paise <= maxPaise ? paise : null;
}

/// Paise as text for an amount box: "45" or "58.50" (no ₹, no commas).
String paiseToInput(int paise) => paise % 100 == 0
    ? '${paise ~/ 100}'
    : '${paise ~/ 100}.${'${paise % 100}'.padLeft(2, '0')}';
