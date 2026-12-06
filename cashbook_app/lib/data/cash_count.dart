import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

/// The Cash Calculator (spec §3.7): notes and coins, largest first.
const noteValues = [500, 200, 100, 50, 20, 10, 5, 2, 1];

/// The most of one note that can be counted.
const mostNotes = 999999;

/// The remembered counts, by note value.
Future<Map<int, int>> readCounts(Database db) async => {
  for (final r in await db.query('cash_count'))
    r['value']! as int: r['count']! as int,
};

/// When a count was last typed, for the Cash Calculator widget.
const _countedKey = 'cash_counted_at';

Future<DateTime?> countedAt() async {
  final saved = int.tryParse(
    await const FlutterSecureStorage().read(key: _countedKey) ?? '',
  );
  return saved == null ? null : DateTime.fromMillisecondsSinceEpoch(saved);
}

Future<void> saveCount(Database db, int value, int count) async {
  if (count <= 0) {
    await db.delete('cash_count', where: 'value = ?', whereArgs: [value]);
  } else {
    await db.insert('cash_count', {
      'value': value,
      'count': count,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
  await const FlutterSecureStorage().write(
    key: _countedKey,
    value: '${DateTime.now().millisecondsSinceEpoch}',
  );
}

Future<void> clearCounts(Database db) => db.delete('cash_count');

/// The cash in hand, in whole paise.
int cashTotal(Map<int, int> counts) =>
    counts.entries.fold(0, (sum, e) => sum + e.key * e.value * 100);
