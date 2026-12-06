import 'dart:convert';
import 'dart:typed_data';

import 'package:cashbook_app/core/period.dart';
import 'package:cashbook_app/core/table_reader.dart';
import 'package:cashbook_app/core/xlsx_writer.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/export.dart';
import 'package:cashbook_app/data/import.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

List<ImportRow> readCsvText(String text) {
  final rows = readTableFile(utf8.encode(text), 'a.csv').single.rows;
  final head = findHeaderRow(rows);
  return readRows(rows, guessMapping(rows[head]), from: head + 1);
}

(DateTime?, int, int, bool?, int?, String, String) seen(ImportRow r) =>
    (r.day, r.hour, r.minute, r.income, r.paise, r.description, r.notes);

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

  test('dates: day first, many ways of writing, nothing impossible', () {
    for (final text in [
      '2026-11-05',
      '05/11/2026',
      '5-11-26',
      '05.11.2026',
      '5 Nov 2026',
      '05-Nov-2026',
      '5th November, 2026',
      'Nov 5, 2026',
      'Thu, 05 Nov 2026',
      '05/11/2026 11:49 PM',
      '2026-11-05T23:49:00',
      '46331',
      '46331.75',
    ]) {
      expect(parseDate(text), DateTime(2026, 11, 5), reason: text);
    }
    // Month first only when day first is impossible.
    expect(parseDate('11/25/2026'), DateTime(2026, 11, 25));
    expect(parseDate('29/02/2028'), DateTime(2028, 2, 29));
    for (final bad in [
      '',
      'Total',
      '29/02/2026',
      '31/04/2026',
      '13/13/2026',
      '5 Xyz 2026',
      '12',
      '999999',
      '05/11/202',
    ]) {
      expect(parseDate(bad), isNull, reason: bad);
    }
  });

  test('times', () {
    expect(parseTime('14:05'), (14, 5));
    expect(parseTime('14.30'), (14, 30));
    expect(parseTime('11:49 PM'), (23, 49));
    expect(parseTime('12:00 am'), (0, 0));
    expect(parseTime('12:30 p.m.'), (12, 30));
    expect(parseTime('05/11/2026 9:15 PM'), (21, 15));
    // Excel: a part of a day, alone or after a date number.
    expect(parseTime('0.5'), (12, 0));
    expect(parseTime('46331.75'), (18, 0));
    for (final none in ['', '46331', '25:00', '13:00 PM', '05-11-2026']) {
      expect(parseTime(none), isNull, reason: none);
    }
  });

  test('amounts with signs, rupee marks and Dr / Cr', () {
    expect(parseSignedAmount('₹5,02,035'), 50203500);
    expect(parseSignedAmount('Rs. 45/-'), 4500);
    expect(parseSignedAmount('-58.5'), -5850);
    expect(parseSignedAmount('−58.05'), -5805);
    expect(parseSignedAmount('(500)'), -50000);
    expect(parseSignedAmount('500 Dr'), -50000);
    expect(parseSignedAmount('500 CR'), 50000);
    for (final bad in ['', 'abc', '1.234', '9' * 30, '5+5']) {
      expect(parseSignedAmount(bad), isNull, reason: bad);
    }
  });

  test('columns are guessed from their names', () {
    expect(guessMapping(['Date', 'Details', 'Amount', 'In/Out', 'Mode']), [
      ImportField.date,
      ImportField.description,
      ImportField.amount,
      ImportField.type,
      ImportField.skip,
    ]);
    expect(guessMapping(['Date', 'Particulars', 'Debit', 'Credit', 'Amount']), [
      ImportField.date,
      ImportField.description,
      ImportField.expense,
      ImportField.income,
      ImportField.skip,
    ]);
    // The shop app's own export.
    expect(
      guessMapping([
        'Date', 'Time', 'Type', 'Category', 'Mode', 'Note', 'Amount', //
      ]),
      [
        ImportField.date,
        ImportField.time,
        ImportField.type,
        ImportField.description,
        ImportField.skip,
        ImportField.notes,
        ImportField.amount,
      ],
    );
    expect(guessMapping(['Date', 'Category', 'Details', 'Amount']), [
      ImportField.date,
      ImportField.description,
      ImportField.notes,
      ImportField.amount,
    ]);
    expect(
      findHeaderRow([
        ['My cash book'],
        [],
        ['Date', 'Income', 'Expense'],
      ]),
      2,
    );
  });

  test('a CSV with one signed amount, a title and quoted words', () {
    final rows = readCsvText(
      'My book\n\nDate;Details;Amount\n'
      '05/11/2026;"Rice; ""good"" one";-1,200.50\n'
      '\n06/11/2026;Salary;5000\n',
    );
    expect(rows.map(seen), [
      (
        DateTime(2026, 11, 5), 0, 0, false, 120050, 'Rice; "good" one', '', //
      ),
      (DateTime(2026, 11, 6), 0, 0, true, 500000, 'Salary', ''),
    ]);
  });

  test('In/Out and Income/Expense columns; unclear lines need a look', () {
    final typed = readCsvText(
      'Date,Details,Amount,Type\n'
      '1/11/2026,A,10,Credit\n1/11/2026,B,10,Debit\n1/11/2026,C,10,??\n',
    );
    expect(typed.map((r) => r.income), [true, false, null]);
    expect(typed.last.problem, RowProblem.noType);

    final two = readCsvText(
      'Date,Income,Expense\n'
      '1/11/2026,10,\n2/11/2026,,20\n3/11/2026,10,20\n4/11/2026,,\n'
      '5/11/2026,10,abc\nsoon,10,\n',
    );
    expect(two.map((r) => r.problem), [
      null,
      null,
      RowProblem.noAmount,
      RowProblem.noAmount,
      RowProblem.noAmount,
      RowProblem.noDate,
    ]);
  });

  test('total lines are not entries', () {
    final rows = readCsvText(
      'Date,Details,Income,Expense\n1/11/2026,A,10,\n,Total,10,0\n'
      'Total Income,,10,\nBalance,,10,\n',
    );
    expect(rows, hasLength(1));
  });

  test('already here: skipped as many times as it is there', () async {
    await saveEntry(
      db,
      account: 1,
      income: false,
      paise: 1000,
      at: DateTime(2026, 11, 1, 23, 59),
      description: 'Home rent',
      notes: 'November',
      items: const [],
      photos: const [],
      now: DateTime(2026, 11, 2),
    );
    const file =
        'Date,Details,Expense\n'
        '1/11/2026,HOME  rent - November,10\n'
        '1/11/2026,Home rent - November,10\n'
        '1/11/2026,Home rent - October,10\n'
        '1/11/2026,Home rent - November,11\n'
        '2/11/2026,Home rent - November,10\n';
    final rows = readCsvText(file);
    checkRows(rows, await listEntries(db, 1, null));
    expect(rows.map((r) => r.status), [
      RowStatus.duplicate,
      RowStatus.ready,
      RowStatus.ready,
      RowStatus.ready,
      RowStatus.ready,
    ]);
    expect(await importRows(db, 1, rows, DateTime(2026, 11, 30)), 4);
    // The same file again adds nothing.
    expect(
      await importRows(db, 1, readCsvText(file), DateTime(2026, 11, 30)),
      0,
    );
    expect(await listEntries(db, 1, null), hasLength(5));
  });

  test('nothing is added when one line cannot be saved', () async {
    final rows = readCsvText('Date,Expense\n1/11/2026,10\n2/11/2026,20\n');
    await expectLater(
      importRows(db, 99, rows, DateTime(2026)),
      throwsA(anything),
    );
    expect(await db.query('entries'), isEmpty);
  });

  test('an Excel file keeps a minus amount exactly', () {
    final file = buildXlsx(
      sheetName: 'A/B: [x]',
      rows: [
        [const RupeeCell(-5805), const RupeeCell(-5), 'a<b> & "c"'],
      ],
    );
    final sheet = readTableFile(file, 'x.xlsx').single;
    expect(sheet.rows.single, ['-58.05', '-0.05', 'a<b> & "c"']);
    expect(sheet.name, 'A B   x');
  });

  test('files that cannot be read say why', () {
    TableProblem problem(List<int> bytes, String name) {
      try {
        readTableFile(Uint8List.fromList(bytes), name);
      } on TableFormatException catch (e) {
        return e.problem;
      }
      throw StateError('it was read');
    }

    expect(
      problem([0xD0, 0xCF, 0x11, 0xE0, 0, 0, 0, 0], 'old.xls'),
      TableProblem.oldFormat,
    );
    expect(
      problem(utf8.encode('hello'), 'a.pdf'),
      TableProblem.notASpreadsheet,
    );
    expect(problem([0x50, 0x4B, 1, 2, 3], 'a.xlsx'), TableProblem.unreadable);
    expect(problem([], 'a.csv'), TableProblem.unreadable);
  });

  for (final code in ['en', 'ur']) {
    test('this app’s Excel export imports back exactly ($code)', () async {
      final t = lookupAppL10n(Locale(code));
      await addSampleEntries(db);
      final range = Period(PeriodKind.month, sampleToday).range;
      final month = await listEntries(db, 1, range);
      final file = exportXlsx(t, 'Home', range, month);

      final rows = readTableFile(file, 'x.xlsx').single.rows;
      final head = findHeaderRow(rows);
      final read = readRows(rows, guessMapping(rows[head]), from: head + 1);
      expect(read, hasLength(month.length));
      // Into its own account every line is already there.
      checkRows(read, await listEntries(db, 1, null));
      expect(read.map((r) => r.status).toSet(), {RowStatus.duplicate});
      // Into an empty one they come out the same, to the paisa and minute.
      final copy = await addAccount(db, 'Copy');
      expect(await importRows(db, copy, read, sampleToday), month.length);
      List<Object> shape(Entry e) => [
        e.income,
        e.paise,
        DateTime(e.at.year, e.at.month, e.at.day, e.at.hour, e.at.minute),
        e.description,
        e.notes,
      ];
      final back = await listEntries(db, copy, null);
      expect(back.map(shape).toList(), unorderedEquals(month.map(shape)));
      final (income, expense) = handTotals[PeriodKind.month]!;
      expect(totals(back), (income: income, expense: expense));

      // The file's own total lines say the same.
      expect(rows.reversed.take(3).map((r) => r.last).toList().reversed, [
        '${income / 100}'.replaceFirst(RegExp(r'\.0$'), ''),
        '${expense / 100}'.replaceFirst(RegExp(r'\.0$'), ''),
        '${(income - expense) / 100}'.replaceFirst(RegExp(r'\.0$'), ''),
      ]);
    });
  }

  test('the PDF page lists the oldest first with the same totals', () async {
    final t = lookupAppL10n(const Locale('en'));
    await addSampleEntries(db);
    final range = Period(PeriodKind.month, sampleToday).range;
    final page = exportPdfPage(
      t,
      'Home',
      range,
      await listEntries(db, 1, range),
      rtl: false,
    );
    expect(page['subtitle'], '01-Nov-2026 -> 30-Nov-2026');
    final rows = page['rows']! as List<List<String>>;
    expect(rows.first, [
      '01-Nov-2026\n12:00 AM',
      'Home rent - November',
      '₹5,000',
      '',
    ]);
    expect(rows, hasLength(5));
    expect(page['totals'], [
      ['Total Income', '₹6,070'],
      ['Total Expense', '₹325.50'],
      ['Balance', '₹5,744.50'],
    ]);
  });

  test('file names are safe', () {
    final t = lookupAppL10n(const Locale('en'));
    expect(
      exportFileName(t, 'A/B: "c"?', null, 'pdf'),
      'A B   c   All entries.pdf',
    );
    expect(
      exportFileName(t, 'Home', (DateTime(2026, 11), DateTime(2026, 12)), 'x'),
      'Home 01-Nov-2026 to 30-Nov-2026.x',
    );
  });
}
