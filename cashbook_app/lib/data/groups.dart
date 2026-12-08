import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

/// A group of accounts for Account Summary. An account is in one group at most.
typedef Group = ({int id, String name, List<int> accountIds});

/// In the order he put them; each lists its accounts that are not deleted.
Future<List<Group>> listGroups(Database db) async {
  final members = await db.query(
    'accounts',
    columns: ['id', 'group_id'],
    where: 'deleted_at IS NULL AND group_id IS NOT NULL',
    orderBy: 'sort_order, id',
  );
  return [
    for (final g in await db.query('account_groups', orderBy: 'sort_order, id'))
      (
        id: g['id']! as int,
        name: g['name']! as String,
        accountIds: [
          for (final m in members)
            if (m['group_id'] == g['id']) m['id']! as int,
        ],
      ),
  ];
}

/// Puts exactly [accountIds] in the group; they leave any other group.
Future<void> _setMembers(
  DatabaseExecutor db,
  int group,
  List<int> accountIds,
) async {
  await db.update(
    'accounts',
    {'group_id': null},
    where: 'group_id = ?',
    whereArgs: [group],
  );
  for (final id in accountIds) {
    await db.update(
      'accounts',
      {'group_id': group},
      where: 'id = ?',
      whereArgs: [id],
    );
  }
}

/// Adds a group at the end of the list.
Future<int> addGroup(Database db, String name, List<int> accountIds) =>
    db.transaction((txn) async {
      final id = await txn.rawInsert(
        'INSERT INTO account_groups (name, sort_order) '
        'SELECT ?, COALESCE(MAX(sort_order), -1) + 1 FROM account_groups',
        [name.trim()],
      );
      await _setMembers(txn, id, accountIds);
      return id;
    });

Future<void> saveGroup(
  Database db,
  int id,
  String name,
  List<int> accountIds,
) => db.transaction((txn) async {
  await txn.update(
    'account_groups',
    {'name': name.trim()},
    where: 'id = ?',
    whereArgs: [id],
  );
  await _setMembers(txn, id, accountIds);
});

/// Only the group goes: its accounts and their entries stay as they are.
Future<void> deleteGroup(Database db, int id) => db.transaction((txn) async {
  await txn.update(
    'accounts',
    {'group_id': null},
    where: 'group_id = ?',
    whereArgs: [id],
  );
  await txn.delete('account_groups', where: 'id = ?', whereArgs: [id]);
});

/// Saves the order: [ids] first to last.
Future<void> orderGroups(Database db, List<int> ids) =>
    db.transaction((txn) async {
      for (final (i, id) in ids.indexed) {
        await txn.update(
          'account_groups',
          {'sort_order': i},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    });

/// Which groups he left open in Account Summary, kept on the phone.
const _openKey = 'open_groups';

Future<Set<int>> readOpenGroups() async => {
  for (final id
      in (await const FlutterSecureStorage().read(key: _openKey) ?? '').split(
        ',',
      ))
    ?int.tryParse(id),
};

Future<void> saveOpenGroups(Set<int> ids) =>
    const FlutterSecureStorage().write(key: _openKey, value: ids.join(','));
