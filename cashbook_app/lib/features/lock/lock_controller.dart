import 'package:flutter/foundation.dart';

/// How long the app may be left before it locks again, unless he chooses
/// longer in Settings (spec §3.6).
const lockAfter = Duration(minutes: 1);

/// Whether the app is locked. It starts locked.
class LockController extends ChangeNotifier {
  LockController({DateTime Function()? now}) : _now = now ?? DateTime.now;

  final DateTime Function() _now;
  Duration after = lockAfter;
  bool _locked = true;
  bool get locked => _locked;
  DateTime? _leftAt;

  void unlock() {
    _locked = false;
    _leftAt = null;
    notifyListeners();
  }

  /// The app went out of sight.
  void left() => _leftAt ??= _now();

  /// The app is back in sight.
  void returned() {
    final leftAt = _leftAt;
    _leftAt = null;
    if (_locked || leftAt == null) return;
    final away = _now().difference(leftAt);
    // A negative time means the phone's clock was moved: lock to be safe.
    if (away.isNegative || away >= after) {
      _locked = true;
      notifyListeners();
    }
  }
}
