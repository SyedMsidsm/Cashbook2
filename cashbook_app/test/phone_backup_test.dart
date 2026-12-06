import 'dart:io';

import 'package:cashbook_app/core/drive_link.dart';
import 'package:cashbook_app/core/phone_link.dart';
import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/features/settings/about_screen.dart';
import 'package:cashbook_app/features/settings/backup_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Step 6.6: the backup choice (Drive, this phone, both) and About.
class FakeFolder extends PhoneLink {
  PhoneStatus now = phoneDefault;
  final calls = <String>[];

  @override
  Future<PhoneStatus> status() async => now;

  @override
  Future<void> setTarget(BackupTarget target, String snapshot) async {
    calls.add('target ${target.name}');
    now = (
      target: target,
      folder: now.folder,
      last: now.last,
      problem: now.problem,
    );
  }

  @override
  Future<bool> pickFolder(String snapshot) async {
    calls.add('pick');
    now = (target: now.target, folder: 'Backups', last: null, problem: false);
    return true;
  }

  @override
  Future<void> backUpNow(String snapshot) async {
    calls.add('now');
    now = (
      target: now.target,
      folder: now.folder,
      last: DateTime(2026, 12, 2, 20),
      problem: false,
    );
  }

  @override
  Future<String> version() async => '1.0.0 (16)';
}

class NoDrive extends DriveLink {
  @override
  Future<DriveStatus> status() async => notConnected;
}

class FolderTools extends PhoneTools {
  FolderTools(this.link, this.dir);
  final FakeFolder link;
  final Directory dir;

  @override
  PhoneLink get phoneFolder => link;

  @override
  DriveLink get drive => NoDrive();

  @override
  Future<String> snapshotPath() async => '${dir.path}/latest.zip';

  @override
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${dir.path}/p'));
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeFolder link;
  late Directory dir;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
    link = FakeFolder();
    dir = Directory.systemTemp.createTempSync('phone_backup');
  });
  tearDown(() async {
    await db.close();
    dir.deleteSync(recursive: true);
  });

  Future<void> open(
    WidgetTester tester,
    Widget Function(PhoneTools) page,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: page(FolderTools(link, dir)),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder key(String k) => find.byKey(Key(k));

  testWidgets('Google Drive is the choice at first, with no folder card', (
    tester,
  ) async {
    await open(tester, (t) => BackupScreen(db: db, tools: t));
    expect(key('drive-connect'), findsOneWidget);
    expect(key('phone-choose'), findsNothing);
    expect(key('phone-warning'), findsNothing);
  });

  testWidgets('This phone shows the folder card and the lost-phone warning', (
    tester,
  ) async {
    await open(tester, (t) => BackupScreen(db: db, tools: t));
    await tester.tap(key('target-phone'));
    await tester.pumpAndSettle();
    expect(link.calls, ['target phone']);
    expect(key('phone-warning'), findsOneWidget);
    expect(key('phone-choose'), findsOneWidget);
    expect(key('drive-connect'), findsNothing);
  });

  testWidgets('Both shows both cards and no warning', (tester) async {
    await open(tester, (t) => BackupScreen(db: db, tools: t));
    await tester.tap(key('target-both'));
    await tester.pumpAndSettle();
    expect(key('drive-connect'), findsOneWidget);
    expect(key('phone-choose'), findsOneWidget);
    expect(key('phone-warning'), findsNothing);
  });

  testWidgets('choose a folder, then back up to it', (tester) async {
    link.now = (
      target: BackupTarget.phone,
      folder: null,
      last: null,
      problem: false,
    );
    await open(tester, (t) => BackupScreen(db: db, tools: t));
    expect(find.text('No folder chosen yet.'), findsOneWidget);
    await tester.tap(key('phone-choose'));
    await tester.pumpAndSettle();
    expect(link.calls, ['pick']);
    expect(find.text('Backups'), findsOneWidget);
    await tester.ensureVisible(key('phone-now'));
    await tester.tap(key('phone-now'));
    await tester.pumpAndSettle();
    expect(link.calls, ['pick', 'now']);
    expect(key('phone-last'), findsOneWidget);
    expect(key('phone-restore'), findsOneWidget);
  });

  test('a night copy is needed only when a folder is in use', () {
    const folder = (
      target: BackupTarget.phone,
      folder: 'Backups',
      last: null,
      problem: false,
    );
    expect(PhoneLink.needsCopy(folder), isTrue);
    expect(PhoneLink.needsCopy(phoneDefault), isFalse);
    expect(
      PhoneLink.needsCopy((
        target: BackupTarget.drive,
        folder: 'Backups',
        last: null,
        problem: false,
      )),
      isFalse,
    );
  });

  testWidgets('About says who made it, that it is free, and the version', (
    tester,
  ) async {
    await open(tester, (t) => AboutScreen(tools: t));
    expect(find.textContaining('Made by'), findsOneWidget);
    expect(find.textContaining('no ads'), findsOneWidget);
    expect(find.textContaining('stays on this phone'), findsOneWidget);
    expect(find.text('Version 1.0.0 (16)'), findsOneWidget);
  });
}
