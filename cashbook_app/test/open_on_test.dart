import 'dart:io';

import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/core/settings.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/features/home/entry_list.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/features/home/period_widgets.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'entry_screen_test.dart' show FakeTools;

/// The day's title stays at the top while its entries scroll, and the cash book
/// opens on the period he chose.
void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeTools tools;
  final now = DateTime(2026, 11, 30, 18, 56);

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tools = FakeTools(Directory.systemTemp.createTempSync('cashbook_open'));
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    for (var day = 28; day <= 30; day++) {
      for (var i = 0; i < 10; i++) {
        await db.insert('entries', {
          'account_id': 1,
          'type': 'in',
          'amount_paise': 100,
          'at': DateTime(2026, 11, day, 10, i).millisecondsSinceEpoch,
          'created': 0,
          'changed': 0,
        });
      }
    }
  });
  tearDown(() async {
    await db.close();
    try {
      tools.folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a file open.
    }
  });

  Future<void> open(WidgetTester tester, [AppSettings? settings]) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppL10n.supportedLocales,
        home: HomeScreen(
          db: Future.value(db),
          tools: tools,
          settings: settings,
          now: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  PeriodKind shown(WidgetTester tester) =>
      tester.widget<PeriodChips>(find.byType(PeriodChips)).kind;

  testWidgets('the day at the top follows the scroll', (tester) async {
    await open(tester);
    Finder day(int d) => find.byKey(Key('day-2026-11-$d'));
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pumpAndSettle();
    final under = tester.getBottomLeft(find.byType(ColumnHeader)).dy;
    expect(tester.getTopLeft(day(30)).dy, moreOrLessEquals(under, epsilon: 1));
    // On into the 29th: its title takes that place and the 30th is gone.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -700));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(day(29)).dy, moreOrLessEquals(under, epsilon: 1));
    expect(day(30).hitTestable(), findsNothing);
  });

  testWidgets('the date bar stays; the period buttons leave and return', (
    tester,
  ) async {
    await open(tester);
    final list = find.byType(CustomScrollView);
    final chips = find.byType(PeriodChips).hitTestable();
    final top = tester.getTopLeft(list).dy;
    await tester.drag(list, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(chips, findsNothing);
    final bar = find.byType(PeriodBar);
    expect(bar.hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(bar).dy, moreOrLessEquals(top, epsilon: 1));
    expect(
      tester.getTopLeft(find.byType(ColumnHeader)).dy,
      moreOrLessEquals(tester.getBottomLeft(bar).dy, epsilon: 1),
    );
    await tester.drag(list, const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(chips, findsOneWidget);
    expect(find.byType(PeriodBar).hitTestable(), findsOneWidget);
    // the column names sit under the date bar, not behind it
    expect(
      tester.getTopLeft(find.byType(ColumnHeader)).dy,
      moreOrLessEquals(
        tester.getBottomLeft(find.byType(PeriodBar)).dy,
        epsilon: 1,
      ),
    );
    // and the day he is in is still in sight under them
    final head = tester.getBottomLeft(find.byType(ColumnHeader)).dy;
    final days = find.byWidgetPredicate(
      (w) =>
          w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('day-'),
    );
    expect([
      for (final e in days.evaluate())
        (e.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
    ], contains(moreOrLessEquals(head, epsilon: 1)));
  });

  testWidgets('Monthly unless he chose another', (tester) async {
    await open(tester);
    expect(shown(tester), PeriodKind.month);
  });

  testWidgets('it opens on the saved choice', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'open_on': 'day'});
    final settings = AppSettings()..load();
    await open(tester, settings);
    expect(shown(tester), PeriodKind.day);
  });

  test('the choice is kept', () async {
    await AppSettings().setOpenOn(PeriodKind.all);
    final again = AppSettings();
    await again.load();
    expect(again.openOn, PeriodKind.all);
  });
}
