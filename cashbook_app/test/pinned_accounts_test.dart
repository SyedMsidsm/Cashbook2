import 'dart:io';

import 'package:cashbook_app/core/account_look.dart';
import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/features/summary/summary_screen.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/features/accounts/accounts_screen.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'entry_screen_test.dart' show FakeTools;

/// Pinned accounts, with a color and an icon each.
void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeTools tools;
  late int home;
  late int shop;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tools = FakeTools(Directory.systemTemp.createTempSync('cashbook_pins'));
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    home = await addAccount(db, 'Home');
    shop = await addAccount(db, 'Shop');
  });
  tearDown(() async {
    await db.close();
    try {
      tools.folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a file open.
    }
  });

  Future<void> pump(WidgetTester tester, Widget screen) async {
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
        home: screen,
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(Key(name));

  test('pins go in the order pinned; unpinning clears; look is kept', () async {
    await pinAccount(db, shop, pinned: true);
    await pinAccount(db, 1, pinned: true);
    await setLook(db, shop, color: 2, icon: 3);
    var looks = await accountLooks(db);
    expect(looks[shop]!.pin, lessThan(looks[1]!.pin!));
    expect(looks[home]!.pin, isNull);
    expect((looks[shop]!.color, looks[shop]!.icon), (2, 3));
    await pinAccount(db, shop, pinned: false);
    looks = await accountLooks(db);
    expect(looks[shop]!.pin, isNull);
    expect(looks[shop]!.color, 2);
    await setLook(db, shop); // None, None
    expect((await accountLooks(db))[shop]!.color, isNull);
  });

  group('main screen', () {
    Future<void> openHome(WidgetTester tester) => pump(
      tester,
      HomeScreen(db: Future.value(db), tools: tools, now: () => DateTime(2026)),
    );

    testWidgets('nothing pinned: no row of accounts', (tester) async {
      await openHome(tester);
      expect(key('pinned'), findsNothing);
    });

    testWidgets('pinned accounts are one tap away', (tester) async {
      await pinAccount(db, shop, pinned: true);
      await pinAccount(db, home, pinned: true);
      await openHome(tester);
      expect(key('pinned'), findsOneWidget);
      expect(key('pin-1'), findsNothing);
      final chip = tester.widget<ChoiceChip>(key('pin-$home'));
      expect(chip.selected, isFalse);
      await tester.tap(key('pin-$home'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Home')),
        findsOneWidget,
      );
      expect(tester.widget<ChoiceChip>(key('pin-$home')).selected, isTrue);
      await tester.tap(key('pin-$shop'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text('Shop')),
        findsOneWidget,
      );
      // It opens on the last one used, as before.
      expect(await readLastAccount(), shop);
    });
  });

  testWidgets('the color and icon show on the top bar and in Summary', (
    tester,
  ) async {
    await setLook(db, home, color: 1, icon: 2);
    await pump(
      tester,
      HomeScreen(db: Future.value(db), tools: tools, now: () => DateTime(2026)),
    );
    expect(find.byIcon(accountIcons[2]), findsNothing); // Cashbook has none
    await tester.tap(find.byKey(const Key('account-switcher')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byIcon(accountIcons[2]),
      ),
      findsOneWidget,
    );
    await pump(
      tester,
      SummaryScreen(
        db: db,
        period: Period(PeriodKind.all, DateTime(2026)),
        now: () => DateTime(2026),
      ),
    );
    expect(
      find.descendant(
        of: key('summary-$home'),
        matching: find.byIcon(accountIcons[2]),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: key('summary-1'),
        matching: find.byIcon(accountIcons[2]),
      ),
      findsNothing,
    );
  });

  group('Accounts list', () {
    Future<void> openList(WidgetTester tester) =>
        pump(tester, AccountsScreen(db: db));

    testWidgets('pin moves an account to the top; unpin puts it back', (
      tester,
    ) async {
      await openList(tester);
      double top(int id) => tester.getTopLeft(key('account-$id')).dy;
      expect(top(1), lessThan(top(shop)));
      await tester.tap(
        find.descendant(
          of: key('account-$shop'),
          matching: find.byTooltip('Pin'),
        ),
      );
      await tester.pumpAndSettle();
      expect(top(shop), lessThan(top(1)));
      await tester.tap(
        find.descendant(
          of: key('account-$shop'),
          matching: find.byTooltip('Unpin'),
        ),
      );
      await tester.pumpAndSettle();
      expect(top(1), lessThan(top(shop)));
    });

    testWidgets('a color and an icon are chosen, shown and removable', (
      tester,
    ) async {
      await openList(tester);
      expect(
        find.byType(AccountDot),
        findsNWidgets(3),
      ); // empty ones draw nothing
      await tester.tap(
        find.descendant(
          of: key('account-$home'),
          matching: find.byTooltip('Rename'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(key('color-2'));
      await tester.tap(key('icon-1'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final look = (await accountLooks(db))[home]!;
      expect((look.color, look.icon), (2, 1));
      expect(
        find.descendant(
          of: key('account-$home'),
          matching: find.byIcon(accountIcons[1]),
        ),
        findsOneWidget,
      );
      // None removes both.
      await tester.tap(
        find.descendant(
          of: key('account-$home'),
          matching: find.byTooltip('Rename'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(key('color-none'));
      await tester.tap(key('icon-none'));
      await tester.pump();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect((await accountLooks(db))[home]!.color, isNull);
      expect((await accountLooks(db))[home]!.icon, isNull);
    });
  });
}
