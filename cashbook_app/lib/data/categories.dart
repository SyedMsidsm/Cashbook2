import 'package:sqflite/sqflite.dart';

/// The saved names, "Transaction names" (spec §3.7): two lists that the entry
/// screen suggests. Changing them never changes entries.
typedef Category = ({int id, String name});

String _type(bool income) => income ? 'in' : 'out';

Future<List<Category>> listCategories(Database db, bool income) async => [
  for (final r in await db.query(
    'categories',
    where: 'type = ?',
    whereArgs: [_type(income)],
    orderBy: 'sort_order, id',
  ))
    (id: r['id']! as int, name: r['name']! as String),
];

/// Adds [name] at the end, or renames category [id]. False if that list
/// already has the name (capitals don't matter): nothing changes then.
Future<bool> saveCategory(Database db, bool income, String name, {int? id}) =>
    db.transaction((txn) async {
      final wanted = name.trim();
      final others = await txn.query(
        'categories',
        where: 'type = ?',
        whereArgs: [_type(income)],
      );
      // Compared here, not in SQL, whose lower() only knows English letters.
      if (others.any(
        (r) =>
            r['id'] != id &&
            (r['name']! as String).toLowerCase() == wanted.toLowerCase(),
      )) {
        return false;
      }
      if (id == null) {
        await txn.rawInsert(
          'INSERT INTO categories (type, name, sort_order) '
          'SELECT ?, ?, COALESCE(MAX(sort_order), -1) + 1 FROM categories '
          'WHERE type = ?',
          [_type(income), wanted, _type(income)],
        );
      } else {
        await txn.update(
          'categories',
          {'name': wanted},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
      return true;
    });

Future<void> deleteCategory(Database db, int id) =>
    db.delete('categories', where: 'id = ?', whereArgs: [id]);

/// Adds any of [names] that the list does not have yet (capitals don't
/// matter), at the end.
Future<void> keepNames(
  DatabaseExecutor db,
  bool income,
  Iterable<String> names,
) async {
  final rows = await db.query(
    'categories',
    where: 'type = ?',
    whereArgs: [_type(income)],
  );
  final have = {for (final r in rows) (r['name']! as String).toLowerCase()};
  var order = rows.fold(
    -1,
    (most, r) =>
        (r['sort_order']! as int) > most ? r['sort_order']! as int : most,
  );
  for (final raw in names) {
    final name = raw.trim();
    if (name.isEmpty || !have.add(name.toLowerCase())) continue;
    await db.insert('categories', {
      'type': _type(income),
      'name': name,
      'sort_order': ++order,
    });
  }
}

/// Saves the descriptions of the entries there are, oldest first. A
/// transfer's words are the app's own and are not kept.
Future<void> keepPastNames(DatabaseExecutor db) async {
  for (final income in [true, false]) {
    await keepNames(db, income, [
      for (final r in await db.query(
        'entries',
        where: "type = ? AND description <> '' AND transfer_id IS NULL",
        whereArgs: [_type(income)],
        orderBy: 'at, id',
      ))
        r['description']! as String,
    ]);
  }
}
