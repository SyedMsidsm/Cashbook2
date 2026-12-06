import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:sqflite/sqflite.dart';

/// A Sunday. Its week is Saturday 28 November to Friday 4 December.
final sampleToday = DateTime(2026, 11, 29, 10);

/// Entries sitting right on the edges of today, this week, month and year.
final _samples = [
  (DateTime(2026, 11, 29), 'in', 100000, 'Salary', ''),
  (DateTime(2026, 11, 29, 23, 59, 59, 999), 'out', 2550, 'Groceries', ''),
  (DateTime(2026, 11, 28), 'out', 30000, 'Medical', ''),
  (DateTime(2026, 11, 27, 23, 59, 59, 999), 'in', 7000, '', ''),
  (DateTime(2026, 11), 'in', 500000, 'Home rent', 'November'),
  (DateTime(2026, 10, 31, 23, 59, 59, 999), 'out', 1000, '', 'Tea'),
  (DateTime(2026, 12, 4, 23, 59), 'out', 400, 'کرایہ', ''),
  (DateTime(2025, 12, 31, 23, 59), 'in', 900000, 'Gift', ''),
];

/// (income, expense) in paise, added up by hand from the list above.
const handTotals = {
  // 29 Nov: 1,000 in; 25.50 out.
  PeriodKind.day: (100000, 2550),
  // 28 Nov to 4 Dec: 1,000 in; 25.50 + 300 + 4 out.
  PeriodKind.week: (100000, 32950),
  // November: 1,000 + 70 + 5,000 in; 25.50 + 300 out.
  PeriodKind.month: (607000, 32550),
  // 2026: November's, plus 10 and 4 out.
  PeriodKind.year: (607000, 33950),
  // Everything: also 9,000 in.
  PeriodKind.all: (1507000, 33950),
};

/// Into account 1, plus one entry in another account that must never count.
Future<void> addSampleEntries(Database db) async {
  final other = await addAccount(db, 'Other book');
  for (final (account, rows) in [
    (1, _samples),
    (other, [(sampleToday, 'in', 999999, 'Not this book', '')]),
  ]) {
    for (final (at, type, paise, description, notes) in rows) {
      await db.insert('entries', {
        'account_id': account,
        'type': type,
        'amount_paise': paise,
        'at': at.millisecondsSinceEpoch,
        'description': description,
        'notes': notes,
        'created': 0,
        'changed': 0,
      });
    }
  }
}
