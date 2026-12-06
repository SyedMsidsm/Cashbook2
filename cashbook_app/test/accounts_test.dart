import 'package:cashbook_app/data/bin.dart';
import 'package:cashbook_app/core/money.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late Database db;

  setUp(() async {
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() => db.close());

  Future<void> entry(int account, String type, int paise) =>
      db.insert('entries', {
        'account_id': account,
        'type': type,
        'amount_paise': paise,
        'at': 0,
        'created': 0,
        'changed': 0,
      });

  test('each account has its own balance, to the paisa', () async {
    final home = await addAccount(db, '  Home ');
    final empty = await addAccount(db, 'Brother');
    await entry(1, 'in', 50203500);
    await entry(1, 'out', 125050);
    await entry(home, 'out', 10);
    await entry(home, 'out', 20);
    expect(await listAccounts(db), [
      (id: 1, name: 'Cashbook', balancePaise: 50078450, entries: 2),
      (id: home, name: 'Home', balancePaise: -30, entries: 2),
      (id: empty, name: 'Brother', balancePaise: 0, entries: 0),
    ]);
  });

  test('rename keeps the entries', () async {
    await entry(1, 'in', 100);
    await renameAccount(db, 1, ' Shop cash ');
    expect((await listAccounts(db)).single, (
      id: 1,
      name: 'Shop cash',
      balancePaise: 100,
      entries: 1,
    ));
  });

  test('delete takes only that account and its entries', () async {
    final home = await addAccount(db, 'Home');
    await entry(1, 'in', 100);
    await entry(home, 'in', 200);
    expect(await deleteAccount(db, home, DateTime(2026)), isTrue);
    expect((await listAccounts(db)).single.balancePaise, 100);
    // The deleted one's entry waits in the bin, counted nowhere.
    expect((await listBin(db)).single.account, 'Home');
  });

  test('the last account cannot be deleted', () async {
    await entry(1, 'in', 100);
    expect(await deleteAccount(db, 1, DateTime(2026)), isFalse);
    expect((await listAccounts(db)).single.entries, 1);
  });

  test('rupees: Indian grouping, paise only when there are some', () {
    expect(formatRupees(0), '₹0');
    expect(formatRupees(50203500), '₹5,02,035');
    expect(formatRupees(5850), '₹58.50');
    expect(formatRupees(5), '₹0.05');
    expect(formatRupees(-123456789), '−₹12,34,567.89');
    // Far beyond what a decimal number could hold exactly.
    expect(formatRupees(900719925474099301), '₹9,00,71,99,25,47,40,993.01');
  });
}
