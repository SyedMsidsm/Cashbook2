import 'dart:typed_data';

import '../core/money.dart';
import '../core/period.dart';
import '../core/xlsx_writer.dart';
import '../l10n/app_localizations.dart';
import 'accounts.dart';
import 'entries.dart';

/// PDF and Excel copies of one account's entries (spec §3.5). Both list the
/// oldest first, like a cash book, and end with the same three totals.

/// "01-Nov-2026 -> 30-Nov-2026", or "All entries" for no [range].
String rangeText(AppL10n t, (DateTime, DateTime)? range) {
  if (range == null) return t.allEntries;
  final DateTime(:year, :month, :day) = range.$2;
  return '${barDate(range.$1)} -> ${barDate(DateTime(year, month, day - 1))}';
}

/// "Home 01-Nov-2026 to 30-Nov-2026.pdf", safe as a file's name.
String exportFileName(
  AppL10n t,
  String account,
  (DateTime, DateTime)? range,
  String ending,
) {
  final name = '$account ${rangeText(t, range).replaceAll('->', 'to')}';
  return '${name.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), ' ')}.$ending';
}

List<Entry> _oldestFirst(List<Entry> entries) => entries.reversed.toList();

/// The Excel file. Its columns are the ones "Import old entries" knows.
Uint8List exportXlsx(
  AppL10n t,
  String account,
  (DateTime, DateTime)? range,
  List<Entry> entries,
) {
  final sums = totals(entries);
  List<Object?> total(String name, int paise) => [
    name,
    null,
    null,
    null,
    RupeeCell(paise),
  ];
  return buildXlsx(
    sheetName: account,
    rows: [
      [account],
      [rangeText(t, range)],
      [],
      [
        t.columnDate,
        t.fieldTime,
        t.descriptionCategory,
        t.notes,
        t.income,
        t.expense,
      ],
      for (final e in _oldestFirst(entries))
        [
          barDate(e.at),
          clockTime(e.at),
          e.description,
          e.notes,
          e.income ? RupeeCell(e.paise) : null,
          e.income ? null : RupeeCell(e.paise),
        ],
      [],
      total(t.totalIncome, sums.income),
      total(t.totalExpense, sums.expense),
      total(t.balance, sums.income - sums.expense),
    ],
  );
}

/// What the PDF says: Android draws it (see PdfTable.kt), so Urdu letters and
/// the ₹ sign come out right.
Map<String, Object> exportPdfPage(
  AppL10n t,
  String account,
  (DateTime, DateTime)? range,
  List<Entry> entries, {
  required bool rtl,
}) {
  final sums = totals(entries);
  final balance = sums.income - sums.expense;
  return {
    'rtl': rtl,
    'title': account,
    'subtitle': rangeText(t, range),
    // Column widths in points, and the first column that holds money.
    'widths': [74, 285, 90, 90],
    'amountsFrom': 2,
    'header': [t.columnDate, t.descriptionCategory, t.income, t.expense],
    'rows': [
      for (final e in _oldestFirst(entries))
        [
          '${barDate(e.at)}\n${clockTime(e.at)}',
          entryDetails(e),
          e.income ? formatRupees(e.paise) : '',
          e.income ? '' : formatRupees(e.paise),
        ],
    ],
    'totals': [
      [t.totalIncome, formatRupees(sums.income)],
      [t.totalExpense, formatRupees(sums.expense)],
      [t.balance, formatRupees(balance)],
    ],
  };
}

/// Account Summary as a PDF (spec §3.7): one line per account, and no grand
/// total.
Map<String, Object> summaryPdfPage(
  AppL10n t,
  (DateTime, DateTime)? range,
  List<Summary> accounts, {
  required bool rtl,
}) => {
  'rtl': rtl,
  'title': t.accountSummary,
  'subtitle': rangeText(t, range),
  'widths': [259, 90, 90, 100],
  'amountsFrom': 1,
  'header': [t.accounts, t.totalIncome, t.totalExpense, t.balance],
  'rows': [
    for (final a in accounts)
      [
        a.name,
        formatRupees(a.income),
        formatRupees(a.expense),
        formatRupees(a.income - a.expense),
      ],
  ],
  'totals': <List<String>>[],
};
