import 'dart:io';

import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/backup.dart';
import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/repeats.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Repeat entries (spec §3.8).

class Tools extends PhoneTools {
  Tools(this.folder);
  final Directory folder;

  @override
  Future<BillPhotos> billPhotos() async => BillPhotos(folder);
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late Directory root;
  var now = DateTime(2026, 12, 1, 10);

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    now = DateTime(2026, 12, 1, 10);
    root = Directory.systemTemp.createTempSync('repeats');
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  RepeatChoice every(Every e, [int day = 1]) => (every: e, monthDay: day);

  /// An entry dated [at] that repeats.
  Future<int> add(
    DateTime at,
    RepeatChoice? repeat, {
    int account = 1,
    int paise = 800000,
    String words = 'Shop rent',
    bool income = false,
  }) => saveEntry(
    db,
    account: account,
    income: income,
    paise: paise,
    at: at,
    description: words,
    notes: 'n',
    items: const [],
    photos: const [],
    now: now,
    repeat: repeat,
  );

  Future<List<DateTime>> dates() async => [
    for (final e in (await listEntries(db, 1, null)).reversed) e.at,
  ];

  // The dates.

  test('the next day, week and month', () {
    final at = DateTime(2026, 12, 31, 18, 30);
    expect(nextAfter(at, Every.day, 1), DateTime(2027, 1, 1, 18, 30));
    expect(nextAfter(at, Every.week, 1), DateTime(2027, 1, 7, 18, 30));
    expect(nextAfter(at, Every.month, 31), DateTime(2027, 1, 31, 18, 30));
  });

  test('a short month uses its last day, and the 31st comes back', () {
    var at = DateTime(2027, 1, 31, 9);
    final found = <DateTime>[];
    for (var i = 0; i < 4; i++) {
      found.add(at = nextAfter(at, Every.month, 31));
    }
    expect(found, [
      DateTime(2027, 2, 28, 9),
      DateTime(2027, 3, 31, 9),
      DateTime(2027, 4, 30, 9),
      DateTime(2027, 5, 31, 9),
    ]);
  });

  test('a chosen day later in the same month comes first', () {
    final start = DateTime(2026, 12, 1, 9);
    expect(
      firstRepeat(start, every(Every.month, 5), start),
      DateTime(2026, 12, 5, 9),
    );
    expect(
      firstRepeat(start, every(Every.month, 1), start),
      DateTime(2027, 1, 1, 9),
    );
  });

  test('an old date never brings a pile of past entries', () async {
    // Typed today, dated three months ago.
    await add(DateTime(2026, 9, 1, 9), every(Every.month, 1));
    // Today's is the first it may add.
    expect((await listRepeats(db)).single.next, DateTime(2026, 12, 1, 9));
    expect(await runRepeats(db, now), 1);
    expect(await dates(), [DateTime(2026, 9, 1, 9), DateTime(2026, 12, 1, 9)]);
  });

  // Adding what is due.

  test('due entries are added once each, dated the day due', () async {
    await add(DateTime(2026, 12, 1, 21), every(Every.day));
    expect(await runRepeats(db, now), 0);
    // Three days later the app is opened, early in the morning.
    final later = DateTime(2026, 12, 4, 0, 5);
    expect(await runRepeats(db, later), 3);
    expect(await runRepeats(db, later), 0);
    expect(await dates(), [
      for (var d = 1; d <= 4; d++) DateTime(2026, 12, d, 21),
    ]);
    final entries = await listEntries(db, 1, null);
    expect(entries.where((e) => e.repeat != null), hasLength(3));
    // The typed one has no mark; the copies carry everything else.
    expect(entries.last.repeat, isNull);
    expect(entries.first.notes, 'n');
    expect(entries.first.paise, 800000);
    expect(totals(entries).expense, 3200000);
  });

  test('a long time away is caught up in parts, losing nothing', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    final later = DateTime(2028, 6, 1);
    final first = await runRepeats(db, later);
    final second = await runRepeats(db, later);
    expect(first, 400);
    expect(first + second, later.difference(DateTime(2026, 12, 1)).inDays);
    expect(await runRepeats(db, later), 0);
  });

  test('a deleted entry is not added again', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    final later = DateTime(2026, 12, 2, 8);
    await runRepeats(db, later);
    final made = (await listEntries(db, 1, null)).first;
    await binEntries(db, [made.id], later);
    expect(await runRepeats(db, later), 0);
  });

  test('pause adds nothing, and starting again adds no back days', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    final id = (await listRepeats(db)).single.id;
    await setRepeatPaused(db, id, true, now);
    final later = DateTime(2026, 12, 10, 8);
    expect(await runRepeats(db, later), 0);
    await setRepeatPaused(db, id, false, later);
    expect((await listRepeats(db)).single.next, DateTime(2026, 12, 10));
    expect(await runRepeats(db, later), 1);
  });

  test('deleting a repeat keeps what it made', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    await runRepeats(db, DateTime(2026, 12, 3));
    await deleteRepeat(db, (await listRepeats(db)).single.id);
    expect(await listEntries(db, 1, null), hasLength(3));
    expect(await runRepeats(db, DateTime(2026, 12, 9)), 0);
  });

  test('changing a repeat leaves made entries alone', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    await runRepeats(db, DateTime(2026, 12, 2));
    final id = (await listRepeats(db)).single.id;
    await updateRepeat(
      db,
      id,
      income: true,
      paise: 500,
      description: ' New words ',
      notes: '',
      choice: every(Every.week),
      next: DateTime(2026, 11, 1),
      now: DateTime(2026, 12, 2),
    );
    final repeat = (await listRepeats(db)).single;
    expect(repeat.description, 'New words');
    // A date gone by moves on to the first from today: 1 Nov + 5 weeks.
    expect(repeat.next, DateTime(2026, 12, 6));
    expect((await listEntries(db, 1, null)).map((e) => e.paise).toSet(), {
      800000,
    });
  });

  test('a deleted account stops its repeats; restored, they wait', () async {
    final home = await addAccount(db, 'Home');
    await add(DateTime(2026, 12, 1), every(Every.day), account: home);
    await deleteAccount(db, home, now);
    expect(await listRepeats(db), isEmpty);
    expect(await runRepeats(db, DateTime(2026, 12, 9)), 0);
    await restoreFromBin(db, [(await listBin(db)).single.entry.id]);
    expect((await listRepeats(db)).single.paused, isTrue);
    expect(await runRepeats(db, DateTime(2026, 12, 9)), 0);
    // Gone for good, the repeat goes with it.
    await deleteAccount(db, home, now);
    await emptyBin(db);
    expect(await db.query('repeats'), isEmpty);
  });

  test('changing an entry never starts a repeat', () async {
    final id = await add(DateTime(2026, 12, 1), null);
    await saveEntry(
      db,
      id: id,
      account: 1,
      income: true,
      paise: 100,
      at: now,
      description: '',
      notes: '',
      items: const [],
      photos: const [],
      now: now,
      repeat: every(Every.day),
    );
    expect(await listRepeats(db), isEmpty);
  });

  // Backups.

  test('a backup keeps repeats and their marks', () async {
    await add(DateTime(2026, 12, 1), every(Every.day));
    await runRepeats(db, DateTime(2026, 12, 2));
    final photos = BillPhotos(root);
    final path = '${root.path}/b.zip';
    await writeBackup(db, photos, path, now);
    final entries = await db.query('entries');
    final repeats = await db.query('repeats');
    await deleteRepeat(db, repeats.single['id']! as int);
    await restoreBackup(db, photos, path);
    expect(await db.query('entries'), entries);
    expect(await db.query('repeats'), repeats);
    expect((await readBackup(path)).format, 4);
  });

  // The screens.

  Finder key(String k) => find.byKey(Key(k));

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(360, 760),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: const [Locale('en')],
        home: HomeScreen(
          db: Future.value(db),
          tools: Tools(root),
          now: () => now,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String place) async {
    await tap(tester, find.byType(DrawerButton));
    await tap(tester, key('menu-$place'));
  }

  testWidgets('choose Repeat on a new entry; the next one is told', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await tester.enterText(key('amount'), '8000');
    await tap(tester, key('repeat-month'));
    // The entry's own day, until he picks another.
    expect(
      tester.widget<DropdownButton<int>>(key('repeat-month-day')).value,
      1,
    );
    await tap(tester, find.text('Save and continue'));
    expect(find.textContaining('Repeats next on'), findsOneWidget);
    final repeat = (await listRepeats(db)).single;
    expect(repeat.every, Every.month);
    expect(repeat.next, DateTime(2027, 1, 1, 10));
    // The form for the next entry is back on Never.
    expect(key('repeat-month-day'), findsNothing);
    await tester.enterText(key('amount'), '5');
    await tap(tester, find.text('Save and exit'));
    expect(await listRepeats(db), hasLength(1));
    expect(await listEntries(db, 1, null), hasLength(2));
  });

  testWidgets('an old entry has no Repeat choice', (tester) async {
    await add(now, null);
    await open(tester);
    await tap(tester, find.text('Shop rent - n'));
    expect(key('repeat-never'), findsNothing);
  });

  testWidgets('what is due appears on opening, with its mark', (tester) async {
    await add(DateTime(2026, 11, 30, 9), every(Every.day));
    await open(tester);
    expect(await listEntries(db, 1, null), hasLength(2));
    expect(
      find.byWidgetPredicate(
        (w) => w is Icon && w.semanticLabel == 'Repeat entry',
      ),
      findsOneWidget,
    );
  });

  testWidgets('coming back the next day adds the day’s entry', (tester) async {
    await add(now, every(Every.day));
    await open(tester);
    expect(await listEntries(db, 1, null), hasLength(1));
    now = DateTime(2026, 12, 2, 9);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(await listEntries(db, 1, null), hasLength(2));
  });

  testWidgets('the list pauses, edits and deletes after asking', (
    tester,
  ) async {
    await add(now, every(Every.month, 1));
    final id = (await listRepeats(db)).single.id;
    await open(tester);
    await menu(tester, 'repeats');
    expect(find.text('Every month on day 1'), findsOneWidget);
    expect(find.textContaining('Next: Fri, 01 Jan 2027'), findsOneWidget);

    await tap(tester, key('repeat-pause-$id'));
    expect(find.text('Paused'), findsOneWidget);
    await tap(tester, key('repeat-pause-$id'));

    await tap(tester, key('repeat-edit-$id'));
    await tester.enterText(key('repeat-amount'), '9000');
    await tap(tester, key('repeat-week'));
    await tap(tester, key('repeat-save'));
    expect((await listRepeats(db)).single.paise, 900000);
    expect(find.text('Every week'), findsOneWidget);

    await tap(tester, key('repeat-delete-$id'));
    expect(find.textContaining('already made stay'), findsOneWidget);
    await tap(tester, find.text('Keep'));
    expect(await listRepeats(db), hasLength(1));
    await tap(tester, key('repeat-delete-$id'));
    // The dialog's button, not the card's.
    await tap(tester, find.widgetWithText(TextButton, 'Delete').last);
    expect(await listRepeats(db), isEmpty);
    expect(find.textContaining('No repeat entries yet'), findsOneWidget);
    expect(await listEntries(db, 1, null), hasLength(1));
  });

  for (final brightness in Brightness.values) {
    testWidgets('repeat screens, very large text: no overflow ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final long = await addAccount(db, 'A very long account name here ok');
      await add(now, every(Every.month, 31), account: long, paise: 99999999999);
      final id = (await listRepeats(db)).single.id;
      await open(tester, size: const Size(320, 640));
      await menu(tester, 'repeats');
      expect(tester.takeException(), isNull);
      await tap(tester, key('repeat-edit-$id'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.byType(BackButton));
      await tap(tester, key('add-income'));
      await tap(tester, key('repeat-month'));
      expect(tester.takeException(), isNull);
    });
  }
}
