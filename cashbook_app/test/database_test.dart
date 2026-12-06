import 'dart:io';

import 'package:cashbook_app/data/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Directory dir;
  late Database db;
  Future<Database> open() =>
      openCashDb(factory: databaseFactoryFfi, path: '${dir.path}/c.db');

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('cashbook_test');
    db = await open();
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<int> addEntry({Object paise = 12345, int account = 1}) =>
      db.insert('entries', {
        'account_id': account,
        'type': 'out',
        'amount_paise': paise,
        'at': 0,
        'created': 0,
        'changed': 0,
      });

  Future<int> count(String table) async => (await db.query(table)).length;

  test('first open: one account named Cashbook and the sample lists', () async {
    expect((await db.query('accounts')).single['name'], 'Cashbook');
    Future<List<Object?>> names(String type) async => [
      for (final r in await db.query(
        'categories',
        where: 'type = ?',
        whereArgs: [type],
        orderBy: 'sort_order',
      ))
        r['name'],
    ];
    expect(await names('in'), sampleIncomeCategories);
    expect(await names('out'), sampleExpenseCategories);
  });

  test('opening again keeps the data and adds nothing', () async {
    await addEntry();
    await db.close();
    db = await open();
    expect(await count('accounts'), 1);
    expect(await count('categories'), 10);
    expect((await db.query('entries')).single['amount_paise'], 12345);
  });

  test('money is whole paise only, never decimals or below zero', () async {
    await expectLater(addEntry(paise: 12.5), throwsA(isA<DatabaseException>()));
    await expectLater(addEntry(paise: -1), throwsA(isA<DatabaseException>()));
    expect(await count('entries'), 0);
  });

  test('an entry must belong to an account that exists', () async {
    await expectLater(addEntry(account: 99), throwsA(isA<DatabaseException>()));
  });

  test('deleting an account takes its entries, items and photos', () async {
    final id = await addEntry();
    await db.insert('entry_items', {
      'entry_id': id,
      'name': 'Rice',
      'amount_paise': 100,
    });
    await db.insert('entry_photos', {'entry_id': id, 'file_path': 'a.jpg'});
    await db.delete('accounts', where: 'id = 1');
    expect(await count('entries'), 0);
    expect(await count('entry_items'), 0);
    expect(await count('entry_photos'), 0);
  });
}
