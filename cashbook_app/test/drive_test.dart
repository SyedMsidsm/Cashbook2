import 'dart:io';

import 'package:cashbook_app/app.dart';
import 'package:cashbook_app/core/drive_link.dart';
import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/backup.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/drive_snapshot.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

/// A pretend Google Drive.
class FakeDrive extends DriveLink {
  FakeDrive(this.folder);
  final Directory folder;

  DriveStatus now = notConnected;

  /// False means he closed Google's screen.
  bool allows = true;

  /// A code such as 'no_internet' makes the next calls fail with it.
  String? fails;
  final calls = <String>[];
  final files = <DriveBackup>[];
  var _next = 0;

  File fileOf(String id) => File('${folder.path}/$id.zip');

  void _check(String call) {
    calls.add(call);
    if (fails != null) throw PlatformException(code: fails!);
  }

  void connectedAs(String account) => now = (
    connected: true,
    account: account,
    lastSuccess: null,
    problem: null,
  );

  @override
  Future<DriveStatus> status() async => now;

  @override
  Future<bool> connect(String snapshot) async {
    _check('connect');
    // The night job needs a copy to be there already.
    expect(File(snapshot).existsSync(), isTrue);
    if (allows) connectedAs('abul@example.com');
    return allows;
  }

  @override
  Future<void> disconnect() async {
    _check('disconnect');
    now = notConnected;
  }

  @override
  Future<void> backupNow(String snapshot) async {
    _check('backupNow');
    final id = 'b${_next++}';
    File(snapshot).copySync(fileOf(id).path);
    files.insert(0, (
      id: id,
      size: fileOf(id).lengthSync(),
      made: DateTime(2026, 11, 29, 2, _next),
    ));
    now = (
      connected: true,
      account: now.account,
      lastSuccess: DateTime(2026, 11, 29, 10),
      problem: null,
    );
  }

  @override
  Future<List<DriveBackup>> list() async {
    _check('list');
    return List.of(files);
  }

  @override
  Future<void> download(String id, String path) async {
    _check('download $id');
    fileOf(id).copySync(path);
  }

  @override
  Future<void> batterySettings() async => _check('battery');
}

class DriveTools extends PhoneTools {
  DriveTools(this.root)
    : fake = FakeDrive(Directory('${root.path}/drive')..createSync());
  final Directory root;
  final FakeDrive fake;

  @override
  DriveLink get drive => fake;

  @override
  Future<String> snapshotPath() async => '${root.path}/backup/latest.zip';

  File get snapshot => File('${root.path}/backup/latest.zip');

  @override
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${root.path}/bills'));

  @override
  Future<Directory> shareFolder() async {
    final folder = Directory('${root.path}/exports');
    if (folder.existsSync()) folder.deleteSync(recursive: true);
    return folder..createSync(recursive: true);
  }
}

void main() {
  sqfliteFfiInit();
  late Directory root;
  late DriveTools tools;
  late Database db;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    root = Directory.systemTemp.createTempSync('cashbook_drive');
    tools = DriveTools(root);
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    await addSampleEntries(db);
  });
  tearDown(() async {
    await db.close();
    try {
      root.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may hold a file a moment longer.
    }
  });

  Future<int> entriesIn(String path) async =>
      (await readBackup(path)).tables['entries']!.length;

  test('the night’s copy is rewritten only when something changed', () async {
    final path = await refreshSnapshot(db, tools, DateTime(2026, 1, 1));
    Future<DateTime> made() async => (await readBackup(path)).made;
    expect(await made(), DateTime(2026, 1, 1));
    await refreshSnapshot(db, tools, DateTime(2026, 1, 2));
    expect(await made(), DateTime(2026, 1, 1));
    await renameAccount(db, 1, 'New name');
    await refreshSnapshot(db, tools, DateTime(2026, 1, 3));
    expect(await made(), DateTime(2026, 1, 3));
    await refreshSnapshot(db, tools, DateTime(2026, 1, 4), always: true);
    expect(await made(), DateTime(2026, 1, 4));
    // A copy that has gone is made again.
    tools.snapshot.deleteSync();
    await refreshSnapshot(db, tools, DateTime(2026, 1, 5));
    expect(await made(), DateTime(2026, 1, 5));
    await dropSnapshot(tools);
    expect(tools.snapshot.existsSync(), isFalse);
  });

  test('two copies asked for at once both come out whole', () async {
    await Future.wait([
      refreshSnapshot(db, tools, DateTime(2026), always: true),
      refreshSnapshot(db, tools, DateTime(2026), always: true),
    ]);
    expect(await entriesIn(tools.snapshot.path), 9);
    // The copy and its mark; no half-made one is left.
    expect(tools.snapshot.parent.listSync(), hasLength(2));
    expect(File('${tools.snapshot.path}.new').existsSync(), isFalse);
  });

  test('the link reads what Android answers', () async {
    final messenger =
        TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
    const channel = MethodChannel('cashbook/drive');
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    const link = DriveLink();
    // Not on a phone at all.
    expect(await link.status(), notConnected);
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'status':
          return {
            'connected': true,
            'account': null,
            'lastSuccess': DateTime(2026, 11, 30, 2).millisecondsSinceEpoch,
            'problem': 'refused',
          };
        case 'list':
          return [
            {'id': 'a', 'size': 5, 'created': '2026-11-30T02:00:00.000Z'},
          ];
        case 'backupNow':
          throw PlatformException(code: 'no_internet');
      }
      return null;
    });
    final status = await link.status();
    expect(
      (status.connected, status.account, status.problem),
      (true, null, 'refused'),
    );
    expect(status.lastSuccess, DateTime(2026, 11, 30, 2));
    expect((await link.list()).single, (
      id: 'a',
      size: 5,
      made: DateTime.utc(2026, 11, 30, 2).toLocal(),
    ));
    await expectLater(
      link.backupNow('x'),
      throwsA(
        isA<PlatformException>().having((e) => e.code, 'code', 'no_internet'),
      ),
    );
    expect(await link.connect('x'), isFalse);
  });

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(Key(name));

  Future<void> openSettings(
    WidgetTester tester, {
    Size size = const Size(360, 760),
  }) async {
    tester.view.physicalSize = size;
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
          db: Future.value(db),
          tools: tools,
          now: () => sampleToday,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DrawerButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('menu-backup')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-backup')));
    await tester.pumpAndSettle();
  }

  test('bug: the release build keeps what the night job needs', () {
    // Without this rule the released app crashed as soon as it opened. Only a
    // release build on a phone shows it for real.
    expect(
      File('android/app/proguard-rules.pro').readAsStringSync(),
      contains(
        '-keep class * extends androidx.room.RoomDatabase { <init>(); }',
      ),
    );
    expect(
      File('android/app/build.gradle.kts').readAsStringSync(),
      contains('"proguard-rules.pro"'),
    );
  });

  testWidgets('connect: a copy is made first, then he sees his account', (
    tester,
  ) async {
    await openSettings(tester);
    expect(find.text('No Google account connected'), findsOneWidget);
    expect(key('drive-now'), findsNothing);
    await tap(tester, key('drive-connect'));
    expect(find.text('Connected: abul@example.com'), findsOneWidget);
    expect(find.text('Not backed up yet'), findsOneWidget);
    expect(key('drive-connect'), findsNothing);
    expect(await tester.runAsync(() => entriesIn(tools.snapshot.path)), 9);
  });

  testWidgets('closing Google’s screen, or a refusal, leaves it off', (
    tester,
  ) async {
    await openSettings(tester);
    tools.fake.allows = false;
    await tap(tester, key('drive-connect'));
    expect(find.text('No Google account connected'), findsOneWidget);
    expect(key('drive-problem'), findsNothing);
    expect(tools.snapshot.existsSync(), isFalse);
    tools.fake.fails = 'sign_in';
    await tap(tester, key('drive-connect'));
    expect(find.textContaining('did not give permission'), findsOneWidget);
    expect(key('drive-connect'), findsOneWidget);
  });

  testWidgets('Back up now sends the cash book as it is now', (tester) async {
    tools.fake.connectedAs('abul@example.com');
    await openSettings(tester);
    await tap(tester, key('drive-now'));
    expect(find.text('Backed up to Google Drive'), findsOneWidget);
    expect(find.text('Last backup: 29-Nov-2026 10:00 AM'), findsOneWidget);
    expect(
      await tester.runAsync(() => entriesIn(tools.fake.fileOf('b0').path)),
      9,
    );
  });

  testWidgets('each Drive problem is said in plain words', (tester) async {
    tools.fake.connectedAs('abul@example.com');
    await openSettings(tester);
    for (final (code, words) in [
      ('no_internet', 'No internet.'),
      ('sign_in', 'did not give permission'),
      ('refused', 'Is the Drive full?'),
      ('not_found', 'no longer in Drive'),
      ('server', 'had a problem'),
    ]) {
      tools.fake.fails = code;
      await tap(tester, key('drive-now'));
      expect(find.textContaining(words), findsOneWidget, reason: code);
    }
    tools.fake.fails = null;
    await tap(tester, key('drive-now'));
    expect(key('drive-problem'), findsNothing);
  });

  testWidgets('a night’s failure is shown when he opens Settings', (
    tester,
  ) async {
    tools.fake.now = (
      connected: true,
      account: null,
      lastSuccess: null,
      problem: 'refused',
    );
    await openSettings(tester);
    expect(find.text('Connected: Google account'), findsOneWidget);
    expect(find.textContaining('Is the Drive full?'), findsOneWidget);
  });

  testWidgets('Restore from Drive: list, ask, Cancel keeps, Replace restores', (
    tester,
  ) async {
    tools.fake.connectedAs('abul@example.com');
    await openSettings(tester);
    await tap(tester, key('drive-now'));
    await tester.runAsync(() => deleteAccount(db, 1, sampleToday));

    await tap(tester, key('drive-restore'));
    expect(find.text('29-Nov-2026 2:01 AM'), findsOneWidget);
    expect(find.textContaining('KB'), findsOneWidget);
    await tap(tester, key('drive-b0'));
    expect(
      find.textContaining('It has 2 accounts and 9 entries.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Cancel'));
    expect(await listAccounts(db), hasLength(1));
    // The fetched file does not stay in the app.
    expect(Directory('${root.path}/exports').listSync(), isEmpty);

    await tap(tester, key('drive-b0'));
    await tap(tester, find.text('Replace'));
    expect(await listAccounts(db), hasLength(2));
    expect(find.text('Backup restored'), findsOneWidget);
    expect(key('add-income'), findsOneWidget);
    expect(tester.widget<Text>(key('total-balance')).data, '₹5,744.50');
  });

  testWidgets('Restore from Drive: no internet, nothing there, bad file', (
    tester,
  ) async {
    tools.fake.connectedAs('abul@example.com');
    await openSettings(tester);
    tools.fake.fails = 'no_internet';
    await tap(tester, key('drive-restore'));
    expect(find.textContaining('No internet.'), findsOneWidget);
    tools.fake.fails = null;
    await tap(tester, find.text('Try again'));
    expect(find.text('There is no backup in Drive yet'), findsOneWidget);
    await tap(tester, find.byType(BackButton));

    tools.fake.files.add((id: 'bad', size: 3, made: DateTime(2026)));
    tools.fake.fileOf('bad').writeAsBytesSync([1, 2, 3]);
    await tap(tester, key('drive-restore'));
    await tap(tester, key('drive-bad'));
    expect(find.textContaining('or it is damaged'), findsOneWidget);
    tools.fake.fails = 'not_found';
    await tap(tester, key('drive-bad'));
    expect(find.textContaining('no longer in Drive'), findsOneWidget);
    expect(await listAccounts(db), hasLength(2));
  });

  testWidgets('Change account forgets the old one first', (tester) async {
    tools.fake.connectedAs('old@example.com');
    await openSettings(tester);
    await tap(tester, key('drive-change'));
    expect(tools.fake.calls, ['disconnect', 'connect']);
    expect(find.text('Connected: abul@example.com'), findsOneWidget);
    // If he closes Google's screen, nothing stays connected or kept.
    tools.fake.allows = false;
    await tap(tester, key('drive-change'));
    expect(find.text('No Google account connected'), findsOneWidget);
    expect(tools.snapshot.existsSync(), isFalse);
  });

  testWidgets('the battery button opens the phone’s list', (tester) async {
    tools.fake.connectedAs('abul@example.com');
    await openSettings(tester);
    await tap(tester, key('battery'));
    expect(tools.fake.calls, ['battery']);
  });

  for (final brightness in Brightness.values) {
    testWidgets('Drive screens, very large text: no overflow ($brightness)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      tools.fake.connectedAs('a.very.long.address.indeed@example.com');
      await openSettings(tester, size: const Size(320, 640));
      await tap(tester, key('drive-now'));
      expect(tester.takeException(), isNull);
      await tap(tester, key('drive-restore'));
      await tap(tester, key('drive-b0'));
      expect(tester.takeException(), isNull);
    });
  }

  for (final connected in [true, false]) {
    testWidgets(
      'leaving the app makes tonight’s copy (connected: $connected)',
      (tester) async {
        if (connected) tools.fake.connectedAs('abul@example.com');
        await tester.pumpWidget(
          CashBookApp(db: Future.value(db), tools: tools),
        );
        await tester.pumpAndSettle();
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.hidden,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
        }
        await tester.pumpAndSettle();
        expect(tools.snapshot.existsSync(), connected);
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
      },
    );
  }
}
