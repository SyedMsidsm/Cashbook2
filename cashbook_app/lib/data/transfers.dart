import 'package:sqflite/sqflite.dart';

/// A transfer between two accounts (spec §3.7): an expense in one and an
/// income in the other, tied by the same transfer id.
typedef Transfer = ({
  int id,
  int from,
  int to,
  int paise,
  DateTime at,
  String notes,
});

/// The transfer [id], or null unless both halves are there and not deleted.
Future<Transfer?> loadTransfer(Database db, int id) async {
  final rows = await db.query(
    'entries',
    where: 'transfer_id = ? AND deleted_at IS NULL',
    whereArgs: [id],
  );
  if (rows.length != 2) return null;
  final out = rows.firstWhere((r) => r['type'] == 'out');
  final into = rows.firstWhere((r) => r['type'] == 'in');
  return (
    id: id,
    from: out['account_id']! as int,
    to: into['account_id']! as int,
    paise: out['amount_paise']! as int,
    at: DateTime.fromMillisecondsSinceEpoch(out['at']! as int),
    notes: out['notes']! as String,
  );
}

/// Makes a new transfer, or changes both halves of transfer [id]. All or
/// nothing. [outWords] and [inWords] are the two descriptions.
Future<void> saveTransfer(
  Database db, {
  int? id,
  required int from,
  required int to,
  required int paise,
  required DateTime at,
  required String notes,
  required String outWords,
  required String inWords,
  required DateTime now,
}) {
  if (from == to) throw ArgumentError('the two accounts must differ');
  if (paise <= 0) throw ArgumentError('nothing to transfer');
  return db.transaction((txn) async {
    int? link = id;
    for (final (type, account, words) in [
      ('out', from, outWords),
      ('in', to, inWords),
    ]) {
      final row = {
        'account_id': account,
        'type': type,
        'amount_paise': paise,
        'at': at.millisecondsSinceEpoch,
        'description': words,
        'notes': notes.trim(),
        'changed': now.millisecondsSinceEpoch,
      };
      if (id == null) {
        final made = await txn.insert('entries', {
          ...row,
          'created': now.millisecondsSinceEpoch,
          'transfer_id': link,
        });
        // The first half's own number names the pair.
        if (link == null) {
          link = made;
          await txn.update(
            'entries',
            {'transfer_id': made},
            where: 'id = ?',
            whereArgs: [made],
          );
        }
      } else {
        final changed = await txn.update(
          'entries',
          row,
          where: 'transfer_id = ? AND type = ? AND deleted_at IS NULL',
          whereArgs: [id, type],
        );
        if (changed != 1) throw StateError('Transfer $id is not whole');
      }
    }
  });
}
