import 'package:sqflite/sqflite.dart';

import '../core/money.dart';
import '../core/period.dart';
import 'accounts.dart';
import 'bin.dart';
import 'cash_count.dart';
import 'categories.dart';
import 'entries.dart';
import 'repeats.dart';

/// How many of a day's entries the widgets can list.
const widgetLatest = 3;

/// How many rows and chips the widgets have room for.
const widgetRows = 3;
const widgetNames = 3;

String _signed(bool income, int paise) =>
    '${income ? '+' : '−'}${formatRupees(paise)}';

/// For the widgets that are not about one account's money: the last transfer,
/// the cash count, names to start an entry with, the bin and the repeats.
/// Android works out "in 2 days" itself, from the dates.
Future<Map<String, Object>> _others(Database db, bool amounts) async {
  // The newest transfer whose two accounts are both still there.
  final transfer = await db.rawQuery(
    'SELECT o.account_id AS f, a.name AS fn, i.account_id AS t, b.name AS tn '
    'FROM entries o JOIN entries i ON i.transfer_id = o.transfer_id '
    "AND i.type = 'in' "
    'JOIN accounts a ON a.id = o.account_id AND a.deleted_at IS NULL '
    'JOIN accounts b ON b.id = i.account_id AND b.deleted_at IS NULL '
    "WHERE o.type = 'out' AND o.deleted_at IS NULL AND i.deleted_at IS NULL "
    'ORDER BY o.created DESC, o.id DESC LIMIT 1',
  );

  final counts = await readCounts(db);
  final notes = [
    for (final v in noteValues)
      if ((counts[v] ?? 0) > 0) v,
  ];
  final counted = await countedAt();

  final bin = await listBin(db);
  // The soonest erased first.
  final soon = [...bin]..sort((a, b) => a.deleted.compareTo(b.deleted));
  String erased(Binned b) =>
      dayKey(b.deleted.add(const Duration(days: binDays)));

  final repeats = [
    for (final r in await listRepeats(db))
      if (!r.paused) r,
  ];

  return {
    if (transfer.isNotEmpty)
      'transfer': {
        'from': transfer.single['f']!,
        'fromName': transfer.single['fn']!,
        'to': transfer.single['t']!,
        'toName': transfer.single['tn']!,
      },
    'cash': {
      if (counted != null && notes.isNotEmpty)
        'counted': counted.millisecondsSinceEpoch,
      // How many notes there are would give the total away.
      'lines': [
        for (final v in notes)
          {
            'note': '₹$v',
            if (amounts) ...{
              'count': '${counts[v]}',
              'amount': formatRupees(v * counts[v]! * 100),
            },
          },
      ],
      if (amounts) 'total': formatRupees(cashTotal(counts)),
    },
    'names': [
      for (final income in [true, false])
        for (final name in await _usualNames(db, income))
          {'name': name, 'income': income},
    ],
    // Every erase date, so the count stays right as days go by.
    'binDates': [for (final b in soon) erased(b)],
    'bin': [
      for (final b in soon.take(widgetRows * 3))
        {
          'words': entryDetails(b.entry),
          'income': b.entry.income,
          'erased': erased(b),
          if (amounts) 'amount': _signed(b.entry.income, b.entry.paise),
        },
    ],
    // Every repeat's day, for the "due tomorrow" notification.
    'repeatDays': [
      for (final r in repeats) {'words': r.description, 'next': dayKey(r.next)},
    ],
    'repeats': [
      for (final r in repeats.take(widgetRows))
        {
          'words': r.description,
          'income': r.income,
          'next': dayKey(r.next),
          'every': switch (r.every) {
            Every.day => 'daily',
            Every.week => 'weekly',
            Every.month => 'monthly',
          },
          if (amounts) 'amount': _signed(r.income, r.paise),
        },
    ],
  };
}

/// The saved names he uses most, of one kind; then the rest in their order.
Future<List<String>> _usualNames(Database db, bool income) async {
  final used = {
    for (final r in await db.rawQuery(
      'SELECT description, COUNT(*) AS n FROM entries WHERE type = ? '
      'AND deleted_at IS NULL GROUP BY description',
      [income ? 'in' : 'out'],
    ))
      r['description']! as String: r['n']! as int,
  };
  final saved = (await listCategories(db, income)).indexed.toList()
    ..sort((a, b) {
      final more = (used[b.$2.name] ?? 0).compareTo(used[a.$2.name] ?? 0);
      return more != 0 ? more : a.$1.compareTo(b.$1);
    });
  // "Other" says nothing on a button unless he really uses it.
  return [
    for (final (_, c) in saved)
      if (c.name != 'Other' || used.containsKey(c.name)) c.name,
  ].take(widgetNames).toList();
}

/// Each account's month, for this month and later ones that have entries.
Future<Map<String, Object>> _summaries(Database db, DateTime monthStart) async {
  final later = await db.query(
    'entries',
    columns: ['at'],
    where: 'deleted_at IS NULL AND at >= ?',
    whereArgs: [monthStart.millisecondsSinceEpoch],
  );
  final months = <DateTime>{monthStart};
  for (final row in later) {
    final at = DateTime.fromMillisecondsSinceEpoch(row['at']! as int);
    months.add(DateTime(at.year, at.month));
  }
  return {
    for (final month in months)
      monthKey(month): {
        // The same figures as the Account Summary screen's.
        for (final a in await accountSummary(db, (
          month,
          DateTime(month.year, month.month + 1),
        )))
          '${a.id}': {
            'in': '+${formatRupees(a.income)}',
            'out': '−${formatRupees(a.expense)}',
          },
      },
  };
}

String _two(int n) => '$n'.padLeft(2, '0');

/// "2026-12", the key of a month. Android makes the same one.
String monthKey(DateTime d) => '${d.year}-${_two(d.month)}';

/// "2026-12-01", the key of a day.
String dayKey(DateTime d) => '${monthKey(d)}-${_two(d.day)}';

/// What the home screen widgets show, for the account used last.
///
/// The app is not running when a day or a month ends, so this holds this month
/// and today, and any later ones that already have entries; Android picks by
/// the date. A day or month that is not here has no entries.
///
/// "marks" says which days had income ("i") and expense ("o"), for the calendar
/// widgets, from the start of this month or of this week, whichever is first.
/// "accounts" and "summary" are every account's balance on All, and its month
/// as in Account Summary.
///
/// The amounts are written out here, by the same code as the app's own screens,
/// and are left out altogether unless [amounts] is true.
Future<Map<String, Object>> widgetData(
  Database db,
  DateTime now, {
  required bool amounts,
}) async {
  final accounts = await listAccounts(db);
  final last = await readLastAccount();
  final account = accounts.firstWhere(
    (a) => a.id == last,
    orElse: () => accounts.first,
  );
  final today = DateTime(now.year, now.month, now.day);
  final monthStart = DateTime(now.year, now.month);
  // The week widget's Saturday can be in the month before.
  final weekStart = Period(PeriodKind.week, now).range!.$1;
  final from = weekStart.isBefore(monthStart) ? weekStart : monthStart;
  final recent = await listEntries(db, account.id, (from, DateTime(9999)));
  final entries = [
    for (final e in recent)
      if (!e.at.isBefore(monthStart)) e,
  ];
  final marked = <String, Set<String>>{};
  for (final e in recent) {
    (marked[dayKey(e.at)] ??= {}).add(e.income ? 'i' : 'o');
  }

  Map<String, Object> sums(List<Entry> of) {
    final t = totals(of);
    return {
      if (amounts) ...{
        'in': '+${formatRupees(t.income)}',
        'out': '−${formatRupees(t.expense)}',
        'balance': formatRupees(t.income - t.expense),
      },
    };
  }

  final months = <String, List<Entry>>{monthKey(now): []};
  final days = <String, List<Entry>>{dayKey(now): []};
  for (final e in entries) {
    (months[monthKey(e.at)] ??= []).add(e);
    if (!e.at.isBefore(today)) (days[dayKey(e.at)] ??= []).add(e);
  }
  return {
    'account': account.name,
    'show': amounts,
    // Only whose balance is below zero, never how much.
    'below': [
      for (final a in accounts)
        if (a.balancePaise < 0) a.name,
    ],
    'marks': {
      for (final m in marked.entries)
        m.key:
            '${m.value.contains('i') ? 'i' : ''}'
            '${m.value.contains('o') ? 'o' : ''}',
    },
    'accounts': [
      for (final a in accounts)
        {
          'id': a.id,
          'name': a.name,
          if (amounts) 'balance': formatRupees(a.balancePaise),
        },
    ],
    if (amounts) 'summary': await _summaries(db, monthStart),
    ...await _others(db, amounts),
    'months': {for (final m in months.entries) m.key: sums(m.value)},
    'days': {
      for (final d in days.entries)
        d.key: {
          ...sums(d.value),
          'count': d.value.length,
          // Newest first, as listEntries gives them.
          'latest': [
            for (final e in d.value.take(widgetLatest))
              {
                'words': entryDetails(e),
                'time': clockTime(e.at),
                'income': e.income,
                if (amounts)
                  'amount': '${e.income ? '+' : '−'}${formatRupees(e.paise)}',
              },
          ],
        },
    },
  };
}
