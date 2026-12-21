import 'dart:async';

import 'package:cashbook_app/features/home/period_widgets.dart';
import 'package:cashbook_app/app.dart';
import 'package:cashbook_app/core/app_theme.dart';
import 'package:cashbook_app/core/money.dart';
import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/core/settings.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/data/categories.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/features/intro/intro_screen.dart';
import 'package:cashbook_app/features/lock/lock_controller.dart';
import 'package:cashbook_app/features/lock/lock_services.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

class FakeFinger extends Biometrics {
  FakeFinger({this.enrolled = false, this.touch = false});
  bool enrolled;

  /// Whether the finger is accepted when asked.
  bool touch;
  final asked = <String>[];

  @override
  Future<bool> available() async => enrolled;

  @override
  Future<bool> authenticate(String reason) async {
    asked.add(reason);
    return enrolled && touch;
  }
}

void main() {
  sqfliteFfiInit();
  const pins = PinStore();
  late Database db;
  late FakeFinger finger;
  var now = DateTime(2026, 11, 29, 10);

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    finger = FakeFinger();
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  Future<void> start(
    WidgetTester tester, {
    Locale? locale,
    Future<void>? onScreen,
  }) async {
    // A narrow phone.
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (locale != null) {
      tester.platformDispatcher.localesTestValue = [locale];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
    }
    await tester.pumpWidget(
      CashBookApp(
        db: Future.value(db),
        biometrics: finger,
        lock: LockController(now: () => now),
        onScreen: onScreen,
        now: () => now,
      ),
    );
  }

  Future<void> pastIntro(WidgetTester tester) => tester.pumpAndSettle();

  Future<void> type(WidgetTester tester, String pin) async {
    for (final d in pin.split('')) {
      await tester.tap(find.byKey(Key('pin-$d')));
      await tester.pump();
    }
    await tester.pumpAndSettle();
  }

  final cashBook = find.widgetWithText(AppBar, 'Cashbook');

  testWidgets('first open: make the PIN twice, then the cash book opens', (
    tester,
  ) async {
    await start(tester);
    await pastIntro(tester);
    expect(find.text('Make a 4-digit PIN'), findsOneWidget);
    expect(find.text('Forgot PIN?'), findsNothing);
    expect(cashBook, findsNothing);
    await type(tester, '2580');
    expect(find.text('Type the PIN again'), findsOneWidget);
    await type(tester, '2580');
    expect(cashBook, findsOneWidget);
    expect(find.text('No entries in this period'), findsOneWidget);
    expect(await pins.verify('2580'), isTrue);
  });

  testWidgets('first open: two different PINs save nothing', (tester) async {
    await start(tester);
    await pastIntro(tester);
    await type(tester, '2580');
    await type(tester, '2581');
    expect(find.textContaining("don't match"), findsOneWidget);
    expect(find.text('Make a 4-digit PIN'), findsOneWidget);
    expect(await pins.hasPin(), isFalse);
  });

  testWidgets('a wrong PIN stays locked, the right one opens', (tester) async {
    await pins.setPin('2580');
    await start(tester);
    await pastIntro(tester);
    await type(tester, '0000');
    expect(find.text('Wrong PIN. Try again.'), findsOneWidget);
    expect(cashBook, findsNothing);
    await type(tester, '2580');
    expect(cashBook, findsOneWidget);
  });

  testWidgets('the delete key removes the last number', (tester) async {
    await pins.setPin('2580');
    await start(tester);
    await pastIntro(tester);
    await type(tester, '259');
    await tester.tap(find.byKey(const Key('pin-delete')));
    await tester.pump();
    await type(tester, '80');
    expect(cashBook, findsOneWidget);
  });

  testWidgets('the fingerprint opens it, asked only after the intro', (
    tester,
  ) async {
    await pins.setPin('2580');
    finger = FakeFinger(enrolled: true, touch: true);
    await start(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    expect(finger.asked, isEmpty);
    await pastIntro(tester);
    expect(finger.asked, hasLength(1));
    expect(cashBook, findsOneWidget);
  });

  testWidgets('a cancelled fingerprint leaves the PIN and a retry key', (
    tester,
  ) async {
    await pins.setPin('2580');
    finger = FakeFinger(enrolled: true);
    await start(tester);
    await pastIntro(tester);
    expect(cashBook, findsNothing);
    finger.touch = true;
    await tester.tap(find.byKey(const Key('pin-fingerprint')));
    await tester.pumpAndSettle();
    expect(cashBook, findsOneWidget);
  });

  testWidgets('no fingerprint on the phone: no fingerprint key', (
    tester,
  ) async {
    await pins.setPin('2580');
    await start(tester);
    await pastIntro(tester);
    expect(find.byKey(const Key('pin-fingerprint')), findsNothing);
  });

  testWidgets('forgot PIN: the fingerprint lets him make a new one', (
    tester,
  ) async {
    await pins.setPin('2580');
    finger = FakeFinger(enrolled: true);
    await start(tester);
    await pastIntro(tester);
    finger.touch = true;
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Make a 4-digit PIN'), findsOneWidget);
    await type(tester, '1379');
    await type(tester, '1379');
    expect(cashBook, findsOneWidget);
    expect(await pins.verify('1379'), isTrue);
    expect(await pins.verify('2580'), isFalse);
  });

  testWidgets('forgot PIN without a good fingerprint changes nothing', (
    tester,
  ) async {
    await pins.setPin('2580');
    await start(tester);
    await pastIntro(tester);
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add a fingerprint'), findsOneWidget);
    finger.enrolled = true; // enrolled, but the finger is not accepted
    await tester.tap(find.text('Forgot PIN?'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(await pins.verify('2580'), isTrue);
  });

  testWidgets('left too long it locks; Back cannot get past the lock', (
    tester,
  ) async {
    await pins.setPin('2580');
    await start(tester);
    await pastIntro(tester);
    await type(tester, '2580');

    Future<void> leaveFor(Duration time) async {
      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      now = now.add(time);
      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await tester.pumpAndSettle();
    }

    await leaveFor(const Duration(seconds: 30));
    expect(cashBook, findsOneWidget);
    await leaveFor(lockAfter);
    expect(cashBook, findsNothing);
    expect(find.text('Enter your PIN'), findsOneWidget);
    // No intro this time: it is for a cold start only.
    expect(find.byType(IntroScreen), findsNothing);
    // The pretend phone: note what the app asks Android to do.
    final asked = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        asked.add(call.method);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(asked, contains('SystemNavigator.pop'));
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(cashBook, findsNothing);
  });

  testWidgets('the intro takes about 3 s, then slides away', (tester) async {
    await start(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2950));
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == "Abul Hassan's",
      ),
      findsOneWidget,
    );
    expect(find.text('Cash Book'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('his name comes first, letter by letter, over a line', (
    tester,
  ) async {
    await start(tester);
    await tester.pump();
    double opacity(Finder f) => tester.widget<Opacity>(f).opacity;
    double letter(int i) => opacity(find.byKey(Key('letter-$i')));
    double lineWidth() =>
        tester.getRect(find.byKey(const Key('name-line'))).width;
    double appName() => opacity(
      find.ancestor(of: find.text('Cash Book'), matching: find.byType(Opacity)),
    );

    await tester.pump(const Duration(milliseconds: 420));
    expect(letter(0), greaterThan(.9));
    expect(letter(12), 0);
    final early = lineWidth();
    expect(appName(), 0);
    final first = tester.getCenter(find.byKey(const Key('name-line'))).dy;

    await tester.pump(const Duration(milliseconds: 760)); // 1.18 s
    expect(letter(12), 1);
    expect(lineWidth(), greaterThan(early * 1.5));
    expect(appName(), 0);

    // Then it settles lower down, and "Cash Book" comes last.
    await tester.pump(const Duration(milliseconds: 1770)); // 2.95 s
    expect(
      tester.getCenter(find.byKey(const Key('name-line'))).dy,
      greaterThan(first),
    );
    expect(appName(), 1);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
  });

  testWidgets('bug: the intro waits until it can be seen', (tester) async {
    final onScreen = Completer<void>();
    await start(tester, onScreen: onScreen.future);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(IntroScreen), findsOneWidget);
    onScreen.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2950));
    expect(find.byType(IntroScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('bug: the lock screen is behind the intro as it slides up', (
    tester,
  ) async {
    await pins.setPin('2580');
    finger = FakeFinger(enrolled: true);
    await start(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 3100));
    expect(find.byType(IntroScreen), findsOneWidget);
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(finger.asked, isEmpty);
    await tester.pumpAndSettle();
    expect(finger.asked, hasLength(1));
  });

  testWidgets('a tap skips the intro', (tester) async {
    await start(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byKey(const Key('intro')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('with "reduce motion" the intro simply appears', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await start(tester);
    await tester.pump();
    expect(find.byType(IntroScreen), findsOneWidget);
    await tester.pump(introStillFor);
    await tester.pump();
    expect(find.byType(IntroScreen), findsNothing);
  });

  testWidgets('on a phone set to Urdu the app stays in English', (
    tester,
  ) async {
    await start(tester, locale: const Locale('ur'));
    await pastIntro(tester);
    final title = find.text('Make a 4-digit PIN');
    expect(title, findsOneWidget);
    expect(Directionality.of(tester.element(title)), TextDirection.ltr);
    await type(tester, '2580');
    await type(tester, '2580');
    expect(cashBook, findsOneWidget);
    expect(find.text('Monthly'), findsOneWidget);
  });

  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('very large text on a small phone: no overflow ($locale)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pins.setPin('2580');
      await start(tester, locale: locale);
      tester.view.physicalSize = const Size(320, 560);
      await pastIntro(tester);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byKey(const Key('pin-0')));
      expect(tester.takeException(), isNull);
    });
  }

  // Accounts (spec §3.1).

  /// Past the lock, on the main screen.
  Future<void> openBook(WidgetTester tester, {Locale? locale}) async {
    await pins.setPin('2580');
    await start(tester, locale: locale);
    await pastIntro(tester);
    await type(tester, '2580');
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  final switcher = find.byKey(const Key('account-switcher'));
  Finder inRow(int id, Finder what) =>
      find.descendant(of: find.byKey(Key('account-$id')), matching: what);
  Finder barTitle(String name) => find.widgetWithText(AppBar, name);

  Future<void> addEntry(int account, String type, int paise) =>
      db.insert('entries', {
        'account_id': account,
        'type': type,
        'amount_paise': paise,
        'at': 0,
        'created': 0,
        'changed': 0,
      });

  testWidgets('accounts list: each name with its balance in colour', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await addAccount(db, 'Brother');
    await addEntry(1, 'in', 50203500);
    await addEntry(home, 'out', 5850);
    await openBook(tester);
    await tap(tester, switcher);
    Color? colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style!.color;
    expect(colorOf('₹5,02,035'), CbColors.greenText);
    expect(colorOf('−₹58.50'), CbColors.redText);
    expect(colorOf('₹0'), CbColors.zeroText);
  });

  testWidgets('new account, then a tap switches to it and it is remembered', (
    tester,
  ) async {
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, find.text('New account'));
    final save = find.widgetWithText(TextButton, 'Save');
    expect(tester.widget<TextButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextFormField), '   ');
    await tester.pump();
    expect(tester.widget<TextButton>(save).onPressed, isNull);
    await tester.enterText(find.byType(TextFormField), ' Home ');
    await tester.pump();
    await tap(tester, save);
    await tap(tester, find.text('Home'));
    expect(barTitle('Home'), findsOneWidget);
    expect(await readLastAccount(), 2);

    // A fresh start opens on the last account used.
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await pastIntro(tester);
    await type(tester, '2580');
    expect(barTitle('Home'), findsOneWidget);
  });

  testWidgets('cancel adds nothing', (tester) async {
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, find.text('New account'));
    await tester.enterText(find.byType(TextFormField), 'Home');
    await tap(tester, find.text('Cancel'));
    expect(await listAccounts(db), hasLength(1));
  });

  testWidgets('rename shows on the top bar after Back', (tester) async {
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, inRow(1, find.byTooltip('Rename')));
    await tester.enterText(find.byType(TextFormField), 'Shop cash');
    await tester.pump();
    await tap(tester, find.text('Save'));
    await tap(tester, find.byType(BackButton));
    expect(barTitle('Shop cash'), findsOneWidget);
  });

  testWidgets('delete asks first; Keep keeps, Delete deletes', (tester) async {
    final home = await addAccount(db, 'Home');
    await addEntry(home, 'in', 100);
    await addEntry(home, 'out', 100);
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, inRow(home, find.byTooltip('Delete')));
    expect(
      find.text(
        'Delete Home? Its 2 entries go to Deleted Transactions for 30 days.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.text('Keep'));
    expect(await listAccounts(db), hasLength(2));
    await tap(tester, inRow(home, find.byTooltip('Delete')));
    await tap(tester, find.text('Delete'));
    expect(find.text('Home'), findsNothing);
    expect(await listBin(db), hasLength(2));
  });

  testWidgets('deleting the account on screen shows another one', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await saveLastAccount(home);
    await openBook(tester);
    expect(barTitle('Home'), findsOneWidget);
    await tap(tester, switcher);
    await tap(tester, inRow(home, find.byTooltip('Delete')));
    expect(find.text('Delete Home? It has no entries.'), findsOneWidget);
    await tap(tester, find.text('Delete'));
    await tap(tester, find.byType(BackButton));
    expect(cashBook, findsOneWidget);
  });

  testWidgets('the only account has no working Delete', (tester) async {
    await openBook(tester);
    await tap(tester, switcher);
    final button = tester.widget<IconButton>(
      inRow(1, find.widgetWithIcon(IconButton, Icons.delete_outline)),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the lock covers the accounts list and its question', (
    tester,
  ) async {
    final home = await addAccount(db, 'Home');
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, inRow(home, find.byTooltip('Delete')));
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(lockAfter);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Home'), findsNothing);
    await type(tester, '2580');
    expect(find.text('Delete Home? It has no entries.'), findsOneWidget);
  });

  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('accounts with very large text: no overflow ($locale)', (
      tester,
    ) async {
      final long = await addAccount(db, 'W' * 30);
      await addEntry(long, 'out', 99999999999);
      await saveLastAccount(long);
      await openBook(tester, locale: locale);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(320, 560);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, switcher);
      expect(tester.takeException(), isNull);
      final delete = inRow(long, find.byIcon(Icons.delete_outline));
      await tester.ensureVisible(delete);
      await tester.pumpAndSettle(); // let the list finish scrolling
      await tap(tester, delete);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  // The main screen (spec §3.2).

  String shown(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(Key(key))).data!;

  void expectTotals(WidgetTester tester, int income, int expense) {
    expect(shown(tester, 'total-income'), formatRupees(income));
    expect(shown(tester, 'total-expense'), formatRupees(expense));
    expect(shown(tester, 'total-balance'), formatRupees(income - expense));
  }

  Future<void> choose(WidgetTester tester, PeriodKind kind) async {
    final chip = find.byKey(Key('period-${kind.name}'));
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tap(tester, chip);
  }

  testWidgets('it opens on Monthly, with the list and its totals', (
    tester,
  ) async {
    await addSampleEntries(db);
    await openBook(tester);
    expect(shown(tester, 'period-label'), '01-Nov-2026 -> 30-Nov-2026');
    expect(find.text('Date'), findsOneWidget);
    expect(find.text('Sun, 29 Nov 2026'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('11:59 PM'), findsWidgets);
    expect(find.text('Not this book'), findsNothing);
    expectTotals(tester, 607000, 32550);
    expect(shown(tester, 'total-balance'), '₹5,744.50');
    // The newest day is on top.
    expect(
      tester.getTopLeft(find.text('Sun, 29 Nov 2026')).dy,
      lessThan(tester.getTopLeft(find.text('Sat, 28 Nov 2026')).dy),
    );
    // Income sits to the left of Expense.
    expect(
      tester.getCenter(find.text('₹1,000')).dx,
      lessThan(tester.getCenter(find.text('₹25.50')).dx),
    );
  });

  testWidgets('every chip shows the hand-calculated totals', (tester) async {
    await addSampleEntries(db);
    await openBook(tester);
    const labels = {
      PeriodKind.all: 'All entries',
      PeriodKind.day: 'Today',
      PeriodKind.week: '28-Nov-2026 -> 04-Dec-2026',
      PeriodKind.month: '01-Nov-2026 -> 30-Nov-2026',
      PeriodKind.year: '01-Jan-2026 -> 31-Dec-2026',
    };
    for (final kind in PeriodKind.values) {
      await choose(tester, kind);
      expect(shown(tester, 'period-label'), labels[kind], reason: '$kind');
      final (income, expense) = handTotals[kind]!;
      expectTotals(tester, income, expense);
      expect(
        find.byTooltip('Earlier'),
        kind == PeriodKind.all ? findsNothing : findsOneWidget,
      );
    }
  });

  testWidgets('the arrows step back and forward', (tester) async {
    await addSampleEntries(db);
    await openBook(tester);
    await tap(tester, find.byTooltip('Earlier'));
    expect(shown(tester, 'period-label'), '01-Oct-2026 -> 31-Oct-2026');
    expectTotals(tester, 0, 1000);
    expect(shown(tester, 'total-balance'), '−₹10');
    await tap(tester, find.byTooltip('Later'));
    await tap(tester, find.byTooltip('Later'));
    expect(shown(tester, 'period-label'), '01-Dec-2026 -> 31-Dec-2026');
    expectTotals(tester, 0, 400);
    await choose(tester, PeriodKind.day);
    await tap(tester, find.byTooltip('Earlier'));
    // A day that is not today shows its date.
    expect(shown(tester, 'period-label'), contains('Nov-2026 ->'));
  });

  testWidgets('switching accounts changes the list and the totals', (
    tester,
  ) async {
    await addSampleEntries(db);
    await openBook(tester);
    await tap(tester, switcher);
    await tap(tester, find.text('Other book'));
    expect(barTitle('Other book'), findsOneWidget);
    expect(find.text('Not this book'), findsOneWidget);
    expect(find.text('Groceries'), findsNothing);
    expectTotals(tester, 999999, 0);
  });

  testWidgets('the column header stays while the list scrolls', (tester) async {
    for (var i = 0; i < 40; i++) {
      await db.insert('entries', {
        'account_id': 1,
        'type': 'out',
        'amount_paise': 100,
        'at': DateTime(2026, 11, 1 + i % 28, 9).millisecondsSinceEpoch,
        'created': 0,
        'changed': 0,
      });
    }
    await openBook(tester);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('period-month')), findsNothing);
    expect(
      tester.getTopLeft(find.text('Date')).dy,
      lessThan(tester.getBottomLeft(find.byType(PeriodBar)).dy + 20),
    );
    // The totals never move away.
    expectTotals(tester, 0, 4000);
  });

  testWidgets('search narrows the list and totals; closing brings it back', (
    tester,
  ) async {
    await addSampleEntries(db);
    await openBook(tester);
    await tap(tester, find.byTooltip('Search entries'));
    await tester.enterText(find.byType(TextField), 'grocer');
    await tester.pumpAndSettle();
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Salary'), findsNothing);
    expectTotals(tester, 0, 2550);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No entries match'), findsOneWidget);
    await tap(tester, find.byTooltip('Search entries'));
    expect(find.byType(TextField), findsNothing);
    expectTotals(tester, 607000, 32550);
  });

  testWidgets('old searches: remembered, searched again, removed', (
    tester,
  ) async {
    await addSampleEntries(db);
    await openBook(tester);
    await tap(tester, find.byTooltip('Search entries'));
    await tester.enterText(find.byType(TextField), 'Medical');
    await tester.pumpAndSettle();
    // Typing alone remembers nothing.
    expect(await oldSearches(db), isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(await oldSearches(db), ['Medical']);

    await tap(tester, find.byTooltip('Search entries'));
    await tap(tester, find.byTooltip('Search entries'));
    final old = find.widgetWithText(ListTile, 'Medical');
    expect(old, findsOneWidget);
    await tap(tester, old);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      'Medical',
    );
    expectTotals(tester, 0, 30000);
    expect(old, findsNothing);

    await tap(tester, find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'med');
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Remove this old search'));
    expect(old, findsNothing);
    expect(await oldSearches(db), isEmpty);
  });

  for (final locale in const [Locale('en'), Locale('ur')]) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'main screen, large text: no overflow ($locale $brightness)',
        (tester) async {
          await addSampleEntries(db);
          await db.update('entries', {'amount_paise': 99999999999});
          tester.platformDispatcher.platformBrightnessTestValue = brightness;
          addTearDown(
            tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
          await openBook(tester, locale: locale);
          tester.platformDispatcher.textScaleFactorTestValue = 2;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          tester.view.physicalSize = const Size(320, 640);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final list = find.byType(CustomScrollView);
          await tester.drag(list, const Offset(0, -500));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          await tester.drag(list, const Offset(0, 2000));
          await tester.pumpAndSettle();
          await tap(tester, find.byIcon(Icons.search));
          expect(tester.takeException(), isNull);
          // Bug: the bottom bar did not fit with the keyboard up.
          tester.view.viewInsets = const FakeViewPadding(bottom: 300);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  // Settings (spec §3.4, §3.6).

  Finder inCategory(int id, Finder what) =>
      find.descendant(of: find.byKey(Key('category-$id')), matching: what);

  Future<void> openMenu(WidgetTester tester, String place) async {
    await tap(tester, find.byType(DrawerButton));
    final item = find.byKey(Key('menu-$place'));
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tap(tester, item);
  }

  Future<void> openSettings(WidgetTester tester) =>
      openMenu(tester, 'settings');

  Future<void> choose2(WidgetTester tester, Object value) async {
    final chip = find.byKey(Key('choice-$value'));
    await tester.ensureVisible(chip);
    await tester.pumpAndSettle();
    await tap(tester, chip);
  }

  Future<void> leaveFor(WidgetTester tester, Duration time) async {
    for (final s in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(time);
    for (final s in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  /// A fresh start of the app, as after closing it.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await pastIntro(tester);
    await type(tester, '2580');
  }

  testWidgets('"Skip" in Settings: the logo animation no longer plays', (
    tester,
  ) async {
    await openBook(tester);
    await openSettings(tester);
    await choose2(tester, 'intro-true');
    // A fresh start of the app, as after closing it.
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await tester.pump();
    await tester.pump();
    expect(find.byType(IntroScreen), findsNothing);
    expect(find.text('Enter your PIN'), findsOneWidget);
    // Choosing "Play it" brings it back.
    await type(tester, '2580');
    await openSettings(tester);
    await choose2(tester, 'intro-false');
    await tester.pumpWidget(const SizedBox());
    await start(tester);
    await tester.pump();
    expect(find.byType(IntroScreen), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('theme: light, dark or the phone’s, and it is remembered', (
    tester,
  ) async {
    await openBook(tester);
    Brightness shownIn() =>
        Theme.of(tester.element(find.byType(Scaffold).last)).brightness;
    expect(shownIn(), Brightness.light);
    await openSettings(tester);
    await choose2(tester, ThemeMode.dark);
    expect(shownIn(), Brightness.dark);
    await restart(tester);
    expect(shownIn(), Brightness.dark);
    await openSettings(tester);
    await choose2(tester, ThemeMode.system);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();
    expect(shownIn(), Brightness.dark);
    await choose2(tester, ThemeMode.light);
    expect(shownIn(), Brightness.light);
  });

  testWidgets('text size multiplies the phone’s, and it is remembered', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.05;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openBook(tester);
    double scaled() =>
        MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).last))
            .scale(100);
    expect(scaled(), closeTo(105, .01));
    await openSettings(tester);
    for (final size in TextSize.values) {
      await choose2(tester, size);
      expect(scaled(), closeTo(105 * size.scale, .01), reason: size.name);
    }
    await restart(tester);
    expect(scaled(), closeTo(131.25, .01));
    // The lock screen grows with it too.
    await leaveFor(tester, const Duration(hours: 1));
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('Enter your PIN')))
          .scale(100),
      closeTo(131.25, .01),
    );
  });

  testWidgets('bug: a big phone font does not break the home screen', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openBook(tester);
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(Scaffold).last))
          .scale(100),
      closeTo(110, .01),
    );
    // The two dates stay on one line.
    expect(shown(tester, 'period-label'), isNot(contains('\n')));
  });

  testWidgets('it locks after the chosen time, also after a restart', (
    tester,
  ) async {
    await openBook(tester);
    await openSettings(tester);
    await choose2(tester, 5);
    await leaveFor(tester, const Duration(minutes: 4, seconds: 59));
    expect(find.text('Enter your PIN'), findsNothing);
    await leaveFor(tester, const Duration(minutes: 5));
    expect(find.text('Enter your PIN'), findsOneWidget);
    await restart(tester);
    await leaveFor(tester, const Duration(minutes: 4));
    expect(cashBook, findsOneWidget);
    await openSettings(tester);
    await choose2(tester, 15);
    await leaveFor(tester, const Duration(minutes: 14));
    expect(find.text('Enter your PIN'), findsNothing);
    await leaveFor(tester, const Duration(minutes: 15));
    expect(find.text('Enter your PIN'), findsOneWidget);
  });

  testWidgets('unreadable saved choices fall back to the usual ones', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'theme': 'purple',
      'text_size': '',
      'lock_minutes': '9999',
    });
    final settings = AppSettings();
    await settings.load();
    expect(
      (settings.theme, settings.textSize, settings.lockMinutes),
      (ThemeMode.system, TextSize.medium, 1),
    );
  });

  testWidgets('transaction names: add, rename and delete in each list', (
    tester,
  ) async {
    await openBook(tester);
    await openMenu(tester, 'names');
    await tap(tester, find.byKey(const Key('names-out')));
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Salary'), findsNothing);

    Future<void> name(String text) async {
      await tester.enterText(find.byType(TextFormField), text);
      await tester.pump();
      await tap(tester, find.text('Save'));
    }

    await tap(tester, find.text('New name'));
    await name(' School fees ');
    await tap(tester, find.text('New name'));
    await name('GROCERIES');
    expect(find.text('That name is already in this list'), findsOneWidget);

    Future<int> idOf(String text) async =>
        (await listCategories(db, false)).firstWhere((c) => c.name == text).id;
    final family = await idOf('Family');
    await tap(tester, inCategory(family, find.byTooltip('Rename')));
    await name('Relatives');
    final other = await idOf('Other');
    await tap(tester, inCategory(other, find.byTooltip('Delete')));
    expect(find.textContaining('Delete the name Other?'), findsOneWidget);
    await tap(tester, find.text('Keep'));
    await tap(tester, inCategory(other, find.byTooltip('Delete')));
    await tap(tester, find.text('Delete'));
    expect((await listCategories(db, false)).map((c) => c.name), [
      'Home rent',
      'Electricity',
      'Groceries',
      'Relatives',
      'Medical',
      'School fees',
    ]);
    // The income list is its own.
    expect(
      (await listCategories(db, true)).map((c) => c.name),
      sampleIncomeCategories,
    );
    // Renaming to another capital of itself is allowed.
    expect(
      await saveCategory(db, false, 'MEDICAL', id: await idOf('Medical')),
      isTrue,
    );
    expect(await descriptionSuggestions(db, false), contains('School fees'));
  });

  testWidgets('deleting a name leaves its entries as they are', (tester) async {
    await addSampleEntries(db);
    final groceries = (await listCategories(
      db,
      false,
    )).firstWhere((c) => c.name == 'Groceries');
    await deleteCategory(db, groceries.id);
    await openBook(tester);
    expect(find.text('Groceries'), findsOneWidget);
  });

  testWidgets('bug: extra large text keeps words whole and amounts big', (
    tester,
  ) async {
    await addSampleEntries(db);
    FlutterSecureStorage.setMockInitialValues({'text_size': 'extraLarge'});
    await openBook(tester);
    // Wider than a phone: the test font is wider than the real one.
    tester.view.physicalSize = const Size(540, 960);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    /// How much a "make it fit" box has shrunk what is in it.
    double shrunk(Finder text) {
      final box = find.ancestor(of: text, matching: find.byType(FittedBox));
      final inner = tester.getRect(text);
      expect(box, findsWidgets);
      return inner.width / tester.renderObject<RenderBox>(text).size.width;
    }

    for (final key in ['total-income', 'total-expense', 'total-balance']) {
      expect(shrunk(find.byKey(Key(key))), closeTo(1, .01), reason: key);
    }
    // Each total on its own line.
    expect(
      tester.getCenter(find.byKey(const Key('total-income'))).dy,
      lessThan(tester.getCenter(find.byKey(const Key('total-expense'))).dy),
    );
    // The big buttons' words stay on one line.
    for (final key in ['add-income', 'add-expense']) {
      final word = find.descendant(
        of: find.byKey(Key(key)),
        matching: find.byType(Text),
      );
      expect(
        tester.renderObject<RenderBox>(word).size.height,
        lessThan(19 * 1.25 * 2),
        reason: key,
      );
    }
    expect(shown(tester, 'period-label'), '01-Nov-2026 ->\n30-Nov-2026');
    // An entry's amount sits under its details.
    final row = find.text('Groceries');
    expect(
      tester.getTopLeft(find.text('₹25.50')).dy,
      greaterThan(tester.getTopLeft(row).dy + 20),
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets('settings, extra large text: no overflow ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await openBook(tester);
      await openSettings(tester);
      await choose2(tester, TextSize.extraLarge);
      // The phone's own text at its largest too, on a small screen.
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(320, 560);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final last = find.byKey(const Key('choice-15'));
      await tester.scrollUntilVisible(last, 100);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tap(tester, find.byType(BackButton));
      await openMenu(tester, 'names');
      expect(tester.takeException(), isNull);
      final first = (await listCategories(db, true)).first.id;
      final rename = inCategory(first, find.byTooltip('Rename'));
      await tester.scrollUntilVisible(
        rename,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tap(tester, rename);
      expect(tester.takeException(), isNull);
    });
  }
}
