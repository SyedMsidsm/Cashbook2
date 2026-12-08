import 'package:sqflite/sqflite.dart';

import 'categories.dart';

/// The cash book's local database (spec §6). It lives on the phone only.
/// All money columns are whole paise.

/// The name of the one account there is on first open (spec §3.1).
const firstAccountName = 'Cashbook';

/// Sample category lists (spec §3.4); the owner can change them later.
const sampleIncomeCategories = ['Salary', 'Rent received', 'Gift', 'Other'];
const sampleExpenseCategories = [
  'Home rent',
  'Electricity',
  'Groceries',
  'Family',
  'Medical',
  'Other',
];

const _schema = [
  '''CREATE TABLE accounts (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    name TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    created INTEGER NOT NULL
  )''',
  '''CREATE TABLE entries (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    type TEXT NOT NULL CHECK (type IN ('in', 'out')),
    amount_paise INTEGER NOT NULL
      CHECK (typeof(amount_paise) = 'integer' AND amount_paise >= 0),
    at INTEGER NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    notes TEXT NOT NULL DEFAULT '',
    created INTEGER NOT NULL,
    changed INTEGER NOT NULL
  )''',
  'CREATE INDEX entries_by_account_time ON entries (account_id, at)',
  '''CREATE TABLE entry_items (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    amount_paise INTEGER NOT NULL CHECK (typeof(amount_paise) = 'integer')
  )''',
  '''CREATE TABLE entry_photos (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entry_id INTEGER NOT NULL REFERENCES entries(id) ON DELETE CASCADE,
    file_path TEXT NOT NULL
  )''',
  '''CREATE TABLE categories (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    type TEXT NOT NULL CHECK (type IN ('in', 'out')),
    name TEXT NOT NULL,
    sort_order INTEGER NOT NULL,
    UNIQUE (type, name)
  )''',
  '''CREATE TABLE search_history (
    text TEXT PRIMARY KEY,
    last_used INTEGER NOT NULL
  )''',
];

/// [factory] and [path] are for the tests; the app uses the phone's own.
Future<Database> openCashDb({DatabaseFactory? factory, String? path}) async {
  final f = factory ?? databaseFactory;
  return f.openDatabase(
    path ?? '${await f.getDatabasesPath()}/cashbook.db',
    options: OpenDatabaseOptions(
      version: 5,
      // Without this, deleting an account would leave its entries behind.
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _create(db, version);
        await _toVersion2(db);
        await _toVersion3(db);
        await _toVersion4(db);
        await _toVersion5(db);
      },
      onUpgrade: (db, from, to) async {
        if (from < 2) await _toVersion2(db);
        if (from < 3) await _toVersion3(db);
        if (from < 4) await _toVersion4(db);
        if (from < 5) await _toVersion5(db);
      },
    ),
  );
}

Future<void> _create(Database db, int version) async {
  final batch = db.batch();
  for (final sql in _schema) {
    batch.execute(sql);
  }
  batch.insert('accounts', {
    'name': firstAccountName,
    'sort_order': 0,
    'created': DateTime.now().millisecondsSinceEpoch,
  });
  for (final (type, names) in [
    ('in', sampleIncomeCategories),
    ('out', sampleExpenseCategories),
  ]) {
    for (final (i, name) in names.indexed) {
      batch.insert('categories', {'type': type, 'name': name, 'sort_order': i});
    }
  }
  await batch.commit(noResult: true);
}

/// Version 2 (step 6.5): the bin, transfers and the Cash Calculator. Nothing
/// already saved is changed or lost.
Future<void> _toVersion2(Database db) async {
  for (final sql in [
    // Empty unless the entry or the account is deleted.
    'ALTER TABLE accounts ADD COLUMN deleted_at INTEGER',
    'ALTER TABLE entries ADD COLUMN deleted_at INTEGER',
    // The same number on the two halves of a transfer.
    'ALTER TABLE entries ADD COLUMN transfer_id INTEGER',
    '''CREATE TABLE cash_count (
      value INTEGER PRIMARY KEY,
      count INTEGER NOT NULL CHECK (typeof(count) = 'integer' AND count >= 0)
    )''',
  ]) {
    await db.execute(sql);
  }
  // What was typed before joins the saved names, so it is still suggested.
  await keepPastNames(db);
}

/// Version 3: repeat entries. Nothing already saved is changed or lost.
Future<void> _toVersion3(Database db) async {
  for (final sql in [
    // Set only on an entry that a repeat added.
    'ALTER TABLE entries ADD COLUMN repeat_id INTEGER',
    '''CREATE TABLE repeats (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
      type TEXT NOT NULL CHECK (type IN ('in', 'out')),
      amount_paise INTEGER NOT NULL
        CHECK (typeof(amount_paise) = 'integer' AND amount_paise > 0),
      description TEXT NOT NULL DEFAULT '',
      notes TEXT NOT NULL DEFAULT '',
      every TEXT NOT NULL CHECK (every IN ('day', 'week', 'month')),
      month_day INTEGER NOT NULL CHECK (month_day BETWEEN 1 AND 31),
      next_at INTEGER NOT NULL CHECK (typeof(next_at) = 'integer'),
      paused INTEGER NOT NULL DEFAULT 0,
      created INTEGER NOT NULL,
      changed INTEGER NOT NULL
    )''',
  ]) {
    await db.execute(sql);
  }
}

/// Version 4: groups of accounts for Account Summary. Nothing already saved is
/// changed or lost; an account with no group simply has none.
Future<void> _toVersion4(Database db) async {
  for (final sql in [
    'ALTER TABLE accounts ADD COLUMN group_id INTEGER',
    '''CREATE TABLE account_groups (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL,
      sort_order INTEGER NOT NULL
    )''',
  ]) {
    await db.execute(sql);
  }
}

/// Version 5: pinned accounts, and a color and icon for each. All empty until
/// he chooses; nothing already saved is changed or lost.
Future<void> _toVersion5(Database db) async {
  for (final column in ['pin_order', 'color', 'icon']) {
    await db.execute('ALTER TABLE accounts ADD COLUMN $column INTEGER');
  }
}
