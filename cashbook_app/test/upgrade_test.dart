import 'dart:io';

import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/repeats.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The data on a phone with version 7 of the app (database version 2) must
/// come through repeat entries (version 3) untouched.
void main() {
  sqfliteFfiInit();

  Future<Map<String, List<String>>> shape(Database db) async => {
    for (final table in await db.query(
      'sqlite_master',
      where: "type = 'table' AND name NOT LIKE 'sqlite_%'",
      orderBy: 'name',
    ))
      table['name']! as String: [
        for (final c in await db.rawQuery(
          'PRAGMA table_info(${table['name']})',
        ))
          '${c['name']} ${c['type']} ${c['notnull']} ${c['dflt_value']}',
      ],
  };

  test('version 2 data comes through to version 4, every row', () async {
    final folder = Directory.systemTemp.createTempSync('upgrade');
    addTearDown(() => folder.deleteSync(recursive: true));
    final path = '${folder.path}/cashbook.db';
    Future<Database> open() =>
        openCashDb(factory: databaseFactoryFfi, path: path);

    // Version 2 is version 3 without what repeat entries added.
    var db = await open();
    await db.execute('DROP TABLE repeats');
    await db.execute('ALTER TABLE entries DROP COLUMN repeat_id');
    // ...and what groups added (version 4).
    await db.execute('DROP TABLE account_groups');
    for (final c in ['group_id', 'pin_order', 'color', 'icon']) {
      await db.execute('ALTER TABLE accounts DROP COLUMN $c');
    }
    for (final (id, paise, deleted) in [
      (1, 70500, null),
      (2, 66400, null),
      (3, 100, 5),
    ]) {
      await db.insert('entries', {
        'id': id,
        'account_id': 1,
        'type': id == 2 ? 'out' : 'in',
        'amount_paise': paise,
        'at': 1000 + id,
        'description': 'کرایہ $id',
        'notes': 'n',
        'created': 1,
        'changed': 2,
        'deleted_at': deleted,
      });
    }
    final tables = ['accounts', 'entries', 'categories', 'cash_count'];
    final before = {for (final t in tables) t: await db.query(t)};
    await db.setVersion(2);
    await db.close();

    db = await open();
    addTearDown(() => db.close());
    expect(await db.getVersion(), 5);
    for (final t in tables) {
      final after = await db.query(t);
      expect(
        [
          for (final row in after)
            {...row}..removeWhere(
              (k, v) =>
                  const {
                    'repeat_id',
                    'group_id',
                    'pin_order',
                    'color',
                    'icon',
                  }.contains(k) &&
                  v == null,
            ),
        ],
        before[t],
        reason: t,
      );
    }
    expect(totals(await listEntries(db, 1, null)).income, 70500);
    expect(await listRepeats(db), isEmpty);
    expect(await runRepeats(db, DateTime(2026, 12, 1)), 0);

    final fresh = await openCashDb(
      factory: databaseFactoryFfi,
      path: '${folder.path}/fresh.db',
    );
    addTearDown(fresh.close);
    expect(await shape(db), await shape(fresh));
  });
}
