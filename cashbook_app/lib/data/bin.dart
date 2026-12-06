import 'package:sqflite/sqflite.dart';

import 'entries.dart';

/// The recycle bin, "Deleted Transactions" (spec §3.7). A deleted entry keeps
/// everything and only gets a date; no total, list or export counts it.
///
/// The two halves of a transfer always go to the bin, come back and are erased
/// together.
const binDays = 30;

/// [ids] and the other halves of any transfers among them, kept to those
/// whose bin state is [binned].
Future<List<int>> _withPartners(
  DatabaseExecutor db,
  Iterable<int> ids, {
  required bool binned,
}) async {
  final state = 'deleted_at IS ${binned ? 'NOT NULL' : 'NULL'}';
  final all = <int>{};
  for (final id in ids) {
    final rows = await db.rawQuery(
      'SELECT id FROM entries WHERE $state AND (id = ? OR transfer_id = '
      '(SELECT transfer_id FROM entries WHERE id = ?))',
      [id, id],
    );
    all.addAll(rows.map((r) => r['id']! as int));
  }
  return all.toList();
}

/// Moves entries to the bin, all or none.
Future<void> binEntries(Database db, Iterable<int> ids, DateTime now) =>
    db.transaction((txn) async {
      for (final id in await _withPartners(txn, ids, binned: false)) {
        await txn.update(
          'entries',
          {'deleted_at': now.millisecondsSinceEpoch},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });

/// An entry in the bin, with the name of its account.
typedef Binned = ({Entry entry, String account, DateTime deleted});

/// The latest deleted first.
Future<List<Binned>> listBin(Database db) async => [
  for (final r in await db.rawQuery(
    'SELECT e.*, a.name AS account_name FROM entries e '
    'JOIN accounts a ON a.id = e.account_id WHERE e.deleted_at IS NOT NULL '
    'ORDER BY e.deleted_at DESC, e.at DESC, e.id DESC',
  ))
    (
      entry: entryFromRow(r),
      account: r['account_name']! as String,
      deleted: DateTime.fromMillisecondsSinceEpoch(r['deleted_at']! as int),
    ),
];

/// Brings entries back. A deleted account comes back with them.
Future<void> restoreFromBin(Database db, Iterable<int> ids) =>
    db.transaction((txn) async {
      for (final id in await _withPartners(txn, ids, binned: true)) {
        await txn.rawUpdate(
          'UPDATE accounts SET deleted_at = NULL WHERE id = '
          '(SELECT account_id FROM entries WHERE id = ?)',
          [id],
        );
        await txn.update(
          'entries',
          {'deleted_at': null},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });

/// Erases binned entries for good. Returns their bill photos' file names;
/// removing those files is the caller's job.
Future<List<String>> deleteForever(Database db, Iterable<int> ids) =>
    db.transaction((txn) async {
      final photos = <String>[];
      for (final id in await _withPartners(txn, ids, binned: true)) {
        for (final row in await txn.query(
          'entry_photos',
          where: 'entry_id = ?',
          whereArgs: [id],
        )) {
          photos.add(row['file_path']! as String);
        }
        await txn.delete('entries', where: 'id = ?', whereArgs: [id]);
      }
      // A deleted account goes for good once nothing of it is left.
      await txn.rawDelete(
        'DELETE FROM accounts WHERE deleted_at IS NOT NULL AND NOT EXISTS '
        '(SELECT 1 FROM entries WHERE account_id = accounts.id)',
      );
      return photos;
    });

Future<List<String>> emptyBin(Database db) async => deleteForever(db, [
  for (final r in await db.query('entries', where: 'deleted_at IS NOT NULL'))
    r['id']! as int,
]);

/// Erases what has been in the bin for 30 days.
Future<List<String>> purgeBin(Database db, DateTime now) async =>
    deleteForever(db, [
      for (final r in await db.query(
        'entries',
        where: 'deleted_at IS NOT NULL AND deleted_at <= ?',
        whereArgs: [
          now.subtract(const Duration(days: binDays)).millisecondsSinceEpoch,
        ],
      ))
        r['id']! as int,
    ]);
