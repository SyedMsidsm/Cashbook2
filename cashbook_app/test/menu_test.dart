import 'dart:io';

import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/backup.dart';
import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/data/cash_count.dart';
import 'package:cashbook_app/data/categories.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/import.dart';
import 'package:cashbook_app/data/transfers.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

/// Step 6.5, the ☰ menu (spec §3.7).

class MenuTools extends PhoneTools {
  MenuTools(this.folder);
  final Directory folder;
  Map<String, Object>? page;
  String? shared;

  @override
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${folder.path}/bills'));

  @override
  Future<Directory> shareFolder() async => folder;

  @override
  Future<void> makePdf(Map<String, Object> page, String path) async =>
      this.page = page;

  @override
  Future<void> shareFile(String path) async => shared = path;
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late Directory root;
  late MenuTools tools;
  final now = sampleToday;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('menu');
    tools = MenuTools(root);
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async {
    await db.close();
    root.deleteSync(recursive: true);
  });

  Future<int> add(
    int account,
    int paise, {
    bool income = true,
    String words = '',
    DateTime? at,
    List<String> photos = const [],
  }) => saveEntry(
    db,
    account: account,
    income: income,
    paise: paise,
    at: at ?? now,
    description: words,
    notes: '',
    items: const [],
    photos: photos,
    now: now,
  );

  Future<int> balance(int account) async =>
      (await listAccounts(db)).firstWhere((a) => a.id == account).balancePaise;

  Future<void> move(int from, int to, int paise, {int? id}) => saveTransfer(
    db,
    id: id,
    from: from,
    to: to,
    paise: paise,
    at: now,
    notes: ' cash ',
    outWords: 'Transfer to there',
    inWords: 'Transfer from here',
    now: now,
  );

  // The bin.

  test('a deleted entry restores with its totals back', () async {
    await add(1, 10000);
    final id = await add(1, 2550, income: false);
    await binEntries(db, [id], now);
    expect(await balance(1), 10000);
    expect((await listBin(db)).single.entry.paise, 2550);
    await restoreFromBin(db, [id]);
    expect(await balance(1), 7450);
    expect(await listBin(db), isEmpty);
  });

  test('it stays 30 days, and not a moment longer', () async {
    final id = await add(1, 100, photos: ['a.jpg']);
    await binEntries(db, [id], now);
    final last = now.add(const Duration(days: 30));
    expect(
      await purgeBin(db, last.subtract(const Duration(milliseconds: 1))),
      isEmpty,
    );
    expect(await listBin(db), hasLength(1));
    expect(await purgeBin(db, last), ['a.jpg']);
    expect(await db.query('entries'), isEmpty);
    expect(await db.query('entry_photos'), isEmpty);
  });

  test('deleting again does not restart the 30 days', () async {
    final id = await add(1, 100);
    await binEntries(db, [id], now);
    await binEntries(db, [id], now.add(const Duration(days: 20)));
    expect((await listBin(db)).single.deleted, now);
  });

  test('delete forever and Empty bin never touch live entries', () async {
    final live = await add(1, 100, photos: ['keep.jpg']);
    final gone = await add(1, 200);
    await binEntries(db, [gone], now);
    expect(await deleteForever(db, [live]), isEmpty);
    expect(await emptyBin(db), isEmpty);
    expect((await listEntries(db, 1, null)).single.id, live);
  });

  test('a deleted account comes back with a restored entry', () async {
    final home = await addAccount(db, 'Home');
    final a = await add(home, 100);
    final b = await add(home, 200);
    await deleteAccount(db, home, now);
    expect(await listAccounts(db), hasLength(1));
    await restoreFromBin(db, [a]);
    expect(await listAccounts(db), hasLength(2));
    expect(await balance(home), 100);
    expect((await listBin(db)).single.entry.id, b);
  });

  test('a deleted account goes once nothing of it is left', () async {
    final home = await addAccount(db, 'Home');
    await add(home, 100);
    await deleteAccount(db, home, now);
    expect(await db.query('accounts'), hasLength(2));
    await emptyBin(db);
    expect(await db.query('accounts'), hasLength(1));
  });

  test('a deleted account is not counted as the other account', () async {
    final home = await addAccount(db, 'Home');
    await add(home, 100);
    await deleteAccount(db, home, now);
    expect(await deleteAccount(db, 1, now), isFalse);
  });

  test('what is in the bin does not count as already here on import', () async {
    final id = await add(1, 100, words: 'Milk');
    await binEntries(db, [id], now);
    final row = ImportRow(2)
      ..day = now
      ..hour = now.hour
      ..minute = now.minute
      ..income = true
      ..paise = 100
      ..description = 'Milk';
    final rows = [row];
    expect(await importRows(db, 1, rows, now), 1);
    expect(await balance(1), 100);
  });

  // Transfers.

  test('a transfer moves the same amount out of one into the other', () async {
    final home = await addAccount(db, 'Home');
    await move(1, home, 50000);
    expect(await balance(1), -50000);
    expect(await balance(home), 50000);
    final out = (await listEntries(db, 1, null)).single;
    final into = (await listEntries(db, home, null)).single;
    expect(
      (out.income, out.description, out.notes, into.income, into.description),
      (false, 'Transfer to there', 'cash', true, 'Transfer from here'),
    );
    expect(out.transfer, isNotNull);
    expect(into.transfer, out.transfer);
    // Its words are the app's own, not a name to suggest.
    expect(
      await descriptionSuggestions(db, false),
      isNot(contains('Transfer to there')),
    );
  });

  test('changing a transfer changes both, also the accounts', () async {
    final home = await addAccount(db, 'Home');
    final brother = await addAccount(db, 'Brother');
    await move(1, home, 100);
    final link = (await listEntries(db, 1, null)).single.transfer!;
    await move(home, brother, 700, id: link);
    expect(
      [await balance(1), await balance(home), await balance(brother)],
      [0, -700, 700],
    );
    final read = (await loadTransfer(db, link))!;
    expect((read.from, read.to, read.paise), (home, brother, 700));
  });

  test('deleting or restoring one half does both', () async {
    final home = await addAccount(db, 'Home');
    await move(1, home, 100);
    final half = (await listEntries(db, home, null)).single.id;
    await binEntries(db, [half], now);
    expect([await balance(1), await balance(home)], [0, 0]);
    expect(await listBin(db), hasLength(2));
    await restoreFromBin(db, [half]);
    expect([await balance(1), await balance(home)], [-100, 100]);
    await binEntries(db, [half], now);
    await deleteForever(db, [half]);
    expect(await db.query('entries'), isEmpty);
  });

  test('a transfer needs two accounts and an amount', () async {
    expect(() => move(1, 1, 100), throwsArgumentError);
    final home = await addAccount(db, 'Home');
    expect(() => move(1, home, 0), throwsArgumentError);
    await expectLater(move(1, 99, 100), throwsA(anything));
    expect(await db.query('entries'), isEmpty);
  });

  test('deleting one account leaves the other its half', () async {
    final home = await addAccount(db, 'Home');
    await move(1, home, 100);
    await deleteAccount(db, home, now);
    final kept = (await listEntries(db, 1, null)).single;
    expect(kept.transfer, isNull);
    expect(await balance(1), -100);
    // Nor does deleting it for good reach into the other account.
    await emptyBin(db);
    expect(await balance(1), -100);
  });

  // Cash Calculator.

  test('the counts are added up in whole paise and remembered', () async {
    await saveCount(db, 500, 3);
    await saveCount(db, 1, 7);
    await saveCount(db, 20, 2);
    await saveCount(db, 20, 0);
    final counts = await readCounts(db);
    expect(counts, {500: 3, 1: 7});
    expect(cashTotal(counts), 150700);
    await clearCounts(db);
    expect(await readCounts(db), isEmpty);
  });

  // Account Summary.

  test('summary: each account’s own totals for the period', () async {
    await addSampleEntries(db);
    final november = await accountSummary(db, (
      DateTime(2026, 11),
      DateTime(2026, 12),
    ));
    expect(
      [for (final a in november) (a.name, a.income, a.expense)],
      [('Cashbook', 607000, 32550), ('Other book', 999999, 0)],
    );
    final empty = await accountSummary(db, (DateTime(2020), DateTime(2021)));
    expect(empty, hasLength(2));
    expect(empty.every((a) => a.income == 0 && a.expense == 0), isTrue);
  });

  // Updating from the version on the phone now, and backups.

  /// The tables of version 1, as the installed app made them.
  Future<Database> versionOne(String path) =>
      databaseFactoryFfiNoIsolate.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            for (final sql in [
              'CREATE TABLE accounts (id INTEGER PRIMARY KEY AUTOINCREMENT, '
                  'name TEXT NOT NULL, sort_order INTEGER NOT NULL, '
                  'created INTEGER NOT NULL)',
              'CREATE TABLE entries (id INTEGER PRIMARY KEY AUTOINCREMENT, '
                  'account_id INTEGER NOT NULL REFERENCES accounts(id) '
                  'ON DELETE CASCADE, type TEXT NOT NULL, '
                  'amount_paise INTEGER NOT NULL, at INTEGER NOT NULL, '
                  "description TEXT NOT NULL DEFAULT '', "
                  "notes TEXT NOT NULL DEFAULT '', "
                  'created INTEGER NOT NULL, changed INTEGER NOT NULL)',
              'CREATE TABLE entry_items (id INTEGER PRIMARY KEY '
                  'AUTOINCREMENT, entry_id INTEGER NOT NULL REFERENCES '
                  'entries(id) ON DELETE CASCADE, name TEXT NOT NULL, '
                  'amount_paise INTEGER NOT NULL)',
              'CREATE TABLE entry_photos (id INTEGER PRIMARY KEY '
                  'AUTOINCREMENT, entry_id INTEGER NOT NULL REFERENCES '
                  'entries(id) ON DELETE CASCADE, file_path TEXT NOT NULL)',
              'CREATE TABLE categories (id INTEGER PRIMARY KEY '
                  'AUTOINCREMENT, type TEXT NOT NULL, name TEXT NOT NULL, '
                  'sort_order INTEGER NOT NULL, UNIQUE (type, name))',
              'CREATE TABLE search_history (text TEXT NOT NULL, '
                  'last_used INTEGER NOT NULL)',
              "INSERT INTO accounts VALUES (1, 'Cashbook', 0, 0)",
              "INSERT INTO categories VALUES (1, 'out', 'Groceries', 0)",
            ]) {
              await db.execute(sql);
            }
            for (final (type, words) in [
              ('out', 'groceries'),
              ('out', 'Milk'),
              ('in', 'Salary'),
              ('out', ''),
            ]) {
              await db.insert('entries', {
                'account_id': 1,
                'type': type,
                'amount_paise': 100,
                'at': 5,
                'description': words,
                'created': 0,
                'changed': 0,
              });
            }
          },
        ),
      );

  test('updating keeps every entry and keeps old names suggested', () async {
    final path = '${root.path}/old.db';
    await (await versionOne(path)).close();
    final updated = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(updated.close);
    expect(await updated.getVersion(), 4);
    expect(await listEntries(updated, 1, null), hasLength(4));
    expect((await listAccounts(updated)).single.balancePaise, -200);
    expect(await descriptionSuggestions(updated, false), ['Groceries', 'Milk']);
    expect(await descriptionSuggestions(updated, true), ['Salary']);
    expect(await readCounts(updated), isEmpty);
  });

  /// The columns of each table, to compare two databases.
  Future<Map<String, Set<Object?>>> shape(Database db) async => {
    for (final t in await db.query(
      'sqlite_master',
      where: "type = 'table' AND name NOT LIKE 'sqlite_%'",
    ))
      t['name']! as String: {
        for (final c in await db.rawQuery('PRAGMA table_info(${t['name']})'))
          c['name'],
      },
  };

  test('an updated phone and a new one have the same tables', () async {
    final path = '${root.path}/old.db';
    await (await versionOne(path)).close();
    final updated = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: path,
    );
    addTearDown(updated.close);
    expect(await shape(updated), await shape(db));
  });

  test('a backup keeps the bin, transfers and cash counts', () async {
    final home = await addAccount(db, 'Home');
    await move(1, home, 100);
    final gone = await add(1, 5);
    await binEntries(db, [gone], now);
    await saveCount(db, 100, 4);
    final photos = await tools.billPhotos();
    final path = '${root.path}/b.zip';
    await writeBackup(db, photos, path, now);
    final entries = await db.query('entries');
    await emptyBin(db);
    await clearCounts(db);
    await restoreBackup(db, photos, path);
    expect(await db.query('entries'), entries);
    expect(await readCounts(db), {100: 4});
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
        home: HomeScreen(db: Future.value(db), tools: tools, now: () => now),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String place) async {
    await tap(tester, find.byType(DrawerButton));
    await tap(tester, key('menu-$place'));
  }

  String shown(WidgetTester tester, String k) =>
      tester.widget<Text>(key(k)).data!;

  testWidgets('the menu has the places in the spec’s order', (tester) async {
    await open(tester);
    await tap(tester, find.byType(DrawerButton));
    final names = [
      'Accounts',
      'Account Summary',
      'Calendar',
      'Transfer',
      'Repeat entries',
      'Transaction names',
      'Cash Calculator',
      'Deleted Transactions',
      'Backup and Restore',
      'Settings',
      'About',
    ];
    final tops = [
      for (final n in names)
        tester
            .getTopLeft(
              find.descendant(of: find.byType(Drawer), matching: find.text(n)),
            )
            .dy,
    ];
    expect(tops, [...tops]..sort());
  });

  testWidgets('the Transfer screen saves, changes after asking, and deletes', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await open(tester);
    await menu(tester, 'transfer');
    await tester.enterText(key('transfer-amount'), '250');
    await tap(tester, key('transfer-save'));
    expect(find.text('Choose the other account first'), findsOneWidget);

    await tap(tester, key('transfer-to'));
    // From is not offered as To.
    expect(find.text('Cashbook'), findsOneWidget);
    await tap(tester, find.text('Home').last);
    await tap(tester, key('transfer-save'));
    expect(find.text('₹250 transferred'), findsOneWidget);
    expect([await balance(1), await balance(home)], [-25000, 25000]);
    expect(shown(tester, 'total-balance'), '−₹250');

    // A tap on it opens the transfer, not the ordinary entry screen.
    await tap(tester, find.text('Transfer to Home'));
    await tester.enterText(key('transfer-amount'), '300');
    await tap(tester, key('transfer-save'));
    expect(find.textContaining('both accounts'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(await balance(home), 25000);
    await tap(tester, key('transfer-save'));
    await tap(tester, find.widgetWithText(TextButton, 'Save'));
    expect([await balance(1), await balance(home)], [-30000, 30000]);

    await tap(tester, find.text('Transfer to Home'));
    await tap(tester, find.byType(PopupMenuButton<void>));
    await tap(tester, find.text('Delete this transfer'));
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect([await balance(1), await balance(home)], [0, 0]);
    expect(await listBin(db), hasLength(2));
  });

  testWidgets('bug: the chosen account’s name is not cut off', (tester) async {
    await addAccount(db, 'Home');
    await open(tester);
    await menu(tester, 'transfer');
    final name = find.descendant(
      of: key('transfer-from'),
      matching: find.text('Cashbook'),
    );
    // It gets all the height its letters need.
    final words = tester.renderObject<RenderBox>(name);
    expect(
      words.size.height,
      greaterThanOrEqualTo(words.getMaxIntrinsicHeight(words.size.width)),
    );
  });

  testWidgets('Transfer with one account only says what to do', (tester) async {
    await open(tester);
    await menu(tester, 'transfer');
    expect(find.textContaining('needs two accounts'), findsOneWidget);
    expect(key('transfer-save'), findsNothing);
  });

  testWidgets('selecting a transfer warns about its other half', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await move(1, home, 100);
    await open(tester);
    await tester.longPress(find.text('Transfer to there - cash'));
    await tester.pumpAndSettle();
    await tap(tester, key('delete-selected'));
    expect(find.textContaining('other account is deleted too'), findsOneWidget);
    await tap(tester, find.widgetWithText(TextButton, 'Delete'));
    expect(await balance(home), 0);
  });

  testWidgets('Cash Calculator: totals, remembers, uses and clears', (
    tester,
  ) async {
    await open(tester);
    await menu(tester, 'cash');
    TextButton clear() => tester.widget<TextButton>(key('clear-counts'));
    expect(clear().onPressed, isNull);
    expect(tester.widget<FilledButton>(key('use-income')).onPressed, isNull);
    await tester.enterText(key('count-500'), '3');
    await tester.enterText(key('count-2'), '4a');
    await tester.pumpAndSettle();
    // Bug: "Clear" was blue on the blue top bar.
    final ink = DefaultTextStyle.of(
      tester.element(
        find.descendant(of: key('clear-counts'), matching: find.text('Clear')),
      ),
    ).style.color;
    expect(ink, Colors.white);
    expect(shown(tester, 'cash-total'), '₹1,508');
    expect(shown(tester, 'line-500'), '₹1,500');

    await tap(tester, find.byType(BackButton));
    await menu(tester, 'cash');
    expect(shown(tester, 'cash-total'), '₹1,508');

    await tap(tester, key('use-expense'));
    expect(tester.widget<TextField>(key('amount')).controller!.text, '1508');
    await tap(tester, key('save-exit'));
    expect(await balance(1), -150800);
    // The counts stay until Clear.
    expect(shown(tester, 'cash-total'), '₹1,508');
    await tap(tester, key('clear-counts'));
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Clear'),
      ),
    );
    expect(shown(tester, 'cash-total'), '₹0');
    expect(await readCounts(db), isEmpty);
    await tap(tester, find.byType(BackButton));
    expect(shown(tester, 'total-balance'), '−₹1,508');
  });

  testWidgets('Deleted Transactions: restore, delete forever, empty', (
    tester,
  ) async {
    final a = await add(1, 10000, words: 'Rent');
    final b = await add(1, 200, income: false, words: 'Tea');
    final c = await add(1, 300, words: 'Gift');
    await binEntries(db, [a, b, c], now);
    await open(tester);
    expect(shown(tester, 'total-balance'), '₹0');
    await menu(tester, 'bin');
    expect(find.text('Account: Cashbook'), findsNWidgets(3));

    await tap(
      tester,
      find.descendant(of: key('binned-$a'), matching: find.text('Restore')),
    );
    expect(key('binned-$a'), findsNothing);

    final forever = find.descendant(
      of: key('binned-$b'),
      matching: find.text('Delete forever'),
    );
    await tap(tester, forever);
    await tap(tester, find.text('Keep'));
    expect(await listBin(db), hasLength(2));
    await tap(tester, forever);
    await tap(
      tester,
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Delete forever'),
      ),
    );
    expect(await listBin(db), hasLength(1));

    await tap(tester, key('empty-bin'));
    await tap(tester, find.text('Keep'));
    expect(await listBin(db), hasLength(1));
    await tap(tester, key('empty-bin'));
    await tap(tester, find.widgetWithText(TextButton, 'Empty bin'));
    expect(find.text('Nothing has been deleted'), findsOneWidget);

    await tap(tester, find.byType(BackButton));
    expect(shown(tester, 'total-balance'), '₹100');
  });

  testWidgets('opening the app erases what is over 30 days old', (
    tester,
  ) async {
    final old = await add(1, 100);
    final newer = await add(1, 200);
    await binEntries(db, [old], now.subtract(const Duration(days: 31)));
    await binEntries(db, [newer], now.subtract(const Duration(days: 29)));
    await open(tester);
    expect((await listBin(db)).single.entry.id, newer);
  });

  testWidgets('Account Summary: figures, PDF, and a tap opens the account', (
    tester,
  ) async {
    await addSampleEntries(db);
    await open(tester);
    await menu(tester, 'summary');
    expect(find.text('₹6,070'), findsOneWidget);
    expect(find.text('₹9,999.99'), findsNWidgets(2));
    await tap(tester, key('period-year'));
    await tap(tester, find.byTooltip('PDF export'));
    expect(tools.page!['rows'], [
      ['Cashbook', '₹6,070', '₹339.50', '₹5,730.50'],
      ['Other book', '₹9,999.99', '₹0', '₹9,999.99'],
    ]);
    // No grand total.
    expect(tools.page!['totals'], isEmpty);
    expect(tools.shared, endsWith('.pdf'));

    final other = (await listAccounts(db)).last.id;
    await tap(tester, key('summary-$other'));
    expect(find.text('Other book'), findsOneWidget);
    // In the period chosen there.
    expect(shown(tester, 'period-label'), '01-Jan-2026 -> 31-Dec-2026');
  });

  testWidgets('a name added in Transaction names is suggested', (tester) async {
    await open(tester);
    await menu(tester, 'names');
    await tap(tester, find.text('New name'));
    await tester.enterText(find.byType(TextFormField), 'Zakat');
    await tester.pump();
    await tap(tester, find.text('Save'));
    expect((await listCategories(db, true)).last.name, 'Zakat');
    await tap(tester, find.byType(BackButton));
    await tap(tester, key('add-income'));
    await tester.enterText(key('description'), 'zak');
    await tester.pumpAndSettle();
    expect(find.text('Zakat'), findsOneWidget);
  });

  // Calendar. Today is 29 November 2026; that month starts on a Sunday.

  testWidgets('Calendar: each day’s money, and the month’s totals', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await add(1, 50000, at: DateTime(2026, 11, 3));
    await add(1, 100, at: DateTime(2026, 11, 3, 23, 59));
    await add(1, 12050, income: false, at: DateTime(2026, 11, 3, 12));
    await binEntries(db, [await add(1, 999, at: DateTime(2026, 11, 3))], now);
    await add(1, 700, at: DateTime(2026, 11, 30, 23, 59));
    await add(1, 800, at: DateTime(2026, 12, 1));
    await add(1, 900, at: DateTime(2026, 10, 31, 23, 59));
    await add(home, 4242, at: DateTime(2026, 11, 3));
    await move(1, home, 2000); // today, the 29th
    await open(tester);
    await menu(tester, 'calendar');

    expect(shown(tester, 'period-label'), '01-Nov-2026 -> 30-Nov-2026');
    expect(shown(tester, 'day-in-3'), '₹501');
    expect(shown(tester, 'day-out-3'), '₹120.50');
    expect(shown(tester, 'day-out-29'), '₹20');
    expect(shown(tester, 'day-in-30'), '₹7');
    // A day with no entries, and a side with none, stay blank.
    expect(key('day-in-4'), findsNothing);
    expect(key('day-out-30'), findsNothing);
    expect(shown(tester, 'total-income'), '₹508');
    expect(shown(tester, 'total-expense'), '₹140.50');
    expect(shown(tester, 'total-balance'), '₹367.50');
    expect(key('add-income'), findsNothing);

    double left(Finder f) => tester.getCenter(f).dx;
    expect(left(key('day-1')), moreOrLessEquals(left(find.text('Sun'))));
    expect(left(key('day-7')), moreOrLessEquals(left(find.text('Sat'))));

    await tap(tester, find.byTooltip('Later'));
    expect(shown(tester, 'period-label'), '01-Dec-2026 -> 31-Dec-2026');
    expect(left(key('day-1')), moreOrLessEquals(left(find.text('Tue'))));
    expect(shown(tester, 'day-in-1'), '₹8');
    expect(key('day-31'), findsOneWidget);
    expect(shown(tester, 'total-balance'), '₹8');
  });

  testWidgets('Calendar: a tap on a day opens it on the main screen', (
    tester,
  ) async {
    await add(1, 50000, words: 'Old sale', at: DateTime(2026, 11, 3));
    await open(tester);
    await menu(tester, 'calendar');
    await tap(tester, key('day-3'));
    expect(find.text('Calendar'), findsNothing);
    expect(shown(tester, 'period-label'), '03-Nov-2026 -> 03-Nov-2026');
    expect(find.text('Old sale'), findsOneWidget);
  });

  testWidgets('Calendar: ⋮ Accounts changes whose month it is', (tester) async {
    final home = await addAccount(db, 'Home');
    await add(home, 4200, words: 'Milk', at: DateTime(2026, 11, 3));
    await open(tester);
    Future<void> pickHome() async {
      await menu(tester, 'calendar');
      await tap(tester, key('calendar-more'));
      await tap(tester, find.text('Accounts'));
      await tap(tester, find.text('Home'));
      expect(shown(tester, 'calendar-account'), 'Home');
      expect(shown(tester, 'day-in-3'), '₹42');
    }

    // Only looking: Back leaves the main screen's account as it was.
    await pickHome();
    await tap(tester, find.byType(BackButton));
    expect(find.text('Milk'), findsNothing);
    // A tap on a day takes that account with it.
    await pickHome();
    await tap(tester, key('day-3'));
    expect(find.text('Milk'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('menu screens, very large text: no overflow ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final long = await addAccount(db, 'A very long account name here ok');
      await add(long, 99999999999);
      await move(long, 1, 99999999999);
      await binEntries(db, [await add(long, 99999999999)], now);
      for (final v in noteValues) {
        await saveCount(db, v, mostNotes);
      }
      await open(tester, size: const Size(320, 640));
      for (final place in [
        'summary',
        'calendar',
        'transfer',
        'repeats',
        'names',
        'cash',
        'bin',
        'backup',
        'settings',
      ]) {
        await menu(tester, place);
        expect(tester.takeException(), isNull, reason: place);
        if (place == 'transfer' || place == 'cash') {
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$place keyboard');
          tester.view.viewInsets = FakeViewPadding.zero;
          await tester.pumpAndSettle();
        }
        await tap(tester, find.byType(BackButton));
      }
    });
  }
}
