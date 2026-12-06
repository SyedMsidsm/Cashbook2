import 'package:cashbook_app/features/lock/lock_controller.dart';
import 'package:cashbook_app/features/lock/lock_services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PIN', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('is checked right, and never stored as typed', () async {
      const pins = PinStore();
      expect(await pins.hasPin(), isFalse);
      expect(await pins.verify('2580'), isFalse);
      await pins.setPin('2580');
      expect(await pins.hasPin(), isTrue);
      expect(await pins.verify('2580'), isTrue);
      expect(await pins.verify('2581'), isFalse);
      final stored = await const FlutterSecureStorage().readAll();
      expect(stored.values.single, isNot(contains('2580')));
    });

    test('a new PIN replaces the old one', () async {
      const pins = PinStore();
      await pins.setPin('1111');
      await pins.setPin('2222');
      expect(await pins.verify('1111'), isFalse);
      expect(await pins.verify('2222'), isTrue);
    });
  });

  group('locking again', () {
    var now = DateTime(2026, 11, 29, 10);
    late LockController lock;
    setUp(() => lock = LockController(now: () => now));

    void away(Duration time) {
      lock.left();
      now = now.add(time);
      lock.returned();
    }

    test('starts locked', () => expect(lock.locked, isTrue));

    test('a short break keeps it open', () {
      lock.unlock();
      away(lockAfter - const Duration(seconds: 1));
      expect(lock.locked, isFalse);
    });

    test('the chosen time locks it', () {
      lock.unlock();
      away(lockAfter);
      expect(lock.locked, isTrue);
    });

    test('a clock moved back locks it', () {
      lock.unlock();
      away(const Duration(hours: -1));
      expect(lock.locked, isTrue);
    });

    test('two "left" signals count from the first one', () {
      lock.unlock();
      lock.left();
      now = now.add(lockAfter);
      lock.left();
      lock.returned();
      expect(lock.locked, isTrue);
    });
  });
}
