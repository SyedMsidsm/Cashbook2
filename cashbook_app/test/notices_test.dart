import 'package:cashbook_app/core/settings.dart';
import 'package:cashbook_app/core/widget_link.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/widget_data.dart';
import 'package:cashbook_app/features/settings/settings_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

/// The notifications: his switches, and what the app hands to Android.
class AskedWidgets extends WidgetLink {
  int asked = 0;
  final shown = <String>[];

  @override
  Future<void> notice(String kind, String title, String text) async =>
      shown.add(kind);

  @override
  Future<void> askNotices() async => asked++;
}

void main() {
  sqfliteFfiInit();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('five start on, and his choices are kept', () async {
    final settings = AppSettings();
    await settings.load();
    expect(settings.notices, {'n1', 'n2', 'n5', 'n7'});
    await settings.setNotice('n4', true);
    await settings.setNotice('n2', false);
    await settings.setReminderMinutes(22 * 60 + 17);
    final again = AppSettings();
    await again.load();
    expect(again.notices, {'n1', 'n4', 'n5', 'n7'});
    expect(again.reminderMinutes, 22 * 60 + 17);
    expect(again.cashMinutes, 20 * 60);
  });

  test('the data says who is below zero, never how much', () async {
    final db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    final shop = await addAccount(db, 'Shop');
    await saveEntry(
      db,
      account: shop,
      income: false,
      paise: 500000,
      at: sampleToday,
      description: 'Rent',
      notes: '',
      items: const [],
      photos: const [],
      now: sampleToday,
    );
    final data = await widgetData(db, sampleToday, amounts: false);
    expect(data['below'], ['Shop']);
    expect(data.toString().contains('5,000'), isFalse);
    await db.close();
  });

  testWidgets(
    'the test button shows a notification even with all switches off',
    (tester) async {
      final settings = AppSettings();
      await settings.setNotice('n1', false);
      final fake = AskedWidgets();
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppL10n.localizationsDelegates,
          supportedLocales: AppL10n.supportedLocales,
          home: SettingsScreen(settings: settings, widgets: fake),
        ),
      );
      await tester.ensureVisible(find.byKey(const Key('notice-test')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('notice-test')));
      await tester.pump();
      expect(fake.shown, ['test']);
      expect(fake.asked, 1);
    },
  );

  testWidgets('each notification has a switch; turning one on asks the phone', (
    tester,
  ) async {
    final settings = AppSettings();
    final fake = AskedWidgets();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: SettingsScreen(settings: settings, widgets: fake),
      ),
    );
    for (var i = 1; i <= 13; i++) {
      final key = find.byKey(Key('notice-n$i'));
      await tester.ensureVisible(key);
      await tester.pump();
      expect(key, findsOneWidget);
    }
    await tester.ensureVisible(find.byKey(const Key('notice-n4')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('notice-n4')));
    await tester.pump();
    expect(settings.notices, contains('n4'));
    expect(fake.asked, 1);
    // The hour to be reminded at shows once it is on.
    expect(find.text('Remind me at'), findsOneWidget);
    // He picks his own time on the phone's clock.
    await tester.tap(find.byKey(const Key('time-Remind me at')));
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(settings.reminderMinutes, 21 * 60);
    await tester.tap(find.byKey(const Key('notice-n4')));
    await tester.pump();
    expect(settings.notices, isNot(contains('n4')));
    expect(fake.asked, 1);
  });
}
