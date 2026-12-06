import 'package:sqflite/sqflite.dart';

import '../core/money.dart';
import 'categories.dart';
import 'entries.dart';

/// Importing old entries from Excel or CSV (spec §3.5): match the columns,
/// check (duplicates are skipped), then import.

/// What a column of the file holds.
enum ImportField {
  date,
  time,
  type,
  amount,
  income,
  expense,
  description,
  notes,
  skip,
}

enum RowStatus { ready, needsLook, duplicate }

enum RowProblem { noDate, noAmount, noType }

/// One line of the file, as read.
class ImportRow {
  ImportRow(this.sourceRow);

  /// Its number in the file (1 is the first row).
  final int sourceRow;
  DateTime? day;
  int hour = 0;
  int minute = 0;
  bool? income;

  /// Always above zero when readable.
  int? paise;
  String description = '';
  String notes = '';
  RowStatus status = RowStatus.ready;

  RowProblem? get problem {
    if (day == null) return RowProblem.noDate;
    if (paise == null) return RowProblem.noAmount;
    if (income == null) return RowProblem.noType;
    return null;
  }

  DateTime get at => DateTime(day!.year, day!.month, day!.day, hour, minute);
}

/// What makes two entries the same one: day, income or expense, amount and the
/// words (capitals and extra spaces don't matter). The time is not compared:
/// many files have none.
String _sameAs(DateTime day, bool income, int paise, String a, String b) {
  final words = '$a $b'.toLowerCase().replaceAll(RegExp(r'[\s\-]+'), ' ');
  return '${day.year}-${day.month}-${day.day}|$income|$paise|${words.trim()}';
}

// The columns.

/// The row of column names: the first of the top rows with two known names,
/// or else the first row with any text.
int findHeaderRow(List<List<String>> rows) {
  for (var i = 0; i < rows.length && i < 15; i++) {
    final known = guessMapping(rows[i]).where((f) => f != ImportField.skip);
    if (known.length >= 2) return i;
  }
  final first = rows.indexWhere((r) => r.any((c) => c.trim().isNotEmpty));
  return first < 0 ? 0 : first;
}

/// A first guess of what each column is, from its name (English, or the Urdu
/// of this app's own export). He can change it.
List<ImportField> guessMapping(List<String> header) {
  final used = <ImportField>{};
  ImportField? pick(String h) {
    bool has(List<String> words) => words.any(h.contains);
    final both = has(['credit/debit', 'credit / debit']);
    if (has(['cash in', 'income', 'received', 'deposit', 'receipt', 'آمدنی'])) {
      return ImportField.income;
    }
    if (has(['cash out', 'expense', 'paid out', 'withdraw', 'خرچ'])) {
      return ImportField.expense;
    }
    if (has(['credit']) && !both) return ImportField.income;
    if (has(['debit']) && !both) return ImportField.expense;
    if (has(['time', 'وقت'])) return ImportField.time;
    if (has(['date', 'tarikh', 'day', 'تاریخ'])) return ImportField.date;
    if (has(['in/out', 'in / out', 'dr/cr', 'cr/dr', 'type', 'in or out']) ||
        both) {
      return ImportField.type;
    }
    if (has(['note', 'remark', 'memo', 'نوٹس'])) return ImportField.notes;
    if (has(['amount', 'amt', 'value', 'rupees', 'inr', '₹', 'رقم'])) {
      return ImportField.amount;
    }
    if (has([
      'description',
      'category',
      'details',
      'detail',
      'narration',
      'particular',
      'item',
      'reason',
      'تفصیل',
    ])) {
      return ImportField.description;
    }
    return null;
  }

  final out = <ImportField>[];
  for (final raw in header) {
    final h = raw.toLowerCase().trim();
    var field = h.isEmpty ? null : pick(h);
    // A second description column ("Category" and "Details") goes to Notes.
    if (field == ImportField.description && used.contains(field)) {
      field = ImportField.notes;
    }
    // Each is used by one column only.
    if (field != null && !used.add(field)) field = null;
    out.add(field ?? ImportField.skip);
  }
  // With separate Income and Expense columns a plain amount is not needed.
  if (used.contains(ImportField.income) || used.contains(ImportField.expense)) {
    for (var i = 0; i < out.length; i++) {
      if (out[i] == ImportField.amount) out[i] = ImportField.skip;
    }
  }
  return out;
}

// Reading the cells.

const _months = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

int? _month(String name) {
  final i = _months.indexOf(name.toLowerCase().substring(0, 3));
  return i < 0 ? null : i + 1;
}

DateTime? _day(int year, int? month, int day) {
  if (month == null || month < 1 || month > 12 || day < 1) return null;
  final y = year < 100 ? 2000 + year : year;
  if (y < 1990 || y > 2100 || day > DateTime(y, month + 1, 0).day) return null;
  return DateTime(y, month, day);
}

/// "2025-10-12", "12/10/2025", "12-10-25", "12 Oct 2025", "12-Oct-2025",
/// "Oct 12, 2025" or Excel's own date number. Day first, as in India:
/// 05/06/2025 is 5 June. Anything after the date (a time) is ignored here.
DateTime? parseDate(String text) {
  final t = text.trim();
  // Excel counts days from 30 December 1899.
  if (RegExp(r'^\d{5}(\.\d+)?$').hasMatch(t)) {
    final n = int.parse(t.split('.').first);
    if (n < 32874 || n > 73050) return null;
    return DateTime(1899, 12, 30 + n);
  }
  var m = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?!\d)').firstMatch(t);
  if (m != null) {
    return _day(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  }
  m = RegExp(r'^(\d{1,2})[-/. ](\d{1,2})[-/. ](\d{4}|\d{2})(?!\d)')
      .firstMatch(t);
  if (m != null) {
    var day = int.parse(m[1]!);
    var month = int.parse(m[2]!);
    // Month first only when it cannot be day first.
    if (month > 12 && day <= 12) (day, month) = (month, day);
    return _day(int.parse(m[3]!), month, day);
  }
  // A weekday in front, as in "Sat, 21 Nov 2026", is left out.
  final u = t.replaceFirst(RegExp(r'^[A-Za-z]{3,9}, *'), '');
  m = RegExp(
    r'^(\d{1,2})(?:st|nd|rd|th)?[-/. ]+([A-Za-z]{3,9})[-/. ,]+(\d{4}|\d{2})(?!\d)',
  ).firstMatch(u);
  if (m != null) {
    return _day(int.parse(m[3]!), _month(m[2]!), int.parse(m[1]!));
  }
  m = RegExp(
    r'^([A-Za-z]{3,9})[-/. ]+(\d{1,2})(?:st|nd|rd|th)?[-/. ,]+(\d{4}|\d{2})(?!\d)',
  ).firstMatch(t);
  if (m != null) {
    return _day(int.parse(m[3]!), _month(m[1]!), int.parse(m[2]!));
  }
  return null;
}

/// "14:05", "2:05 PM", a time at the end of a date, or Excel's part of a day
/// (0.5 is noon, as is 45942.5). Null when there is none.
(int, int)? parseTime(String text) {
  final t = text.trim();
  final part = RegExp(r'^\d*\.\d+$').firstMatch(t);
  if (part != null) {
    final value = double.parse(t);
    // Only a time, or an Excel date with a time; never "14.05".
    if (value < 1 || value >= 32874) {
      if (value >= 73051) return null;
      final minutes = ((value - value.floor()) * 24 * 60).round() % (24 * 60);
      return (minutes ~/ 60, minutes % 60);
    }
  }
  final m = RegExp(
    r'(?:^|[ T,])(\d{1,2})[:.](\d{2})(?::\d{2}(?:\.\d+)?)?\s*([AaPp]\.?[Mm]\.?)?$',
  ).firstMatch(t);
  if (m == null) return null;
  var hour = int.parse(m[1]!);
  final minute = int.parse(m[2]!);
  final half = m[3]?.toLowerCase().replaceAll('.', '');
  if (half != null && (hour < 1 || hour > 12)) return null;
  if (half == 'pm' && hour < 12) hour += 12;
  if (half == 'am' && hour == 12) hour = 0;
  return hour > 23 || minute > 59 ? null : (hour, minute);
}

/// "₹1,200", "1,200.50", "45/-", "(500)", "-500", "500 Dr" as signed paise:
/// below zero for a minus, brackets or "Dr". Null when it is not an amount,
/// has more than 2 decimals or is too big.
int? parseSignedAmount(String text) {
  var t = text.trim();
  final tail = RegExp(r'\b(dr|cr|debit|credit)\.?$', caseSensitive: false);
  final marked = tail.firstMatch(t)?.group(1)!.toLowerCase();
  t = t.replaceFirst(tail, '').trim();
  var negative = false;
  if (t.startsWith('(') && t.endsWith(')')) {
    negative = true;
    t = t.substring(1, t.length - 1);
  }
  t = t
      .replaceAll(RegExp(r'₹|rs\.?|/-$|,|\s', caseSensitive: false), '')
      .replaceFirst('−', '-');
  if (t.startsWith('-')) {
    negative = true;
    t = t.substring(1);
  } else if (t.startsWith('+')) {
    t = t.substring(1);
  }
  final paise = parseRupees(t);
  if (paise == null) return null;
  if (marked == 'dr' || marked == 'debit') return -paise;
  if (marked == 'cr' || marked == 'credit') return paise;
  return negative ? -paise : paise;
}

/// The words of an In/Out column. True for income, null when unclear.
bool? parseType(String text) {
  final t = text.toLowerCase().trim();
  const income = {
    'in', 'cash in', 'cashin', 'credit', 'cr', 'received', 'receive', //
    'income', 'deposit', 'receipt', '+', 'plus', 'jama', 'آمدنی',
  };
  const expense = {
    'out', 'cash out', 'cashout', 'debit', 'dr', 'paid', 'pay', 'expense', //
    'withdrawal', 'withdraw', 'payment', '-', '−', 'minus', 'kharch', 'naam',
    'خرچ',
  };
  if (income.contains(t)) return true;
  if (expense.contains(t)) return false;
  return null;
}

/// Total lines (as at the end of this app's own export) are not entries.
const _totalNames = {
  'total', 'total income', 'total expense', 'balance', 'net', //
  'grand total', 'کل آمدنی', 'کل خرچ', 'بیلنس',
};

/// Turns the file's rows into entries, using one [ImportField] per column.
/// [from] is the first row after the column names. Empty and total rows are
/// left out.
List<ImportRow> readRows(
  List<List<String>> rows,
  List<ImportField> mapping, {
  required int from,
}) {
  final out = <ImportRow>[];
  for (var i = from; i < rows.length; i++) {
    final cells = rows[i];
    if (cells.every((c) => c.trim().isEmpty)) continue;
    String cell(ImportField field) {
      final c = mapping.indexOf(field);
      return c < 0 || c >= cells.length ? '' : cells[c].trim();
    }

    final row = ImportRow(i + 1)
      ..day = parseDate(cell(ImportField.date))
      ..description = cell(ImportField.description)
      ..notes = cell(ImportField.notes);
    if (row.day == null &&
        cells.any((c) => _totalNames.contains(c.trim().toLowerCase()))) {
      continue;
    }
    final time =
        parseTime(cell(ImportField.time)) ?? parseTime(cell(ImportField.date));
    row.hour = time?.$1 ?? 0;
    row.minute = time?.$2 ?? 0;

    if (mapping.contains(ImportField.income) ||
        mapping.contains(ImportField.expense)) {
      final inText = cell(ImportField.income);
      final outText = cell(ImportField.expense);
      final paidIn = parseSignedAmount(inText)?.abs() ?? 0;
      final paidOut = parseSignedAmount(outText)?.abs() ?? 0;
      // Both filled, or one that cannot be read: it is not clear.
      final unreadable =
          (inText.isNotEmpty && parseSignedAmount(inText) == null) ||
          (outText.isNotEmpty && parseSignedAmount(outText) == null);
      if (!unreadable && (paidIn == 0) != (paidOut == 0)) {
        row.income = paidIn > 0;
        row.paise = paidIn > 0 ? paidIn : paidOut;
      }
    } else {
      final signed = parseSignedAmount(cell(ImportField.amount));
      if (signed != null && signed != 0) {
        row.paise = signed.abs();
        row.income = mapping.contains(ImportField.type)
            ? parseType(cell(ImportField.type))
            : signed > 0;
      }
    }
    out.add(row);
  }
  return out;
}

/// Marks the rows that need a look and those already in the account. An entry
/// is skipped as many times as it is already there: two equal lines in the
/// file and one in the app means one is new.
void checkRows(List<ImportRow> rows, List<Entry> existing) {
  final here = <String, int>{};
  for (final e in existing) {
    final key = _sameAs(e.at, e.income, e.paise, e.description, e.notes);
    here[key] = (here[key] ?? 0) + 1;
  }
  for (final r in rows) {
    if (r.problem != null) {
      r.status = RowStatus.needsLook;
      continue;
    }
    final key = _sameAs(r.day!, r.income!, r.paise!, r.description, r.notes);
    final n = here[key] ?? 0;
    if (n > 0) here[key] = n - 1;
    r.status = n > 0 ? RowStatus.duplicate : RowStatus.ready;
  }
}

/// Adds the ready rows to the account, all or none, and says how many. They
/// are checked again inside, so nothing can come in twice.
Future<int> importRows(
  Database db,
  int account,
  List<ImportRow> rows,
  DateTime now,
) async {
  checkRows(rows, await listEntries(db, account, null));
  final ready = rows.where((r) => r.status == RowStatus.ready).toList();
  await db.transaction((txn) async {
    final batch = txn.batch();
    for (final r in ready) {
      batch.insert('entries', {
        'account_id': account,
        'type': r.income! ? 'in' : 'out',
        'amount_paise': r.paise,
        'at': r.at.millisecondsSinceEpoch,
        'description': r.description,
        'notes': r.notes,
        'created': now.millisecondsSinceEpoch,
        'changed': now.millisecondsSinceEpoch,
      });
    }
    await batch.commit(noResult: true);
    for (final income in [true, false]) {
      await keepNames(txn, income, [
        for (final r in ready)
          if (r.income == income) r.description,
      ]);
    }
  });
  return ready.length;
}
