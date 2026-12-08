import 'dart:io';

import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'entry_screen_test.dart' show FakeTools;

/// The entry form: old notes are offered while typing a note, and a new entry
/// can be put into any account.
void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeTools tools;
  final now = DateTime(2026, 11, 30, 18, 56);

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tools = FakeTools(Directory.systemTemp.createTempSync('cashbook_choices'));
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async {
    await db.close();
    try {
      tools.folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a file open.
    }
  });

  Future<void> open(WidgetTester tester) async {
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
        home: HomeScreen(db: Future.value(db), tools: tools, now: () => now),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(Key(name));

  Future<void> write(WidgetTester tester, String box, String text) async {
    await tester.enterText(key(box), text);
    await tester.pumpAndSettle();
  }

  Future<void> oldEntry(String notes, {int account = 1, int at = 0}) =>
      saveEntry(
        db,
        account: account,
        income: false,
        paise: 1000,
        at: DateTime(2026, 11, 20, 9, at),
        description: 'Medical',
        notes: notes,
        items: const [],
        photos: const [],
        now: now,
      );

  group('old notes while typing a note', () {
    testWidgets('typing a few letters offers the notes that hold them', (
      tester,
    ) async {
      await oldEntry('Paid by cheque');
      await oldEntry('Paid in cash', at: 1);
      await oldEntry('Two kilos', at: 2);
      await open(tester);
      await tap(tester, key('add-expense'));
      await write(tester, 'notes', 'paid');
      expect(find.text('Paid by cheque'), findsOneWidget);
      expect(find.text('Paid in cash'), findsOneWidget);
      expect(find.text('Two kilos'), findsNothing);
    });

    testWidgets('tapping one fills the box with it', (tester) async {
      await oldEntry('Paid by cheque');
      await open(tester);
      await tap(tester, key('add-expense'));
      await write(tester, 'notes', 'cheq');
      await tester.tap(find.text('Paid by cheque'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(key('notes')).controller!.text,
        'Paid by cheque',
      );
    });

    testWidgets('nothing is offered before he types, or for the same text', (
      tester,
    ) async {
      await oldEntry('Paid by cheque');
      await open(tester);
      await tap(tester, key('add-expense'));
      await tap(tester, key('notes'));
      expect(find.text('Paid by cheque'), findsNothing);
      await write(tester, 'notes', 'Paid by cheque');
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('a note is offered once, and a deleted entry\'s is not', (
      tester,
    ) async {
      await oldEntry('Rent');
      await oldEntry('Rent', at: 1);
      final gone = await saveEntry(
        db,
        account: 1,
        income: false,
        paise: 500,
        at: DateTime(2026, 11, 21),
        description: 'x',
        notes: 'Rental car',
        items: const [],
        photos: const [],
        now: now,
      );
      await db.update(
        'entries',
        {'deleted_at': now.millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [gone],
      );
      expect(await noteSuggestions(db), ['Rent']);
    });

    testWidgets('a note saved with Save and continue is offered next', (
      tester,
    ) async {
      await open(tester);
      await tap(tester, key('add-expense'));
      await write(tester, 'amount', '50');
      await write(tester, 'notes', 'Courier charges');
      await tap(tester, key('save-continue'));
      await write(tester, 'notes', 'courier');
      expect(find.text('Courier charges'), findsOneWidget);
    });
  });

  group('choosing the account on the form', () {
    Future<int> second() => addAccount(db, 'Shop');

    testWidgets('with one account there is no choice to show', (tester) async {
      await open(tester);
      await tap(tester, key('add-expense'));
      expect(key('account'), findsNothing);
    });

    testWidgets('it starts at the account on screen and saves there', (
      tester,
    ) async {
      await second();
      await open(tester);
      await tap(tester, key('add-expense'));
      expect(key('account'), findsOneWidget);
      await write(tester, 'amount', '70');
      await tap(tester, key('save-exit'));
      expect((await listEntries(db, 1, null)).length, 1);
    });

    testWidgets('another account can be picked: the entry goes there', (
      tester,
    ) async {
      final shop = await second();
      await open(tester);
      await tap(tester, key('add-income'));
      await write(tester, 'amount', '120');
      await tap(tester, key('account'));
      await tap(tester, key('account-$shop'));
      await tap(tester, key('save-exit'));
      expect(await listEntries(db, 1, null), isEmpty);
      final e = (await listEntries(db, shop, null)).single;
      expect((e.income, e.paise), (true, 12000));
      // It is not in the list on screen, so the message says where it went.
      expect(find.text('₹120 saved as income, in Shop'), findsOneWidget);
    });

    testWidgets('Save and continue keeps the account for the next one', (
      tester,
    ) async {
      final shop = await second();
      await open(tester);
      await tap(tester, key('add-expense'));
      await write(tester, 'amount', '10');
      await tap(tester, key('account'));
      await tap(tester, key('account-$shop'));
      await tap(tester, key('save-continue'));
      await write(tester, 'amount', '20');
      await tap(tester, key('save-continue'));
      expect((await listEntries(db, shop, null)).length, 2);
      expect(await listEntries(db, 1, null), isEmpty);
    });

    testWidgets('the list has a search box and Cancel changes nothing', (
      tester,
    ) async {
      await second();
      await addAccount(db, 'Household');
      await open(tester);
      await tap(tester, key('add-expense'));
      await tap(tester, key('account'));
      expect(find.text('Shop'), findsOneWidget);
      expect(find.text('Household'), findsOneWidget);
      await tester.enterText(key('account-search'), 'hou');
      await tester.pumpAndSettle();
      expect(find.text('Shop'), findsNothing);
      expect(find.text('Household'), findsOneWidget);
      await tap(tester, find.text('Cancel'));
      await write(tester, 'amount', '5');
      await tap(tester, key('save-exit'));
      expect((await listEntries(db, 1, null)).length, 1);
    });

    testWidgets('an old entry can be moved to another account', (tester) async {
      final shop = await second();
      await oldEntry('x');
      await open(tester);
      await tap(tester, find.textContaining('Medical'));
      await tap(tester, key('account'));
      await tap(tester, key('account-$shop'));
      await tap(tester, key('save-exit'));
      expect(await listEntries(db, 1, null), isEmpty);
      expect((await listEntries(db, shop, null)).single.notes, 'x');
    });

    testWidgets('moving an entry alone counts as a change when leaving', (
      tester,
    ) async {
      final shop = await second();
      await oldEntry('x');
      await open(tester);
      await tap(tester, find.textContaining('Medical'));
      await tap(tester, key('account'));
      await tap(tester, key('account-$shop'));
      await tap(tester, find.byType(BackButton));
      expect(find.textContaining('Leave without saving?'), findsOneWidget);
    });
  });
}
