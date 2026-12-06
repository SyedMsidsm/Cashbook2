import 'dart:convert';
import 'dart:io';

import 'package:cashbook_app/app.dart';
import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/core/widget_link.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/transfers.dart';
import 'package:cashbook_app/data/repeats.dart';
import 'package:cashbook_app/data/cash_count.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/widget_data.dart';
import 'package:cashbook_app/features/lock/lock_controller.dart';
import 'package:cashbook_app/features/lock/lock_services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

/// The home screen widgets, group 1: their figures and their taps.

class FakeWidgets extends WidgetLink {
  String? tap;
  final drawn = <Map<String, Object>>[];

  @override
  Future<void> update(Map<String, Object> data) async => drawn.add(data);

  @override
  Future<String?> takeTap() async {
    final taken = tap;
    tap = null;
    return taken;
  }
}

class WidgetTools extends PhoneTools {
  WidgetTools(this.fake);
  final FakeWidgets fake;

  @override
  WidgetLink get widgets => fake;

  @override
  Future<BillPhotos> billPhotos() async => BillPhotos(Directory.systemTemp);
}

class NoFinger extends Biometrics {
  @override
  Future<bool> available() async => false;
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeWidgets widgets;
  const pins = PinStore();
  var now = sampleToday;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    widgets = FakeWidgets();
    now = sampleToday;
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  Map<String, Object?> of(Object? map) => (map! as Map).cast<String, Object?>();

  // The figures.

  test('the month and today match the main screen’s own totals', () async {
    await addSampleEntries(db);
    final data = await widgetData(db, sampleToday, amounts: true);
    expect(data['account'], 'Cashbook');
    final month = of(of(data['months'])['2026-11']);
    // handTotals: November 6,070 in and 325.50 out.
    expect(month, {'in': '+₹6,070', 'out': '−₹325.50', 'balance': '₹5,744.50'});
    final today = of(of(data['days'])['2026-11-29']);
    expect(today['in'], '+₹1,000');
    expect(today['out'], '−₹25.50');
    expect(today['balance'], '₹974.50');
    expect(today['count'], 2);
    expect(today['latest'], [
      {
        'words': 'Groceries',
        'time': '11:59 PM',
        'income': false,
        'amount': '−₹25.50',
      },
      {
        'words': 'Salary',
        'time': '12:00 AM',
        'income': true,
        'amount': '+₹1,000',
      },
    ]);
  });

  test('later days with entries are ready for when they come', () async {
    await addSampleEntries(db);
    final data = await widgetData(db, sampleToday, amounts: true);
    // The one on 4 December, and nothing from before today.
    expect(of(data['months']).keys, unorderedEquals(['2026-11', '2026-12']));
    expect(
      of(data['days']).keys,
      unorderedEquals(['2026-11-29', '2026-12-04']),
    );
    expect(of(of(data['months'])['2026-12'])['out'], '−₹4');
  });

  test('with amounts hidden, no amount leaves the app', () async {
    await addSampleEntries(db);
    final text = jsonEncode(await widgetData(db, sampleToday, amounts: false));
    expect(text, isNot(contains('₹')));
    for (final key in ['"in"', '"out"', '"balance"', '"amount"']) {
      expect(text, isNot(contains(key)), reason: key);
    }
    // Names and counts are still there.
    expect(text, contains('Groceries'));
    expect(text, contains('"count":2'));
    expect(text, contains('"show":false'));
  });

  test('it is the account used last, and nothing deleted counts', () async {
    final home = await addAccount(db, 'Home');
    await saveLastAccount(home);
    Future<int> add(int paise) => saveEntry(
      db,
      account: home,
      income: true,
      paise: paise,
      at: sampleToday,
      description: 'A',
      notes: '',
      items: const [],
      photos: const [],
      now: sampleToday,
    );
    for (var i = 1; i <= 5; i++) {
      await add(100 * i);
    }
    await binEntries(db, [await add(99900)], sampleToday);
    final data = await widgetData(db, sampleToday, amounts: true);
    expect(data['account'], 'Home');
    final today = of(of(data['days'])['2026-11-29']);
    expect(today['count'], 5);
    expect(today['in'], '+₹15');
    expect(today['latest'], hasLength(widgetLatest));
  });

  test('with no entries, this month and today are still there', () async {
    final data = await widgetData(db, sampleToday, amounts: true);
    expect(of(of(data['months'])['2026-11'])['balance'], '₹0');
    expect(of(of(data['days'])['2026-11-29'])['count'], 0);
  });

  // Group 2: accounts, Account Summary and the calendars.

  test('accounts and summary are the app’s own figures', () async {
    await addSampleEntries(db);
    final data = await widgetData(db, sampleToday, amounts: true);
    final accounts = (data['accounts']! as List).map(of).toList();
    expect(accounts.map((a) => a['name']), ['Cashbook', 'Other book']);
    // Everything: 15,070 in and 339.50 out (handTotals).
    expect(accounts[0]['balance'], '₹14,730.50');
    expect(accounts[1]['balance'], '₹9,999.99');
    final november = of(of(data['summary'])['2026-11']);
    expect(of(november['1']), {'in': '+₹6,070', 'out': '−₹325.50'});
    expect(of(november['${accounts[1]['id']}']), {
      'in': '+₹9,999.99',
      'out': '−₹0',
    });
    // The later month with an entry is ready too.
    expect(of(of(of(data['summary'])['2026-12'])['1'])['out'], '−₹4');
  });

  test('calendar marks reach back to this week’s Saturday', () async {
    // Tuesday 1 December: its week began on Saturday 28 November.
    await addSampleEntries(db);
    final data = await widgetData(db, DateTime(2026, 12, 1), amounts: false);
    final marks = of(data['marks']);
    expect(marks['2026-11-29'], 'io');
    expect(marks['2026-11-28'], 'o');
    expect(marks['2026-12-04'], 'o');
    // Before the week and the month: not needed.
    expect(marks.keys, isNot(contains('2026-11-27')));
    // November's money is not December's.
    expect(of(data['months']).keys, ['2026-12']);
  });

  test('hidden: no balance and no summary leave the app', () async {
    await addSampleEntries(db);
    final data = await widgetData(db, sampleToday, amounts: false);
    expect(data.keys, isNot(contains('summary')));
    expect(jsonEncode(data), isNot(contains('"balance"')));
    expect((data['accounts']! as List), hasLength(2));
  });

  // Group 3: transfer, cash, names, bin and repeats.

  Future<int> save(
    int paise, {
    String words = '',
    bool income = false,
    DateTime? at,
    RepeatChoice? repeat,
    int account = 1,
  }) => saveEntry(
    db,
    account: account,
    income: income,
    paise: paise,
    at: at ?? sampleToday,
    description: words,
    notes: '',
    items: const [],
    photos: const [],
    now: sampleToday,
    repeat: repeat,
  );

  Future<void> move(int from, int to, DateTime made) => saveTransfer(
    db,
    from: from,
    to: to,
    paise: 100,
    at: sampleToday,
    notes: '',
    outWords: 'Transfer to',
    inWords: 'Transfer from',
    now: made,
  );

  test('the newest transfer whose accounts are still there', () async {
    var data = await widgetData(db, sampleToday, amounts: true);
    expect(data.containsKey('transfer'), isFalse);
    final home = await addAccount(db, 'Home');
    final bank = await addAccount(db, 'Bank');
    await move(1, home, sampleToday);
    await move(bank, 1, sampleToday.add(const Duration(minutes: 1)));
    data = await widgetData(db, sampleToday, amounts: false);
    expect(of(data['transfer']), {
      'from': bank,
      'fromName': 'Bank',
      'to': 1,
      'toName': 'Cashbook',
    });
    await deleteAccount(db, bank, sampleToday);
    data = await widgetData(db, sampleToday, amounts: false);
    expect(of(data['transfer'])['toName'], 'Home');
  });

  test('the cash count, and nothing of it when hidden', () async {
    await saveCount(db, 500, 12);
    await saveCount(db, 200, 5);
    final shown = of(
      (await widgetData(db, sampleToday, amounts: true))['cash'],
    );
    expect(shown['total'], '₹7,000');
    expect((shown['lines']! as List).first, {
      'note': '₹500',
      'count': '12',
      'amount': '₹6,000',
    });
    expect(shown['counted'], isNotNull);
    final hidden = of(
      (await widgetData(db, sampleToday, amounts: false))['cash'],
    );
    expect(hidden.containsKey('total'), isFalse);
    expect(hidden['lines'], [
      {'note': '₹500'},
      {'note': '₹200'},
    ]);
  });

  test('quick names: the ones he uses most, three of each kind', () async {
    for (final words in ['Medical', 'Medical', 'Family']) {
      await save(100, words: words);
    }
    final names =
        ((await widgetData(db, sampleToday, amounts: false))['names']! as List)
            .map(of)
            .toList();
    List<Object?> of_(bool income) => [
      for (final n in names)
        if (n['income'] == income) n['name'],
    ];
    expect(of_(true), ['Salary', 'Rent received', 'Gift']);
    expect(of_(false), ['Medical', 'Family', 'Home rent']);
  });

  test('the bin: soonest erased first, with every date counted', () async {
    final first = await save(100, words: 'A');
    final second = await save(200, words: 'B', income: true);
    await binEntries(db, [second], DateTime(2026, 11, 20));
    await binEntries(db, [first], DateTime(2026, 11, 5));
    final data = await widgetData(db, sampleToday, amounts: true);
    expect(data['binDates'], ['2026-12-05', '2026-12-20']);
    expect((data['bin']! as List).first, {
      'words': 'A',
      'income': false,
      'erased': '2026-12-05',
      'amount': '−₹1',
    });
    final hidden = await widgetData(db, sampleToday, amounts: false);
    expect(jsonEncode(hidden), isNot(contains('₹1')));
  });

  test('repeats coming up, paused ones left out', () async {
    await save(
      800000,
      words: 'Rent',
      repeat: (every: Every.month, monthDay: 5),
    );
    await save(6000, words: 'Milk', repeat: (every: Every.day, monthDay: 1));
    final milk = (await listRepeats(db)).first;
    expect(milk.description, 'Milk');
    var data = await widgetData(db, sampleToday, amounts: true);
    expect(data['repeats'], [
      {
        'words': 'Milk',
        'income': false,
        'next': '2026-11-30',
        'every': 'daily',
        'amount': '−₹60',
      },
      {
        'words': 'Rent',
        'income': false,
        'next': '2026-12-05',
        'every': 'monthly',
        'amount': '−₹8,000',
      },
    ]);
    await setRepeatPaused(db, milk.id, true, sampleToday);
    data = await widgetData(db, sampleToday, amounts: false);
    expect((data['repeats']! as List).map(of).map((r) => r['words']), ['Rent']);
  });

  // In the app.

  Future<void> start(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CashBookApp(
        db: Future.value(db),
        biometrics: NoFinger(),
        lock: LockController(now: () => now),
        now: () => now,
        tools: WidgetTools(widgets),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> unlock(WidgetTester tester) async {
    for (final d in '2580'.split('')) {
      await tester.tap(find.byKey(Key('pin-$d')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  Future<void> lifecycle(WidgetTester tester, List<AppLifecycleState> s) async {
    for (final state in s) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  Future<void> leaveAndComeBack(WidgetTester tester, Duration away) async {
    await lifecycle(tester, [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    now = now.add(away);
    await lifecycle(tester, [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
  }

  final entryTitle = find.byKey(const Key('description'));

  testWidgets('a widget’s tap waits for the PIN', (tester) async {
    await pins.setPin('2580');
    widgets.tap = 'expense';
    await start(tester);
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(entryTitle, findsNothing);
    await unlock(tester);
    expect(entryTitle, findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Expense'), findsOneWidget);
  });

  testWidgets('each button opens its own kind, and search', (tester) async {
    await pins.setPin('2580');
    widgets.tap = 'income';
    await start(tester);
    await unlock(tester);
    expect(find.widgetWithText(AppBar, 'Income'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    widgets.tap = 'search';
    await leaveAndComeBack(tester, const Duration(seconds: 5));
    expect(find.byIcon(Icons.search_off), findsOneWidget);
  });

  testWidgets('a tap keeps what was half typed underneath', (tester) async {
    await pins.setPin('2580');
    widgets.tap = 'income';
    await start(tester);
    await unlock(tester);
    await tester.enterText(find.byKey(const Key('description')), 'Half done');

    widgets.tap = 'expense';
    await leaveAndComeBack(tester, const Duration(seconds: 5));
    expect(find.widgetWithText(AppBar, 'Expense'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Half done'), findsOneWidget);

    // Search never closes an entry to get to the cash book.
    widgets.tap = 'search';
    await leaveAndComeBack(tester, const Duration(seconds: 5));
    expect(find.text('Half done'), findsOneWidget);
  });

  testWidgets('after a long time away, the PIN comes first again', (
    tester,
  ) async {
    await pins.setPin('2580');
    await start(tester);
    await unlock(tester);
    widgets.tap = 'income';
    await leaveAndComeBack(tester, const Duration(hours: 1));
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(entryTitle, findsNothing);
    await unlock(tester);
    expect(entryTitle, findsOneWidget);
  });

  testWidgets('widgets are drawn at the start and on leaving, amounts hidden '
      'until he chooses', (tester) async {
    await pins.setPin('2580');
    await start(tester);
    expect(widgets.drawn, isNotEmpty);
    expect(widgets.drawn.last['show'], isFalse);
    await unlock(tester);

    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-settings')));
    await tester.tap(find.byKey(const Key('menu-settings')));
    await tester.pumpAndSettle();
    final show = find.byKey(const Key('choice-widgets-true'));
    await tester.ensureVisible(show);
    await tester.pumpAndSettle();
    expect(find.textContaining('without the PIN'), findsOneWidget);
    await tester.tap(show);
    await tester.pumpAndSettle();

    final before = widgets.drawn.length;
    await leaveAndComeBack(tester, const Duration(seconds: 5));
    expect(widgets.drawn.length, greaterThan(before));
    expect(widgets.drawn.last['show'], isTrue);
  });

  Future<void> tapped(WidgetTester tester, String what) async {
    widgets.tap = what;
    await leaveAndComeBack(tester, const Duration(seconds: 5));
  }

  Future<void> openCashBook(WidgetTester tester) async {
    await pins.setPin('2580');
    await start(tester);
    await unlock(tester);
  }

  testWidgets('Summary and Calendar widgets open this month', (tester) async {
    await openCashBook(tester);
    // Even with the cash book on another month.
    await tester.tap(find.byTooltip('Earlier'));
    await tester.pumpAndSettle();
    await tapped(tester, 'summary');
    expect(find.widgetWithText(AppBar, 'Account Summary'), findsOneWidget);
    expect(find.text('01-Nov-2026 -> 30-Nov-2026'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tapped(tester, 'calendar');
    expect(find.text('Calendar'), findsOneWidget);
    expect(find.text('01-Nov-2026 -> 30-Nov-2026'), findsOneWidget);
  });

  testWidgets('an account’s tap opens it, and Add entry writes into it', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await openCashBook(tester);
    expect(find.widgetWithText(AppBar, 'Cashbook'), findsOneWidget);
    await tapped(tester, 'account:$home');
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);

    await tapped(tester, 'account:1');
    await tapped(tester, 'entry:$home');
    expect(find.widgetWithText(AppBar, 'Income'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '75');
    await tester.ensureVisible(find.text('Save and exit'));
    await tester.tap(find.text('Save and exit'));
    await tester.pumpAndSettle();
    expect(await listEntries(db, home, null), hasLength(1));
    expect(await listEntries(db, 1, null), isEmpty);
  });

  testWidgets('a deleted account’s widget never writes into another', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await deleteAccount(db, home, now);
    await openCashBook(tester);
    await tapped(tester, 'entry:$home');
    expect(entryTitle, findsNothing);
    expect(find.widgetWithText(AppBar, 'Cashbook'), findsOneWidget);
  });

  testWidgets('bug: a widget’s day or account stayed hidden behind Settings', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await openCashBook(tester);
    Future<void> openSettings() async {
      await tester.tap(find.byType(DrawerButton));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('menu-settings')));
      await tester.tap(find.byKey(const Key('menu-settings')));
      await tester.pumpAndSettle();
    }

    await openSettings();
    await tapped(tester, 'day:2026-11-03');
    expect(find.text('Settings'), findsNothing);
    expect(find.text('03-Nov-2026 -> 03-Nov-2026'), findsOneWidget);

    await openSettings();
    await tapped(tester, 'account:$home');
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);

    await openSettings();
    await tapped(tester, 'search');
    expect(find.byIcon(Icons.search_off), findsOneWidget);
  });

  testWidgets('a day on a calendar widget stops at a half-typed entry', (
    tester,
  ) async {
    await openCashBook(tester);
    await tapped(tester, 'income');
    await tester.enterText(find.byKey(const Key('description')), 'Half done');
    await tapped(tester, 'day:2026-11-03');
    // Still there, with no question asked; the day is waiting underneath.
    expect(find.text('Half done'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a day on a calendar widget opens that day', (tester) async {
    await openCashBook(tester);
    await tapped(tester, 'day:2026-11-03');
    expect(find.text('03-Nov-2026 -> 03-Nov-2026'), findsOneWidget);
    await tapped(tester, 'day:today');
    expect(find.text('Today'), findsOneWidget);
    // Nonsense changes nothing.
    await tapped(tester, 'day:soon');
    await tapped(tester, 'account:x');
    expect(find.text('Today'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the transfer widgets open Transfer, filled in', (tester) async {
    final home = await addAccount(db, 'Home');
    await openCashBook(tester);
    await tapped(tester, 'transfer:$home:1');
    expect(find.widgetWithText(AppBar, 'Transfer'), findsOneWidget);
    String chosen(String key) =>
        '${tester.widget<DropdownButton<int>>(find.descendant(of: find.byKey(Key(key)), matching: find.byType(DropdownButton<int>), matchRoot: true)).value}';
    expect(chosen('transfer-from'), '$home');
    expect(chosen('transfer-to'), '1');
    // Nothing was typed: Back leaves at once.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    // A deleted account is simply not filled in.
    await tapped(tester, 'transfer:99:98');
    expect(chosen('transfer-from'), '1');
    expect(find.widgetWithText(AppBar, 'Transfer'), findsOneWidget);
  });

  testWidgets('each shortcut widget opens its screen', (tester) async {
    await openCashBook(tester);
    for (final (tap, title) in [
      ('cash', 'Cash Calculator'),
      ('bin', 'Deleted Transactions'),
      ('backup', 'Backup and Restore'),
      ('repeats', 'Repeat entries'),
    ]) {
      await tapped(tester, tap);
      expect(find.widgetWithText(AppBar, title), findsOneWidget, reason: tap);
    }
    // One after another they do not pile up: one Back is the cash book.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Cashbook'), findsOneWidget);
  });

  testWidgets('PDF and Excel widgets offer this month’s file', (tester) async {
    await openCashBook(tester);
    await tester.tap(find.byTooltip('Earlier'));
    await tester.pumpAndSettle();
    for (final tap in ['pdf', 'excel']) {
      await tapped(tester, tap);
      expect(find.byKey(const Key('export-period')), findsOneWidget);
      expect(find.textContaining('01-Nov-2026'), findsWidgets, reason: tap);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('a quick name starts an entry with it filled in', (tester) async {
    await openCashBook(tester);
    await tapped(tester, 'name:out:Tea: morning');
    expect(find.widgetWithText(AppBar, 'Expense'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('description')))
          .controller!
          .text,
      'Tea: morning',
    );
    // He typed nothing yet: Back leaves without asking.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.widgetWithText(AppBar, 'Cashbook'), findsOneWidget);
  });
}
