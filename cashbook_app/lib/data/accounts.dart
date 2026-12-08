import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

/// One account (book), with its balance on "All" (spec §5).
typedef Account = ({int id, String name, int balancePaise, int entries});

Future<List<Account>> listAccounts(Database db) async {
  final rows = await db.rawQuery('''
    SELECT a.id, a.name, COUNT(e.id) AS entries,
      COALESCE(SUM(CASE e.type WHEN 'in' THEN e.amount_paise
        ELSE -e.amount_paise END), 0) AS balance
    FROM accounts a
    LEFT JOIN entries e ON e.account_id = a.id AND e.deleted_at IS NULL
    WHERE a.deleted_at IS NULL
    GROUP BY a.id ORDER BY a.sort_order, a.id''');
  return [
    for (final r in rows)
      (
        id: r['id']! as int,
        name: r['name']! as String,
        balancePaise: r['balance']! as int,
        entries: r['entries']! as int,
      ),
  ];
}

/// Adds an account at the end of the list.
Future<int> addAccount(Database db, String name) => db.rawInsert(
  'INSERT INTO accounts (name, sort_order, created) '
  'SELECT ?, COALESCE(MAX(sort_order), -1) + 1, ? FROM accounts',
  [name.trim(), DateTime.now().millisecondsSinceEpoch],
);

Future<void> renameAccount(Database db, int id, String name) => db.update(
  'accounts',
  {'name': name.trim()},
  where: 'id = ?',
  whereArgs: [id],
);

/// Deletes the account: its entries go to the bin, and the account stays
/// hidden while any of them is there, so that restoring one brings it back.
/// The last account is never deleted (spec §3.1): the answer is then false.
///
/// A transfer's half in another account stays there as an ordinary entry.
Future<bool> deleteAccount(Database db, int id, DateTime now) =>
    db.transaction((txn) async {
      final live = await txn.query('accounts', where: 'deleted_at IS NULL');
      if (live.length < 2 || !live.any((r) => r['id'] == id)) return false;
      // Its repeats stop. If the account comes back, they come back paused.
      await txn.update(
        'repeats',
        {'paused': 1},
        where: 'account_id = ?',
        whereArgs: [id],
      );
      await txn.rawUpdate(
        'UPDATE entries SET transfer_id = NULL WHERE transfer_id IN '
        '(SELECT transfer_id FROM entries WHERE account_id = ? '
        'AND deleted_at IS NULL AND transfer_id IS NOT NULL)',
        [id],
      );
      await txn.update(
        'entries',
        {'deleted_at': now.millisecondsSinceEpoch},
        where: 'account_id = ? AND deleted_at IS NULL',
        whereArgs: [id],
      );
      final left = await txn.query(
        'entries',
        where: 'account_id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (left.isEmpty) {
        await txn.delete('accounts', where: 'id = ?', whereArgs: [id]);
      } else {
        await txn.update(
          'accounts',
          {'deleted_at': now.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      return true;
    });

/// Each account's income and expense in a period, for Account Summary.
typedef Summary = ({int id, String name, int income, int expense});

Future<List<Summary>> accountSummary(
  Database db,
  (DateTime, DateTime)? range,
) async {
  final inRange = range == null ? '' : ' AND e.at >= ? AND e.at < ?';
  final rows = await db.rawQuery(
    '''
    SELECT a.id, a.name,
      COALESCE(SUM(CASE e.type WHEN 'in' THEN e.amount_paise END), 0) AS income,
      COALESCE(SUM(CASE e.type WHEN 'out' THEN e.amount_paise END), 0) AS expense
    FROM accounts a
    LEFT JOIN entries e
      ON e.account_id = a.id AND e.deleted_at IS NULL$inRange
    WHERE a.deleted_at IS NULL
    GROUP BY a.id ORDER BY a.sort_order, a.id''',
    [
      if (range != null) ...[
        range.$1.millisecondsSinceEpoch,
        range.$2.millisecondsSinceEpoch,
      ],
    ],
  );
  return [
    for (final r in rows)
      (
        id: r['id']! as int,
        name: r['name']! as String,
        income: r['income']! as int,
        expense: r['expense']! as int,
      ),
  ];
}

/// The app opens on the last account used (spec §3.1).
const _lastKey = 'last_account';

Future<int?> readLastAccount() async =>
    int.tryParse(await const FlutterSecureStorage().read(key: _lastKey) ?? '');

Future<void> saveLastAccount(int id) =>
    const FlutterSecureStorage().write(key: _lastKey, value: '$id');

/// An account's pin (null when not pinned; pinned ones go by this number), and
/// the color and icon he chose (numbers in `account_look.dart`).
typedef Look = ({int? pin, int? color, int? icon});

Future<Map<int, Look>> accountLooks(Database db) async => {
  for (final r in await db.query(
    'accounts',
    columns: ['id', 'pin_order', 'color', 'icon'],
    where: 'deleted_at IS NULL',
  ))
    r['id']! as int: (
      pin: r['pin_order'] as int?,
      color: r['color'] as int?,
      icon: r['icon'] as int?,
    ),
};

/// Pinned at the end of the pins, or unpinned.
Future<void> pinAccount(Database db, int id, {required bool pinned}) =>
    db.rawUpdate(
      pinned
          ? 'UPDATE accounts SET pin_order = '
                '(SELECT COALESCE(MAX(pin_order), -1) + 1 FROM accounts) '
                'WHERE id = ?'
          : 'UPDATE accounts SET pin_order = NULL WHERE id = ?',
      [id],
    );

Future<void> setLook(Database db, int id, {int? color, int? icon}) => db.update(
  'accounts',
  {'color': color, 'icon': icon},
  where: 'id = ?',
  whereArgs: [id],
);
