import 'money.dart';

/// A sum such as "120+80−15" -> whole paise, rounded to the paisa (spec §5).
/// It works in exact fractions, never in decimal numbers. Null if the sum
/// cannot be read, divides by zero or is bigger than [maxPaise]. The answer
/// can be below zero.
int? calculate(String sum) {
  final text = sum
      .replaceAll(RegExp(r'[\s,₹]'), '')
      .replaceAll('−', '-')
      .replaceAll(RegExp('[×xX]'), '*')
      .replaceAll('÷', '/');
  if (text.isEmpty || text.length > 100) return null;
  final result = _Sum(text).read();
  if (result == null) return null;
  final (top, bottom) = result;
  // To paise, halves going away from zero.
  final paise =
      (top.abs() * BigInt.from(200) + bottom) ~/ (bottom * BigInt.two);
  if (paise > BigInt.from(maxPaise)) return null;
  return top.isNegative ? -paise.toInt() : paise.toInt();
}

/// A fraction: top over a bottom that is always above zero.
typedef _Fraction = (BigInt, BigInt);

/// Reads a sum from left to right, × and ÷ before + and −.
class _Sum {
  _Sum(this.text);
  final String text;
  int _at = 0;

  _Fraction? read() {
    final value = _terms();
    return _at == text.length ? value : null;
  }

  bool _take(String c) {
    if (_at >= text.length || text[_at] != c) return false;
    _at++;
    return true;
  }

  _Fraction? _terms() {
    var value = _factors();
    while (value != null) {
      final int sign;
      if (_take('+')) {
        sign = 1;
      } else if (_take('-')) {
        sign = -1;
      } else {
        break;
      }
      final next = _factors();
      if (next == null) return null;
      value = (
        value.$1 * next.$2 + next.$1 * value.$2 * BigInt.from(sign),
        value.$2 * next.$2,
      );
    }
    return value;
  }

  _Fraction? _factors() {
    var value = _one();
    while (value != null) {
      if (_take('*')) {
        final next = _one();
        if (next == null) return null;
        value = (value.$1 * next.$1, value.$2 * next.$2);
      } else if (_take('/')) {
        final next = _one();
        if (next == null || next.$1 == BigInt.zero) return null;
        final top = value.$1 * next.$2;
        final bottom = value.$2 * next.$1;
        value = bottom.isNegative ? (-top, -bottom) : (top, bottom);
      } else {
        break;
      }
    }
    return value;
  }

  /// A number, a sum in brackets, or either with a minus in front.
  _Fraction? _one() {
    if (_take('-')) {
      final value = _one();
      return value == null ? null : (-value.$1, value.$2);
    }
    if (_take('(')) {
      final value = _terms();
      return value != null && _take(')') ? value : null;
    }
    final number = RegExp(r'(\d*)(?:\.(\d*))?').matchAsPrefix(text, _at)!;
    final digits = '${number.group(1)}${number.group(2) ?? ''}';
    if (digits.isEmpty) return null;
    _at = number.end;
    return (
      BigInt.parse(digits),
      BigInt.from(10).pow((number.group(2) ?? '').length),
    );
  }
}
