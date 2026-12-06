import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bug: the app has an AppCompat theme, or installing an update '
      'crashes', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final application = RegExp(r'<application\b[^>]*>')
        .firstMatch(manifest)![0]!;
    expect(application, contains('android:theme="@style/Theme.AppCompat'));
  });
}
