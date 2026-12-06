import 'dart:math';

import 'package:sqflite/sqflite.dart';

/// Repeat entries (spec §3.8): an entry that is added by itself each day, week
/// or month. The app adds what has fallen due when it is open; each one is
/// dated the day it was due.

enum Every { day, week, month }

/// What he chose on the entry screen; [monthDay] counts only for months.
typedef RepeatChoice = ({Every every, int monthDay});

typedef Repeat = ({
  int id,
  int account,
  String accountName,
  bool income,
  int paise,
  String description,
  String notes,
  Every every,
  int monthDay,

  /// The next one to be added.
  DateTime next,
  bool paused,
});

/// The most of one repeat added in one go; the rest follow the next time.
const _mostAtOnce = 400;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// Day [day] of that month, or its last day if it is shorter; at [time].
DateTime _onDay(int year, int month, int day, DateTime time) {
  final last = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, min(day, last), time.hour, time.minute);
}

/// The one after [at].
DateTime nextAfter(DateTime at, Every every, int monthDay) => switch (every) {
  Every.day => DateTime(at.year, at.month, at.day + 1, at.hour, at.minute),
  Every.week => DateTime(at.year, at.month, at.day + 7, at.hour, at.minute),
  Every.month => _onDay(at.year, at.month + 1, monthDay, at),
};

/// [next], moved on until it is not before today. Days gone by are never
/// filled in just because a repeat was made, changed or switched on again.
DateTime _notPast(DateTime next, Every every, int monthDay, DateTime now) {
  var at = next;
  while (_day(at).isBefore(_day(now))) {
    at = nextAfter(at, every, monthDay);
  }
  return at;
}

/// The first one after the entry he typed, dated [start].
DateTime firstRepeat(DateTime start, RepeatChoice choice, DateTime now) {
  var next = nextAfter(start, choice.every, choice.monthDay);
  if (choice.every == Every.month) {
    // A later day of the same month counts: typed on the 1st, repeats on
    // the 5th.
    final same = _onDay(start.year, start.month, choice.monthDay, start);
    if (_day(same).isAfter(_day(start))) next = same;
  }
  return _notPast(next, choice.every, choice.monthDay, now);
}

Map<String, Object?> _row({
  required bool income,
  required int paise,
  required String description,
  required String notes,
  required RepeatChoice choice,
  required DateTime next,
  required DateTime now,
}) => {
  'type': income ? 'in' : 'out',
  'amount_paise': paise,
  'description': description.trim(),
  'notes': notes.trim(),
  'every': choice.every.name,
  'month_day': choice.monthDay,
  'next_at': next.millisecondsSinceEpoch,
  'changed': now.millisecondsSinceEpoch,
};

/// Starts a repeat of the entry dated [start], which has just been saved.
Future<int> addRepeat(
  DatabaseExecutor db, {
  required int account,
  required bool income,
  required int paise,
  required String description,
  required String notes,
  required RepeatChoice choice,
  required DateTime start,
  required DateTime now,
}) => db.insert('repeats', {
  ..._row(
    income: income,
    paise: paise,
    description: description,
    notes: notes,
    choice: choice,
    next: firstRepeat(start, choice, now),
    now: now,
  ),
  'account_id': account,
  'created': now.millisecondsSinceEpoch,
});

/// Changes repeat [id]; the entries it has made stay as they are. A [next]
/// that has gone by moves on to the first one from today.
Future<void> updateRepeat(
  Database db,
  int id, {
  required bool income,
  required int paise,
  required String description,
  required String notes,
  required RepeatChoice choice,
  required DateTime next,
  required DateTime now,
}) => db.update(
  'repeats',
  _row(
    income: income,
    paise: paise,
    description: description,
    notes: notes,
    choice: choice,
    next: _notPast(next, choice.every, choice.monthDay, now),
    now: now,
  ),
  where: 'id = ?',
  whereArgs: [id],
);

/// Pauses or restarts. Nothing is added for the days it was paused.
Future<void> setRepeatPaused(Database db, int id, bool paused, DateTime now) =>
    db.transaction((txn) async {
      final rows = await txn.query('repeats', where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) return;
      final r = rows.single;
      await txn.update(
        'repeats',
        {
          'paused': paused ? 1 : 0,
          if (!paused)
            'next_at': _notPast(
              DateTime.fromMillisecondsSinceEpoch(r['next_at']! as int),
              Every.values.byName(r['every']! as String),
              r['month_day']! as int,
              now,
            ).millisecondsSinceEpoch,
          'changed': now.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });

/// The entries it made stay.
Future<void> deleteRepeat(Database db, int id) =>
    db.delete('repeats', where: 'id = ?', whereArgs: [id]);

Repeat _fromRow(Map<String, Object?> r) => (
  id: r['id']! as int,
  account: r['account_id']! as int,
  accountName: r['account_name']! as String,
  income: r['type'] == 'in',
  paise: r['amount_paise']! as int,
  description: r['description']! as String,
  notes: r['notes']! as String,
  every: Every.values.byName(r['every']! as String),
  monthDay: r['month_day']! as int,
  next: DateTime.fromMillisecondsSinceEpoch(r['next_at']! as int),
  paused: r['paused'] == 1,
);

/// Those of accounts that are not deleted: the running ones first, soonest
/// first.
Future<List<Repeat>> listRepeats(Database db) async => [
  for (final r in await db.rawQuery(
    'SELECT r.*, a.name AS account_name FROM repeats r '
    'JOIN accounts a ON a.id = r.account_id WHERE a.deleted_at IS NULL '
    'ORDER BY r.paused, r.next_at, r.id',
  ))
    _fromRow(r),
];

/// Adds every entry that has fallen due, today's included, and says how many.
/// All in one go, so running it twice never adds anything twice.
Future<int> runRepeats(Database db, DateTime now) =>
    db.transaction((txn) async {
      final rows = await txn.rawQuery(
        'SELECT r.*, a.name AS account_name FROM repeats r '
        'JOIN accounts a ON a.id = r.account_id '
        'WHERE a.deleted_at IS NULL AND r.paused = 0 AND r.next_at < ?',
        [DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch],
      );
      var added = 0;
      for (final repeat in rows.map(_fromRow)) {
        var at = repeat.next;
        for (var i = 0; i < _mostAtOnce && !_day(at).isAfter(_day(now)); i++) {
          await txn.insert('entries', {
            'account_id': repeat.account,
            'type': repeat.income ? 'in' : 'out',
            'amount_paise': repeat.paise,
            'at': at.millisecondsSinceEpoch,
            'description': repeat.description,
            'notes': repeat.notes,
            'created': now.millisecondsSinceEpoch,
            'changed': now.millisecondsSinceEpoch,
            'repeat_id': repeat.id,
          });
          added++;
          at = nextAfter(at, repeat.every, repeat.monthDay);
        }
        await txn.update(
          'repeats',
          {'next_at': at.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [repeat.id],
        );
      }
      return added;
    });
