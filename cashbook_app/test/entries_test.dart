import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

void main() {
  sqfliteFfiInit();
  late Database db;

  setUp(() async {
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  (DateTime, DateTime) range(PeriodKind kind, DateTime at) =>
      Period(kind, at).range!;

  test('a week runs Saturday to Friday, whichever day is asked', () {
    final week = (DateTime(2026, 11, 28), DateTime(2026, 12, 5));
    for (var d = 28; d <= 34; d++) {
      // 28 November (Saturday) to 4 December (Friday).
      expect(range(PeriodKind.week, DateTime(2026, 11, d, 23, 59)), week);
    }
    expect(range(PeriodKind.week, DateTime(2026, 11, 27)).$1.day, 21);
    expect(range(PeriodKind.week, DateTime(2026, 12, 5)).$1, week.$2);
    // Across a new year.
    expect(range(PeriodKind.week, DateTime(2027, 1, 1)), (
      DateTime(2026, 12, 26),
      DateTime(2027, 1, 2),
    ));
  });

  test('day, month and year edges', () {
    expect(range(PeriodKind.day, DateTime(2026, 12, 31, 18)), (
      DateTime(2026, 12, 31),
      DateTime(2027),
    ));
    expect(range(PeriodKind.month, DateTime(2028, 2, 10)), (
      DateTime(2028, 2),
      DateTime(2028, 3),
    ));
    expect(range(PeriodKind.year, DateTime(2026, 7, 4)), (
      DateTime(2026),
      DateTime(2027),
    ));
    expect(Period(PeriodKind.all, DateTime(2026)).range, isNull);
  });

  test('‹ › move by exactly one period', () {
    DateTime stepped(PeriodKind kind, DateTime at, int by) =>
        Period(kind, at).step(by).range!.$1;
    expect(
      stepped(PeriodKind.day, DateTime(2026, 3, 1), -1),
      DateTime(2026, 2, 28),
    );
    expect(
      stepped(PeriodKind.week, DateTime(2026, 12, 29), 1),
      DateTime(2027, 1, 2),
    );
    // Not skipping February.
    expect(
      stepped(PeriodKind.month, DateTime(2027, 1, 31), 1),
      DateTime(2027, 2),
    );
    expect(
      stepped(PeriodKind.month, DateTime(2027, 1, 5), -1),
      DateTime(2026, 12),
    );
    expect(stepped(PeriodKind.year, DateTime(2028, 2, 29), 1), DateTime(2029));
  });

  test('totals match the hand calculation for every period', () async {
    await addSampleEntries(db);
    for (final kind in PeriodKind.values) {
      final period = Period(kind, sampleToday);
      final sums = totals(await listEntries(db, 1, period.range));
      final (income, expense) = handTotals[kind]!;
      expect((sums.income, sums.expense), (income, expense), reason: '$kind');
    }
    // "All" is the balance shown on the accounts list (spec §5).
    final (income, expense) = handTotals[PeriodKind.all]!;
    expect((await listAccounts(db)).first.balancePaise, income - expense);
  });

  test('entries come newest first', () async {
    await addSampleEntries(db);
    final times = [for (final e in await listEntries(db, 1, null)) e.at];
    expect(times, [...times]..sort((a, b) => b.compareTo(a)));
  });

  test('search looks in "Description - Notes", ignoring capitals', () async {
    await addSampleEntries(db);
    final all = await listEntries(db, 1, null);
    List<String> found(String q) => [
      for (final e in matching(all, q)) entryDetails(e),
    ];
    expect(found('  home RENT '), ['Home rent - November']);
    expect(found('rent - nov'), ['Home rent - November']);
    expect(found('کرایہ'), ['کرایہ']);
    expect(found('zzz'), isEmpty);
    expect(found(' '), hasLength(all.length));
  });

  test('old searches: newest first, no repeats, 20 kept, 5 shown', () async {
    var minute = 0;
    Future<void> search(String text) =>
        rememberSearch(db, text, DateTime(2026, 11, 30, 10, minute++));
    await search('Rent');
    await search('milk');
    await search(' rent ');
    await search('  ');
    expect(await oldSearches(db), ['rent', 'milk']);
    for (var i = 0; i < 25; i++) {
      await search('s$i');
    }
    final kept = await oldSearches(db);
    expect(kept, hasLength(searchesKept));
    expect(kept.first, 's24');
    expect(kept.last, 's5');
    expect(searchesToShow(kept, ''), ['s24', 's23', 's22', 's21', 's20']);
    expect(searchesToShow(kept, 'S1'), ['s19', 's18', 's17', 's16', 's15']);
    // What is typed is not offered back to him.
    expect(searchesToShow(kept, 's24'), isEmpty);
    await forgetSearch(db, 's24');
    expect((await oldSearches(db)).first, 's23');
  });
}
