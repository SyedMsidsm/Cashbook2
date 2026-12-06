import 'dart:io';

import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/app.dart';
import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/drive_snapshot.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/features/lock/lock_controller.dart';
import 'package:cashbook_app/features/lock/lock_services.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

class Tools extends PhoneTools {
  Tools(this.root);
  final Directory root;
  final languages = <String>[];

  @override
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${root.path}/bills'));

  @override
  Future<String> snapshotPath() async => '${root.path}/backup/latest.zip';

  @override
  Future<String?> listen(String language) async {
    languages.add(language);
    return 'words';
  }
}

class Finger extends Biometrics {
  bool good = false;

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async => good;
}

void main() {
  sqfliteFfiInit();
  late Directory root;
  late Tools tools;
  late Database db;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('cashbook_more');
    tools = Tools(root);
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    await addSampleEntries(db);
  });
  tearDown(() async {
    await db.close();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a file a moment longer.
    }
  });

  Finder key(String name) => find.byKey(Key(name));

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Future<List<Entry>> all() => listEntries(db, 1, null);
  Future<int> idOf(String details) async =>
      (await all()).firstWhere((e) => entryDetails(e) == details).id;

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(400, 900),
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
        supportedLocales: AppL10n.supportedLocales,
        home: HomeScreen(
          db: Future.value(db),
          tools: tools,
          now: () => sampleToday,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  final deleteButton = find.byKey(const Key('delete-selected'));
  bool canDelete(WidgetTester tester) =>
      tester.widget<FilledButton>(deleteButton).onPressed != null;

  // Deleting several or all entries.

  test('deleting several moves only those to the bin', () async {
    final salary = await idOf('Salary');
    final rent = await idOf('Home rent - November');
    await db.insert('entry_photos', {'entry_id': salary, 'file_path': 'a.jpg'});
    await db.insert('entry_items', {
      'entry_id': rent,
      'name': 'x',
      'amount_paise': 1,
    });
    final before = (await all()).length;
    await binEntries(db, [salary, rent], sampleToday);
    expect(await all(), hasLength(before - 2));
    expect(await listBin(db), hasLength(2));
    // What belongs to them waits with them.
    expect(await db.query('entry_photos'), hasLength(1));
    expect(await db.query('entry_items'), hasLength(1));
  });

  testWidgets('press and hold starts selecting; taps tick and untick', (
    tester,
  ) async {
    await open(tester);
    final salary = await idOf('Salary');
    final medical = await idOf('Medical');
    await tester.longPress(key('entry-$salary'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);
    // No new entries by accident while selecting.
    expect(key('add-income'), findsNothing);
    await tap(tester, key('entry-$medical'));
    expect(find.text('2 selected'), findsOneWidget);
    await tap(tester, key('entry-$medical'));
    await tap(tester, key('entry-$salary'));
    expect(find.text('0 selected'), findsOneWidget);
    expect(canDelete(tester), isFalse);
    await tap(tester, find.byTooltip('Stop selecting'));
    expect(key('add-income'), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsNothing);
  });

  testWidgets('bug: ticking does not squeeze or move the amounts', (
    tester,
  ) async {
    await open(tester);
    Rect amount() => tester.getRect(find.text('₹25.50'));
    final before = amount();
    await tester.longPress(key('entry-${await idOf('Salary')}'));
    await tester.pumpAndSettle();
    expect(amount().width, moreOrLessEquals(before.width));
    expect(amount().right, moreOrLessEquals(before.right));
  });

  testWidgets('delete asks with the count; Keep keeps, Delete deletes', (
    tester,
  ) async {
    final store = await tools.billPhotos();
    final shot = File('${root.path}/s.jpg')..writeAsBytesSync([1]);
    final photo = store.add(shot.path);
    final salary = await idOf('Salary');
    await db.insert('entry_photos', {'entry_id': salary, 'file_path': photo});
    final before = (await all()).length;

    await open(tester);
    await tester.longPress(key('entry-$salary'));
    await tester.pumpAndSettle();
    await tap(tester, key('entry-${await idOf('Medical')}'));
    await tap(tester, deleteButton);
    expect(find.textContaining('Delete 2 entries?'), findsOneWidget);
    await tap(tester, find.text('Keep'));
    expect(await all(), hasLength(before));
    expect(find.text('2 selected'), findsOneWidget);
    await tap(tester, deleteButton);
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(await all(), hasLength(before - 2));
    // The bill photo waits in the bin with its entry.
    expect(store.file(photo).existsSync(), isTrue);
    expect(find.text('2 entries deleted'), findsOneWidget);
    expect(key('add-income'), findsOneWidget);
    // November's totals without the ₹1,000 salary and ₹300 medicine.
    expect(tester.widget<Text>(key('total-income')).data, '₹5,070');
    expect(tester.widget<Text>(key('total-expense')).data, '₹25.50');
  });

  testWidgets('Select all takes everything on screen, and nothing else', (
    tester,
  ) async {
    await open(tester);
    final everything = (await all()).length;
    final november = (await listEntries(db, 1, (
      DateTime(2026, 11),
      DateTime(2026, 12),
    ))).length;
    await tap(tester, key('more'));
    await tap(tester, find.text('Select entries'));
    expect(find.text('0 selected'), findsOneWidget);
    await tap(tester, key('select-all'));
    expect(find.text('$november selected'), findsOneWidget);
    await tap(tester, find.text('Select none'));
    expect(find.text('0 selected'), findsOneWidget);
    await tap(tester, key('select-all'));
    await tap(tester, deleteButton);
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(await all(), hasLength(everything - november));
    // The other account is untouched.
    expect(await listEntries(db, 2, null), hasLength(1));
  });

  testWidgets('on All, Select all deletes the whole account', (tester) async {
    await open(tester);
    await tap(tester, key('period-all'));
    await tap(tester, key('more'));
    await tap(tester, find.text('Select entries'));
    await tap(tester, key('select-all'));
    await tap(tester, deleteButton);
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(await all(), isEmpty);
    expect(find.text('No entries in this period'), findsOneWidget);
    // With nothing left there is nothing to select.
    await tap(tester, key('more'));
    await tap(tester, find.text('Select entries'));
    expect(find.textContaining('selected'), findsNothing);
  });

  testWidgets('changing the period clears the ticks', (tester) async {
    await open(tester);
    await tester.longPress(key('entry-${await idOf('Salary')}'));
    await tester.pumpAndSettle();
    await tap(tester, key('period-all'));
    expect(find.text('0 selected'), findsOneWidget);
    expect(canDelete(tester), isFalse);
  });

  testWidgets('a search never lets hidden ticked entries be deleted', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('Search entries'));
    await tester.enterText(find.byType(TextField), 'medical');
    await tester.pumpAndSettle();
    await tester.longPress(key('entry-${await idOf('Medical')}'));
    await tester.pumpAndSettle();
    // The one match is all that is on screen.
    expect(find.text('1 selected'), findsOneWidget);
    expect(find.text('Select none'), findsOneWidget);
    final before = (await all()).length;
    await tap(tester, deleteButton);
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(await all(), hasLength(before - 1));
  });

  testWidgets('the phone’s Back stops selecting first', (tester) async {
    await open(tester);
    await tester.longPress(key('entry-${await idOf('Salary')}'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsNothing);
    expect(key('add-income'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('selecting, very large text: no overflow ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await open(tester, size: const Size(320, 640));
      await tap(tester, key('more'));
      await tap(tester, find.byType(PopupMenuItem<void>).at(1));
      expect(tester.takeException(), isNull);
      await tap(tester, key('select-all'));
      await tap(tester, deleteButton);
      expect(tester.takeException(), isNull);
    });
  }

  // The keyboard and the search.

  testWidgets('typing a search hides the bottom bar to show the results', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('Search entries'));
    expect(key('add-income'), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(key('add-income'), findsNothing);
    expect(key('total-balance'), findsNothing);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    expect(key('total-balance'), findsOneWidget);
    // A keyboard without a search leaves the bar alone.
    await tap(tester, find.byTooltip('Search entries'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 350);
    await tester.pumpAndSettle();
    expect(key('add-income'), findsOneWidget);
  });

  // Voice typing in Urdu.

  testWidgets('the microphone listens in the language chosen in Settings', (
    tester,
  ) async {
    await open(tester);
    Future<void> speak() async {
      await tap(tester, key('add-expense'));
      await tap(tester, find.byTooltip('Speak the notes'));
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Leave'));
    }

    await speak();
    await tap(tester, find.byType(DrawerButton));
    await tap(tester, key('menu-settings'));
    await tap(tester, key('choice-VoiceLanguage.urdu'));
    await tap(tester, find.byType(BackButton));
    await speak();
    expect(tools.languages, ['en-IN', 'ur-IN']);
    expect(await const FlutterSecureStorage().read(key: 'voice'), 'urdu');
  });

  // Waiting after wrong PINs.

  group('wrong PINs', () {
    const pins = PinStore();
    final start = DateTime(2026, 12, 1, 10);

    Future<void> wrong(int times, DateTime at) async {
      for (var i = 0; i < times; i++) {
        expect(await pins.attempt('0000', at), isFalse);
      }
    }

    test('five wrong in a row mean a wait, each time longer', () async {
      await pins.setPin('2580');
      await wrong(4, start);
      expect(await pins.waitLeft(start), Duration.zero);
      await wrong(1, start);
      expect(await pins.waitLeft(start), const Duration(seconds: 30));
      // While waiting even the right PIN is refused, and nothing is counted.
      expect(await pins.attempt('2580', start), isFalse);
      var now = start;
      for (final next in const [
        Duration(minutes: 1),
        Duration(minutes: 5),
        Duration(minutes: 5),
      ]) {
        now = now.add(const Duration(minutes: 10));
        await wrong(4, now);
        expect(await pins.waitLeft(now), Duration.zero);
        await wrong(1, now);
        expect(await pins.waitLeft(now), next);
      }
      now = now.add(const Duration(minutes: 5));
      expect(await pins.attempt('2580', now), isTrue);
      // The count starts again after the right PIN.
      await wrong(4, now);
      expect(await pins.waitLeft(now), Duration.zero);
    });

    test(
      'a clock moved back cannot make the wait longer than 5 minutes',
      () async {
        await pins.setPin('2580');
        await wrong(5, start);
        final earlier = start.subtract(const Duration(days: 400));
        expect(await pins.waitLeft(earlier), const Duration(minutes: 5));
        expect(
          await pins.waitLeft(earlier.add(const Duration(minutes: 5))),
          Duration.zero,
        );
      },
    );

    testWidgets('the lock screen counts down, also after a restart', (
      tester,
    ) async {
      await pins.setPin('2580');
      var now = start;
      final finger = Finger();
      Future<void> launch() async {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          CashBookApp(
            db: Future.value(db),
            tools: tools,
            biometrics: finger,
            lock: LockController(now: () => now),
            now: () => now,
          ),
        );
        await tester.pump();
        await tester.tap(find.byKey(const Key('intro')));
        await tester.pumpAndSettle();
      }

      Future<void> type(String pin) async {
        for (final d in pin.split('')) {
          await tester.tap(key('pin-$d'));
          await tester.pump();
        }
        await tester.pump(const Duration(milliseconds: 100));
      }

      Future<void> seconds(int count) async {
        for (var i = 0; i < count; i++) {
          now = now.add(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pump();
      }

      await launch();
      for (var i = 0; i < 5; i++) {
        await type('0000');
      }
      expect(
        find.text('Too many wrong tries. Wait 30 seconds.'),
        findsOneWidget,
      );
      await type('2580'); // the keys do nothing yet
      expect(key('dot-on-0'), findsNothing);
      await seconds(10);
      expect(
        find.text('Too many wrong tries. Wait 20 seconds.'),
        findsOneWidget,
      );
      await launch();
      expect(find.textContaining('Wait 20 seconds'), findsOneWidget);
      await seconds(20);
      expect(find.textContaining('Too many'), findsNothing);
      await type('2580');
      await tester.pumpAndSettle();
      expect(key('add-income'), findsOneWidget);
    });

    testWidgets('the fingerprint still opens it during a wait', (tester) async {
      await pins.setPin('2580');
      await wrong(5, start);
      final finger = Finger();
      await tester.pumpWidget(
        CashBookApp(
          db: Future.value(db),
          tools: tools,
          biometrics: finger,
          lock: LockController(now: () => start),
          now: () => start,
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('intro')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Too many'), findsOneWidget);
      finger.good = true;
      await tester.tap(key('pin-fingerprint'));
      await tester.pumpAndSettle();
      expect(key('add-income'), findsOneWidget);
      expect(await pins.waitLeft(start), Duration.zero);
    });
  });

  // Telling the night job whether anything changed.

  test('the mark beside the night’s copy follows what it holds', () async {
    final path = await refreshSnapshot(db, tools, DateTime(2026, 1, 1));
    final mark = File('$path.sig');
    final first = mark.readAsStringSync();
    // A forced new copy of the same cash book has the same mark.
    await refreshSnapshot(db, tools, DateTime(2026, 1, 2), always: true);
    expect(mark.readAsStringSync(), first);
    await db.update('entries', {'notes': 'changed'}, where: 'id = 1');
    await refreshSnapshot(db, tools, DateTime(2026, 1, 3));
    expect(mark.readAsStringSync(), isNot(first));
    // A mark that is missing, as before this version, comes back.
    mark.deleteSync();
    await refreshSnapshot(db, tools, DateTime(2026, 1, 4));
    expect(mark.existsSync(), isTrue);
    await dropSnapshot(tools);
    expect(mark.existsSync(), isFalse);
    expect(File(path).existsSync(), isFalse);
  });
}
