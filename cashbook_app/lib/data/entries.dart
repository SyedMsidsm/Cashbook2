import 'package:sqflite/sqflite.dart';

import 'categories.dart';
import 'repeats.dart';

/// One income or expense.
typedef Entry = ({
  int id,
  bool income,
  int paise,
  DateTime at,
  String description,
  String notes,

  /// Set on the two halves of a transfer.
  int? transfer,

  /// Set on an entry that a repeat added.
  int? repeat,
});

Entry entryFromRow(Map<String, Object?> r) => (
  id: r['id']! as int,
  income: r['type'] == 'in',
  paise: r['amount_paise']! as int,
  at: DateTime.fromMillisecondsSinceEpoch(r['at']! as int),
  description: r['description']! as String,
  notes: r['notes']! as String,
  transfer: r['transfer_id'] as int?,
  repeat: r['repeat_id'] as int?,
);

/// An account's entries, newest first. [range] is from its first moment up to,
/// but not including, its second; null means all of them.
Future<List<Entry>> listEntries(
  Database db,
  int account,
  (DateTime, DateTime)? range,
) async {
  final rows = await db.query(
    'entries',
    // Deleted ones never count.
    where:
        'account_id = ? AND deleted_at IS NULL'
        '${range == null ? '' : ' AND at >= ? AND at < ?'}',
    whereArgs: [
      account,
      if (range != null) ...[
        range.$1.millisecondsSinceEpoch,
        range.$2.millisecondsSinceEpoch,
      ],
    ],
    orderBy: 'at DESC, id DESC',
  );
  return rows.map(entryFromRow).toList();
}

/// "Description - Notes", with whichever of the two there is.
String entryDetails(Entry e) =>
    [e.description, e.notes].where((s) => s.isNotEmpty).join(' - ');

/// The entries whose details hold the typed text; capitals are ignored.
List<Entry> matching(List<Entry> entries, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return entries;
  return [
    for (final e in entries)
      if (entryDetails(e).toLowerCase().contains(q)) e,
  ];
}

/// Every total on screen comes from here, in whole paise.
({int income, int expense}) totals(Iterable<Entry> entries) {
  var income = 0;
  var expense = 0;
  for (final e in entries) {
    if (e.income) {
      income += e.paise;
    } else {
      expense += e.paise;
    }
  }
  return (income: income, expense: expense);
}

// Old searches: up to 20 are kept, the newest 5 that match are shown.

const searchesKept = 20;
const searchesShown = 5;

/// Newest first.
Future<List<String>> oldSearches(Database db) async => [
  for (final r in await db.query(
    'search_history',
    orderBy: 'last_used DESC, rowid DESC',
  ))
    r['text']! as String,
];

/// Those of [all] to show under the box when [typed] is in it.
List<String> searchesToShow(List<String> all, String typed) {
  final q = typed.trim().toLowerCase();
  return all
      .where((s) => s.toLowerCase().contains(q) && s.toLowerCase() != q)
      .take(searchesShown)
      .toList();
}

/// The same search again moves to the top; the oldest drop off.
Future<void> rememberSearch(Database db, String text, DateTime when) async {
  final search = text.trim();
  if (search.isEmpty) return;
  await db.transaction((txn) async {
    await txn.delete(
      'search_history',
      where: 'lower(text) = lower(?)',
      whereArgs: [search],
    );
    await txn.insert('search_history', {
      'text': search,
      'last_used': when.millisecondsSinceEpoch,
    });
    await txn.rawDelete(
      'DELETE FROM search_history WHERE rowid NOT IN (SELECT rowid FROM '
      'search_history ORDER BY last_used DESC, rowid DESC LIMIT ?)',
      [searchesKept],
    );
  });
}

Future<void> forgetSearch(Database db, String text) =>
    db.delete('search_history', where: 'text = ?', whereArgs: [text]);

// Writing entries (spec §3.3).

/// One line of "Add Items".
typedef Item = ({String name, int paise});

int itemsTotal(List<Item> items) => items.fold(0, (sum, i) => sum + i.paise);

/// The item lines and the bill photos' file names of one entry.
Future<({List<Item> items, List<String> photos})> entryExtras(
  Database db,
  int entry,
) async {
  Future<List<Map<String, Object?>>> of(String table) =>
      db.query(table, where: 'entry_id = ?', whereArgs: [entry], orderBy: 'id');
  return (
    items: [
      for (final r in await of('entry_items'))
        (name: r['name']! as String, paise: r['amount_paise']! as int),
    ],
    photos: [
      for (final r in await of('entry_photos')) r['file_path']! as String,
    ],
  );
}

/// Adds an entry, or changes entry [id]. Everything is saved or nothing is.
Future<int> saveEntry(
  Database db, {
  int? id,
  required int account,
  required bool income,
  required int paise,
  required DateTime at,
  required String description,
  required String notes,
  required List<Item> items,
  required List<String> photos,
  required DateTime now,

  /// Makes a new entry repeat. Ignored when changing one.
  RepeatChoice? repeat,
}) => db.transaction((txn) async {
  final row = {
    'account_id': account,
    'type': income ? 'in' : 'out',
    'amount_paise': paise,
    'at': at.millisecondsSinceEpoch,
    'description': description.trim(),
    'notes': notes.trim(),
    'changed': now.millisecondsSinceEpoch,
  };
  final int entry;
  // A name he has deleted must not come back just because an old entry that
  // uses it was saved again.
  var newName = true;
  if (id == null) {
    entry = await txn.insert('entries', {
      ...row,
      'created': now.millisecondsSinceEpoch,
    });
    // With the entry, or not at all.
    if (repeat != null) {
      await addRepeat(
        txn,
        account: account,
        income: income,
        paise: paise,
        description: description,
        notes: notes,
        choice: repeat,
        start: at,
        now: now,
      );
    }
  } else {
    entry = id;
    final before = await txn.query('entries', where: 'id = ?', whereArgs: [id]);
    newName =
        before.isEmpty ||
        before.first['description'] != description.trim() ||
        before.first['type'] != row['type'];
    final found = await txn.update(
      'entries',
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (found != 1) throw StateError('Entry $id is gone');
    for (final table in ['entry_items', 'entry_photos']) {
      await txn.delete(table, where: 'entry_id = ?', whereArgs: [id]);
    }
  }
  // A new name is saved, to be suggested next time.
  if (newName) await keepNames(txn, income, [description]);
  for (final item in items) {
    await txn.insert('entry_items', {
      'entry_id': entry,
      'name': item.name,
      'amount_paise': item.paise,
    });
  }
  for (final photo in photos) {
    await txn.insert('entry_photos', {'entry_id': entry, 'file_path': photo});
  }
  return entry;
});

/// What "Description / Category" offers: that type's saved names.
Future<List<String>> descriptionSuggestions(Database db, bool income) async => [
  for (final c in await listCategories(db, income)) c.name,
];

/// What the notes box offers: notes he wrote before, the newest first, each
/// once.
Future<List<String>> noteSuggestions(Database db) async => [
  for (final r in await db.rawQuery(
    "SELECT notes FROM entries WHERE notes <> '' AND deleted_at IS NULL "
    'GROUP BY notes ORDER BY MAX(id) DESC LIMIT 100',
  ))
    r['notes']! as String,
];
