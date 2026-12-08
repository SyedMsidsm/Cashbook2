import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/data/export.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/groups.dart';
import 'package:cashbook_app/features/summary/summary_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Account Summary groups: make, edit, delete, order, and the totals.
void main() {
  sqfliteFfiInit();
  late Database db;
  late int home;
  late int shop;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    home = await addAccount(db, 'Home');
    shop = await addAccount(db, 'Shop');
    // Cashbook (1): in 1000, out 100. Home: in 500. Shop: out 200.
    for (final (a, type, paise) in [
      (1, 'in', 100000),
      (1, 'out', 10000),
      (home, 'in', 50000),
      (shop, 'out', 20000),
    ]) {
      await db.insert('entries', {
        'account_id': a,
        'type': type,
        'amount_paise': paise,
        'at': 0,
        'created': 0,
        'changed': 0,
      });
    }
  });
  tearDown(() => db.close());

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppL10n.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppL10n.supportedLocales,
        home: SummaryScreen(
          db: db,
          period: Period(PeriodKind.all, DateTime(2026, 12, 8)),
          now: () => DateTime(2026, 12, 8),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(Key(name));

  group('data', () {
    test(
      'an account is in one group at most; groups keep their order',
      () async {
        final a = await addGroup(db, ' Personal ', [1, home]);
        final b = await addGroup(db, 'Work', [home, shop]);
        final groups = await listGroups(db);
        expect([for (final g in groups) g.name], ['Personal', 'Work']);
        expect(groups[0].accountIds, [1]); // Home moved to Work
        expect(groups[1].accountIds, [home, shop]);
        await orderGroups(db, [b, a]);
        expect(
          [for (final g in await listGroups(db)) g.name],
          ['Work', 'Personal'],
        );
      },
    );

    test(
      'edit renames and changes the accounts; delete keeps the accounts',
      () async {
        final g = await addGroup(db, 'Personal', [1]);
        await saveGroup(db, g, 'Mine', [shop]);
        final one = (await listGroups(db)).single;
        expect(one.id, g);
        expect(one.name, 'Mine');
        expect(one.accountIds, [shop]);
        await deleteGroup(db, g);
        expect(await listGroups(db), isEmpty);
        expect((await listAccounts(db)).length, 3);
        expect(await db.query('entries'), hasLength(4));
      },
    );
  });

  test('the PDF lists each group, then its accounts, and ends with the Grand total', () async {
    final g = await addGroup(db, 'Personal', [1, home]);
    final page = summaryPdfPage(
      await _english(),
      null,
      await accountSummary(db, null),
      rtl: false,
      groups: await listGroups(db),
    );
    expect(g, isPositive);
    final rows = page['rows']! as List;
    expect(rows[0], ['Personal', '₹1,500', '₹100', '₹1,400']);
    expect(rows[1][0], '   Cashbook');
    expect(rows[3], ['Shop', '₹0', '₹200', '−₹200']);
    expect((page['totals']! as List).last, ['Balance', '₹1,200']);
  });

  group('screen', () {
    testWidgets('no groups: the screen is as before, no Grand total', (
      tester,
    ) async {
      await open(tester);
      expect(key('summary-1'), findsOneWidget);
      expect(key('grand-total'), findsNothing);
    });

    testWidgets(
      'a group shows its own total, opens to its accounts, and the Grand total adds all',
      (tester) async {
        final g = await addGroup(db, 'Personal', [1, home]);
        await open(tester);
        expect(key('group-$g'), findsOneWidget);
        // Closed: its accounts are hidden, the other account is not.
        expect(key('summary-1'), findsNothing);
        expect(key('summary-$shop'), findsOneWidget);
        // Personal: in 1,500, out 100, balance 1,400.
        expect(
          find.descendant(of: key('group-$g'), matching: find.text('₹1,500')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: key('group-$g'), matching: find.text('₹1,400')),
          findsOneWidget,
        );
        await tester.tap(key('group-$g'));
        await tester.pumpAndSettle();
        expect(key('summary-1'), findsOneWidget);
        expect(key('summary-$home'), findsOneWidget);
        // Grand total: in 1,500, out 300, balance 1,200.
        await tester.ensureVisible(key('grand-total'));
        expect(
          find.descendant(
            of: key('grand-total'),
            matching: find.text('₹1,200'),
          ),
          findsOneWidget,
        );
        await tester.tap(key('group-$g'));
        await tester.pumpAndSettle();
        expect(key('summary-1'), findsNothing);
      },
    );

    testWidgets('an open group is still open the next time', (tester) async {
      final g = await addGroup(db, 'Personal', [1, home]);
      await open(tester);
      await tester.tap(key('group-$g'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox()); // leave Summary
      await open(tester);
      expect(key('summary-1'), findsOneWidget);
    });

    testWidgets('the Groups screen makes, edits, orders and deletes a group', (
      tester,
    ) async {
      await open(tester);
      await tester.tap(find.byTooltip('Groups'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'No groups yet. Make one to see some accounts added together.',
        ),
        findsOneWidget,
      );

      Future<void> make(String name, List<int> accounts) async {
        await tester.tap(find.text('New group'));
        await tester.pumpAndSettle();
        await tester.enterText(key('group-name'), name);
        for (final id in accounts) {
          await tester.tap(key('pick-$id'));
        }
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
      }

      await make('Personal', [1, home]);
      await make('Work', [shop]);
      expect(
        [for (final g in await listGroups(db)) g.name],
        ['Personal', 'Work'],
      );

      // Edit: rename and take Home out.
      await tester.tap(find.byTooltip('Edit').first);
      await tester.pumpAndSettle();
      await tester.enterText(key('group-name'), 'Mine');
      await tester.tap(key('pick-$home'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      final groups = await listGroups(db);
      expect(groups.first.name, 'Mine');
      expect(groups.first.accountIds, [1]);

      // Order: drag the first below the second.
      final first = tester.getCenter(find.byIcon(Icons.drag_handle).first);
      await tester.timedDragFrom(
        first,
        const Offset(0, 120),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect([for (final g in await listGroups(db)) g.name], ['Work', 'Mine']);

      // Delete asks first.
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keep'));
      await tester.pumpAndSettle();
      expect(await listGroups(db), hasLength(2));
      await tester.tap(find.byTooltip('Delete').first);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Delete'),
        ),
      );
      await tester.pumpAndSettle();
      expect([for (final g in await listGroups(db)) g.name], ['Mine']);
    });
  });
}

Future<AppL10n> _english() => AppL10n.delegate.load(const Locale('en'));
