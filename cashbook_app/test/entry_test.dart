import 'package:cashbook_app/data/categories.dart';
import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/core/calculator.dart';
import 'package:cashbook_app/core/money.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('the amount box reads rupees as exact paise', () {
    expect(parseRupees('45'), 4500);
    expect(parseRupees('58.5'), 5850);
    expect(parseRupees('.07'), 7);
    expect(parseRupees('12.'), 1200);
    expect(parseRupees(' ₹5,02,035.29 '), 50203529);
    expect(parseRupees('999999999.99'), maxPaise);
    for (final bad in ['', '.', 'abc', '-5', '1.234', '1.2.3', '1000000000']) {
      expect(parseRupees(bad), isNull, reason: bad);
    }
    for (final paise in [1, 100, 5850, 5805, maxPaise]) {
      expect(parseRupees(paiseToInput(paise)), paise);
    }
  });

  test('calculator: × and ÷ first, rounded to the paisa', () {
    expect(calculate('120+80-15'), 18500);
    expect(calculate('120 + 80 − 15'), 18500);
    expect(calculate('2+3×4'), 1400);
    expect(calculate('(2+3)*4'), 2000);
    expect(calculate('100÷8'), 1250);
    expect(calculate('10/3'), 333);
    expect(calculate('20/3'), 667);
    // Exact: thirds add back up, and tenths do not drift.
    expect(calculate('10/3*3'), 1000);
    expect(calculate('0.1+0.2'), 30);
    // Half a paisa goes up.
    expect(calculate('1.005'), 101);
    expect(calculate('5-8.5'), -350);
    expect(calculate('5/(2-4)'), -250);
    expect(calculate('-2*-3'), 600);
  });

  test('calculator: what cannot be worked out gives nothing', () {
    for (final bad in [
      '',
      '+',
      '12+',
      '2**3',
      '(2+3',
      '2)',
      '1.2.3',
      '5/0',
      '5/(1-1)',
      'abc',
      '999999999*999999999',
      '1+' * 60,
    ]) {
      expect(calculate(bad), isNull, reason: bad);
    }
  });

  group('saving', () {
    late Database db;
    setUp(() async {
      db = await openCashDb(
        factory: databaseFactoryFfiNoIsolate,
        path: inMemoryDatabasePath,
      );
    });
    tearDown(() => db.close());

    Future<int> save({
      int? id,
      int account = 1,
      bool income = false,
      int paise = 100,
      String description = '',
      List<Item> items = const [],
      List<String> photos = const [],
      DateTime? at,
    }) => saveEntry(
      db,
      id: id,
      account: account,
      income: income,
      paise: paise,
      at: at ?? DateTime(2026, 11, 30, 10),
      description: description,
      notes: ' note ',
      items: items,
      photos: photos,
      now: DateTime(2026, 11, 30, 11),
    );

    test('a new entry with items and photos, then a change', () async {
      final id = await save(
        paise: 30050,
        description: ' Groceries ',
        items: [(name: 'Rice', paise: 30000), (name: '', paise: 50)],
        photos: ['a.jpg', 'b.jpg'],
      );
      var e = (await listEntries(db, 1, null)).single;
      expect(
        (e.paise, e.income, e.description, e.notes),
        (30050, false, 'Groceries', 'note'),
      );
      var extras = await entryExtras(db, id);
      expect(extras.items, [
        (name: 'Rice', paise: 30000),
        (name: '', paise: 50),
      ]);
      expect(extras.photos, ['a.jpg', 'b.jpg']);

      await save(id: id, income: true, paise: 5, photos: ['b.jpg']);
      e = (await listEntries(db, 1, null)).single;
      expect((e.id, e.paise, e.income), (id, 5, true));
      extras = await entryExtras(db, id);
      expect(extras.items, isEmpty);
      expect(extras.photos, ['b.jpg']);
    });

    test('a change that fails leaves everything as it was', () async {
      final id = await save(items: [(name: 'Rice', paise: 100)]);
      await expectLater(save(id: id, paise: -1), throwsA(anything));
      await expectLater(save(account: 99), throwsA(anything));
      await expectLater(save(id: 999), throwsStateError);
      expect((await listEntries(db, 1, null)).single.paise, 100);
      expect((await entryExtras(db, id)).items, hasLength(1));
    });

    test(
      'a deleted entry waits in the bin with its items and photos',
      () async {
        final id = await save(
          items: [(name: 'Rice', paise: 100)],
          photos: ['a.jpg'],
        );
        await binEntries(db, [id], DateTime(2026));
        expect(await listEntries(db, 1, null), isEmpty);
        expect((await entryExtras(db, id)).photos, ['a.jpg']);
        expect(await deleteForever(db, [id]), ['a.jpg']);
        expect(await db.query('entries'), isEmpty);
        expect(await db.query('entry_items'), isEmpty);
        expect(await db.query('entry_photos'), isEmpty);
      },
    );

    test('suggestions are the saved names of that type', () async {
      final other = await addAccount(db, 'Other');
      await save(description: 'Milk', at: DateTime(2026, 1));
      await save(description: 'School fee', at: DateTime(2026, 2));
      await save(description: 'groceries'); // already a name
      await save(description: 'Salary advance', income: true);
      await save(account: other, description: 'Other book milk');
      expect(await descriptionSuggestions(db, false), [
        ...sampleExpenseCategories,
        'Milk',
        'School fee',
        'Other book milk',
      ]);
      expect(await descriptionSuggestions(db, true), [
        ...sampleIncomeCategories,
        'Salary advance',
      ]);
    });

    test('a deleted name stays deleted when an old entry is saved', () async {
      final id = await save(description: 'Milk');
      final milk = (await listCategories(
        db,
        false,
      )).firstWhere((c) => c.name == 'Milk');
      await deleteCategory(db, milk.id);
      await save(id: id, description: 'Milk', paise: 7);
      expect(await descriptionSuggestions(db, false), sampleExpenseCategories);
      // A changed description is a new name.
      await save(id: id, description: 'Curd');
      expect(await descriptionSuggestions(db, false), contains('Curd'));
    });
  });
}
