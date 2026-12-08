import 'dart:convert';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/backup.dart';
import 'package:cashbook_app/data/categories.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/data/groups.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

const tables = [
  'account_groups',
  'accounts',
  'entries',
  'entry_items',
  'entry_photos',
  'categories',
];

/// One pretend phone: its own database file and bill photo folder.
class Phone {
  Phone(this.folder, this.db);
  final Directory folder;
  final Database db;
  late final photos = BillPhotos(Directory('${folder.path}/bills'));

  static Future<Phone> make(Directory root, String name) async {
    final folder = Directory('${root.path}/$name')..createSync();
    return Phone(
      folder,
      await openCashDb(
        factory: databaseFactoryFfiNoIsolate,
        path: '${folder.path}/c.db',
      ),
    );
  }

  String addPhoto(List<int> bytes) {
    final source = File('${folder.path}/camera.jpg')..writeAsBytesSync(bytes);
    return photos.add(source.path);
  }

  /// Everything a backup should carry.
  Future<Map<String, Object>> everything() async => {
    for (final table in tables) table: await db.query(table, orderBy: 'id'),
    if (photos.folder.existsSync())
      'photos': {
        for (final f in photos.folder.listSync().whereType<File>())
          f.uri.pathSegments.last: f.readAsBytesSync(),
      },
  };
}

/// A phone with a bit of everything on it.
Future<Phone> fullPhone(Directory root) async {
  final phone = await Phone.make(root, 'old');
  await addSampleEntries(phone.db);
  final home = await addAccount(phone.db, 'گھر');
  await renameAccount(phone.db, 1, 'Shop cash');
  await addGroup(phone.db, 'ذاتی', [home]);
  await pinAccount(phone.db, home, pinned: true);
  await setLook(phone.db, home, color: 3, icon: 4);
  await saveCategory(phone.db, false, 'School fees');
  await saveEntry(
    phone.db,
    account: home,
    income: false,
    paise: 99999999999,
    at: DateTime(2026, 11, 30, 23, 59),
    description: 'کرایہ',
    notes: 'two\nlines "and" quotes',
    items: [(name: 'چاول', paise: 5), (name: '', paise: 0)],
    photos: [
      phone.addPhoto([1, 2, 3]),
      // Bigger than one read, and not squeezable.
      phone.addPhoto(List.generate(300000, (i) => (i * 7919) % 256)),
    ],
    now: DateTime(2026, 11, 30),
  );
  return phone;
}

/// A zip with this data.json and these other files.
String zipOf(Directory root, Object? data, [Map<String, List<int>>? files]) {
  final zip = Archive();
  if (data != null) {
    zip.add(
      ArchiveFile.string('data.json', data is String ? data : jsonEncode(data)),
    );
  }
  files?.forEach((name, bytes) {
    zip.add(ArchiveFile(name, bytes.length, bytes));
  });
  final path = '${root.path}/made.zip';
  File(path).writeAsBytesSync(ZipEncoder().encodeBytes(zip));
  return path;
}

class BackupTools extends PhoneTools {
  BackupTools(this.phone, this.saves);
  final Phone phone;

  /// Where saved copies land.
  final Directory saves;
  final saved = <String>[];
  bool cancelSave = false;
  bool failSave = false;

  /// What he picks to restore; null closes the chooser.
  String? pick;

  @override
  Future<Directory> shareFolder() async {
    final folder = Directory('${phone.folder.path}/exports');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    return folder..createSync(recursive: true);
  }

  @override
  Future<bool> saveCopy(String path, String name) async {
    if (failSave) throw const FileSystemException('no room');
    if (cancelSave) return false;
    File(path).copySync('${saves.path}/$name');
    saved.add('${saves.path}/$name');
    return true;
  }

  @override
  Future<String?> pickPath() async => pick;

  @override
  Future<BillPhotos> billPhotos() async => phone.photos;
}

void main() {
  sqfliteFfiInit();
  late Directory root;
  final phones = <Phone>[];

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('cashbook_backup');
  });
  tearDown(() async {
    for (final phone in phones) {
      await phone.db.close();
    }
    phones.clear();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a file a moment longer.
    }
  });

  Future<Phone> old() async {
    final phone = await fullPhone(root);
    phones.add(phone);
    return phone;
  }

  Future<Phone> other(String name) async {
    final phone = await Phone.make(root, name);
    phones.add(phone);
    return phone;
  }

  Future<String> backUp(Phone phone) async {
    final path = '${root.path}/backup.zip';
    await writeBackup(phone.db, phone.photos, path, DateTime(2026, 11, 30, 14));
    return path;
  }

  test('restoring on a second phone gives identical data', () async {
    final first = await old();
    await rememberSearch(first.db, 'secret', DateTime(2026));
    final path = await backUp(first);

    // The second phone has things of its own, which must all go.
    final second = await other('new');
    await addAccount(second.db, 'Old stuff');
    await addAccount(second.db, 'More old stuff');
    final stray = second.addPhoto([9, 9]);
    await restoreBackup(second.db, second.photos, path);

    expect(await second.everything(), await first.everything());
    expect(await listAccounts(second.db), await listAccounts(first.db));
    expect(second.photos.file(stray).existsSync(), isFalse);
    // Old searches are not in a backup.
    expect(await oldSearches(second.db), isEmpty);
    // New things after a restore get numbers of their own.
    final next = await addAccount(second.db, 'After');
    expect(
      next,
      greaterThan(
        (await listAccounts(first.db))
            .map((a) => a.id)
            .reduce((a, b) => a > b ? a : b),
      ),
    );
  });

  test('restoring over later changes brings the backup back', () async {
    final phone = await old();
    final before = await phone.everything();
    final path = await backUp(phone);
    await deleteAccount(phone.db, 1, sampleToday);
    await addAccount(phone.db, 'Later');
    phone.addPhoto([4]);
    await restoreBackup(phone.db, phone.photos, path);
    expect(await phone.everything(), before);
    // And doing it twice changes nothing.
    await restoreBackup(phone.db, phone.photos, path);
    expect(await phone.everything(), before);
  });

  test('a missing photo file does not stop a backup', () async {
    final phone = await old();
    final lost = (await phone.db.query('entry_photos')).first;
    phone.photos.delete([lost['file_path']! as String]);
    final second = await other('new');
    await restoreBackup(second.db, second.photos, await backUp(phone));
    expect(await second.everything(), await phone.everything());
  });

  test('anything wrong with a file changes nothing', () async {
    final phone = await old();
    final before = await phone.everything();
    final path = await backUp(phone);
    final good = await readBackup(path);
    Map<String, Object?> data(Map<String, Object?> changes) => {
      'app': 'com.abulhasan.cashbook',
      'format': 1,
      'made': 0,
      ...good.tables,
      ...changes,
    };

    Future<void> refused(String file, Matcher why, String what) async {
      await expectLater(
        restoreBackup(phone.db, phone.photos, file),
        throwsA(why),
        reason: what,
      );
      expect(await phone.everything(), before, reason: what);
    }

    final bad = isA<FormatException>();
    final junk = File('${root.path}/junk.zip')..writeAsStringSync('hello');
    await refused(junk.path, bad, 'not a zip');
    await refused(
      zipOf(root, null, {
        'a': [1],
      }),
      bad,
      'no data.json',
    );
    await refused(zipOf(root, 'not json'), bad, 'not json');
    await refused(zipOf(root, data({'app': 'other'})), bad, 'other app');
    await refused(zipOf(root, data({'format': 6})), bad, 'newer format');
    await refused(zipOf(root, data({'entries': 5})), bad, 'no entries');
    await refused(zipOf(root, data({'accounts': []})), bad, 'no accounts');
    for (final name in ['../evil.jpg', 'a/b.jpg', r'a\b.jpg', '.hidden', '']) {
      await refused(
        zipOf(
          root,
          data({
            'entry_photos': [
              {'id': 1, 'entry_id': 1, 'file_path': name},
            ],
          }),
        ),
        bad,
        'photo name "$name"',
      );
    }
    // Cut short, as by a broken copy.
    final whole = File(path).readAsBytesSync();
    final cut = File('${root.path}/cut.zip')
      ..writeAsBytesSync(whole.sublist(0, whole.length ~/ 2));
    await refused(cut.path, anything, 'cut short');
    // The database itself refuses a row: the new photo must go again.
    final broken = data({
      'entries': [
        {...good.tables['entries']!.first, 'amount_paise': -1},
      ],
      'entry_photos': [
        {
          'id': 1,
          'entry_id': good.tables['entries']!.first['id'],
          'file_path': 'new.jpg',
        },
      ],
    });
    await refused(
      zipOf(root, broken, {
        'photos/new.jpg': [1],
      }),
      isA<DatabaseException>(),
      'bad row',
    );
  });

  test('a column that does not belong is ignored', () async {
    final phone = await old();
    final good = await readBackup(await backUp(phone));
    final path = zipOf(root, {
      'app': 'com.abulhasan.cashbook',
      'format': 1,
      'made': 0,
      for (final MapEntry(:key, :value) in good.tables.entries)
        key: [
          for (final row in value) {...row, 'x) VALUES (1); --': 1},
        ],
    });
    final second = await other('new');
    await restoreBackup(second.db, second.photos, path);
    expect(await second.db.query('entries'), await phone.db.query('entries'));
  });

  test('the file name says when it was made', () {
    expect(
      backupFileName(DateTime(2026, 1, 5, 9, 7)),
      'Cash Book backup 2026-01-05 0907.zip',
    );
  });

  group('screen', () {
    late Phone phone;
    late BackupTools tools;

    Future<void> openSettings(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: const [
            AppL10n.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: AppL10n.supportedLocales,
          home: HomeScreen(
            db: Future.value(phone.db),
            tools: tools,
            now: () => sampleToday,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DrawerButton));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-backup')));
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.ensureVisible(what);
      await tester.pumpAndSettle();
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    final backUpNow = find.byKey(const Key('back-up'));
    final restore = find.byKey(const Key('restore'));

    // Real files are opened here, so it is made outside the pretend clock.
    Future<void> prepare(WidgetTester tester) async {
      await tester.runAsync(() async {
        phone = await old();
      });
      tools = BackupTools(phone, Directory('${root.path}/drive')..createSync());
    }

    testWidgets('Back up now saves a whole backup and notes the time', (
      tester,
    ) async {
      await prepare(tester);
      await openSettings(tester);
      expect(find.text('No copy saved yet'), findsOneWidget);
      expect(find.textContaining('needs no account'), findsOneWidget);
      await tap(tester, backUpNow);
      expect(find.text('Backup saved'), findsOneWidget);
      expect(find.text('Last copy: 29-Nov-2026 10:00 AM'), findsOneWidget);
      expect(
        tools.saved.single,
        endsWith('Cash Book backup 2026-11-29 1000.zip'),
      );
      final backup = await readBackup(tools.saved.single);
      expect(backup.tables['entries'], await phone.db.query('entries'));
      // No copy is left lying inside the app.
      expect(Directory('${phone.folder.path}/exports').listSync(), isEmpty);
    });

    testWidgets('closing the Save screen, or a failure, is no backup', (
      tester,
    ) async {
      await prepare(tester);
      await openSettings(tester);
      tools.cancelSave = true;
      await tap(tester, backUpNow);
      expect(find.text('No copy saved yet'), findsOneWidget);
      expect(find.text('Backup saved'), findsNothing);
      tools
        ..cancelSave = false
        ..failSave = true;
      await tap(tester, backUpNow);
      expect(
        find.text('The backup could not be saved. Try again.'),
        findsOneWidget,
      );
      expect(find.text('No copy saved yet'), findsOneWidget);
      expect(tester.takeException(), isNotNull);
    });

    testWidgets('Restore asks first; Cancel keeps, Replace brings it back', (
      tester,
    ) async {
      await prepare(tester);
      await openSettings(tester);
      await tap(tester, backUpNow);
      tools.pick = tools.saved.single;
      await tester.runAsync(() => deleteAccount(phone.db, 1, sampleToday));
      // "Backup saved" can lie over the Restore button until it leaves.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      await tap(tester, restore);
      expect(
        find.textContaining(
          'made on 29-Nov-2026 10:00 AM? It has 3 accounts and 10 entries.',
        ),
        findsOneWidget,
      );
      await tap(tester, find.text('Cancel'));
      expect(await listAccounts(phone.db), hasLength(2));

      await tap(tester, restore);
      await tap(tester, find.text('Replace'));
      expect(find.text('Backup restored'), findsOneWidget);
      // Back on the cash book, with the restored account and totals.
      expect(find.widgetWithText(AppBar, 'Shop cash'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const Key('total-balance'))).data,
        '₹5,744.50',
      );
    });

    testWidgets('a wrong file, or none, changes nothing', (tester) async {
      await prepare(tester);
      await openSettings(tester);
      await tap(tester, restore);
      expect(find.byType(AlertDialog), findsNothing);
      tools.pick = (File(
        '${root.path}/photo.jpg',
      )..writeAsBytesSync([1, 2])).path;
      await tap(tester, restore);
      expect(
        find.text('This file is not a Cash Book backup, or it is damaged'),
        findsOneWidget,
      );
      expect(await listAccounts(phone.db), hasLength(3));
      expect(find.byKey(const Key('restore')), findsOneWidget);
    });
  });
}
