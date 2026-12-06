import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Where the PIN is kept. Only a salted hash is stored, never the PIN itself.
class PinStore {
  const PinStore([this._storage = const FlutterSecureStorage()]);
  final FlutterSecureStorage _storage;

  static const _key = 'pin';
  static const _triesKey = 'pin_wrong_tries';
  static const _untilKey = 'pin_wait_until';

  /// After every [triesBeforeWait] wrong PINs in a row he waits, each time
  /// longer; the last wait then repeats.
  static const triesBeforeWait = 5;
  static const waits = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  /// How much longer he must wait; zero if not at all. Closing the app does
  /// not shorten it.
  // shortcut: moving the phone's clock forward ends a wait early; use the
  // phone's start-up timer if that ever matters.
  Future<Duration> waitLeft(DateTime now) async {
    final until = int.tryParse(await _storage.read(key: _untilKey) ?? '');
    if (until == null) return Duration.zero;
    var left = DateTime.fromMillisecondsSinceEpoch(until).difference(now);
    if (left > waits.last) {
      // The clock was moved back: never longer than the longest wait.
      left = waits.last;
      await _waitUntil(now.add(left));
    }
    return left.isNegative ? Duration.zero : left;
  }

  Future<void> _waitUntil(DateTime until) =>
      _storage.write(key: _untilKey, value: '${until.millisecondsSinceEpoch}');

  /// Checks a typed PIN and counts the wrong ones.
  Future<bool> attempt(String pin, DateTime now) async {
    if (await waitLeft(now) > Duration.zero) return false;
    if (await verify(pin)) {
      await clearTries();
      return true;
    }
    final tries =
        (int.tryParse(await _storage.read(key: _triesKey) ?? '') ?? 0) + 1;
    await _storage.write(key: _triesKey, value: '$tries');
    if (tries % triesBeforeWait == 0) {
      final which = (tries ~/ triesBeforeWait - 1).clamp(0, waits.length - 1);
      await _waitUntil(now.add(waits[which]));
    }
    return false;
  }

  Future<void> clearTries() async {
    await _storage.delete(key: _triesKey);
    await _storage.delete(key: _untilKey);
  }

  static String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<bool> hasPin() async => await _storage.read(key: _key) != null;

  // Salt and hash are one value, so a half-saved new PIN can't lock him out.
  Future<void> setPin(String pin) async {
    final random = Random.secure();
    final salt = base64Url.encode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    await _storage.write(key: _key, value: '$salt ${_hash(pin, salt)}');
    await clearTries();
  }

  Future<bool> verify(String pin) async {
    final parts = (await _storage.read(key: _key))?.split(' ');
    if (parts == null || parts.length != 2) return false;
    return _hash(pin, parts[0]) == parts[1];
  }
}

/// The phone's fingerprint check.
class Biometrics {
  const Biometrics();

  /// True when the phone has a fingerprint enrolled.
  Future<bool> available() async {
    try {
      return (await LocalAuthentication().getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Fingerprint only: the app's own PIN is the backup, not the phone's.
  Future<bool> authenticate(String reason) async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: reason,
        biometricOnly: true,
      );
    } catch (_) {
      // Cancelled, too many tries, or no sensor: the PIN is still there.
      return false;
    }
  }
}
