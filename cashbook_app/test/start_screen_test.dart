import 'dart:async';

import 'package:cashbook_app/core/start_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void android(WidgetTester tester, Future<Object?> Function()? answer) {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      startChannel,
      answer == null ? null : (call) => answer(),
    );
    addTearDown(() => messenger.setMockMethodCallHandler(startChannel, null));
  }

  testWidgets('bug: the intro began behind the start-up screen', (
    tester,
  ) async {
    final gone = Completer<Object?>();
    android(tester, () => gone.future);
    var seen = false;
    unawaited(whenSeen(Future.value()).then((_) => seen = true));
    await tester.pump(const Duration(milliseconds: 900));
    // Flutter has drawn, but the start-up screen is still on top.
    expect(seen, isFalse);
    gone.complete(null);
    await tester.pump();
    await tester.pump();
    expect(seen, isTrue);
  });

  testWidgets('with no answer it plays after 2 s', (tester) async {
    android(tester, () => Completer<Object?>().future);
    var seen = false;
    unawaited(whenSeen(Future.value()).then((_) => seen = true));
    await tester.pump(const Duration(milliseconds: 1900));
    expect(seen, isFalse);
    await tester.pump(const Duration(milliseconds: 200));
    expect(seen, isTrue);
  });

  testWidgets('a phone that cannot say starts at once', (tester) async {
    android(tester, () async => throw PlatformException(code: 'no'));
    var seen = false;
    unawaited(whenSeen(Future.value()).then((_) => seen = true));
    await tester.pump();
    await tester.pump();
    expect(seen, isTrue);
  });
}
