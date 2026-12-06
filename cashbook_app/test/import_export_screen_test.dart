import 'dart:convert';
import 'dart:io';

import 'package:cashbook_app/core/phone_tools.dart';
import 'package:cashbook_app/core/table_reader.dart';
import 'package:cashbook_app/data/accounts.dart';
import 'package:cashbook_app/data/database.dart';
import 'package:cashbook_app/data/entries.dart';
import 'package:cashbook_app/features/home/home_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'sample_entries.dart';

class FileTools extends PhoneTools {
  FileTools(this.folder);
  final Directory folder;

  /// The file he "chooses"; null means he closed the chooser.
  String? content =
      'Date,Details,Income,Expense\n'
      '05/11/2026,Salary,5000,\n'
      '06/11/2026,Rice,,120.50\n'
      'someday,Lost,,9\n';

  final pages = <Map<String, Object>>[];
  final shared = <String>[];
  bool pdfFails = false;

  @override
  Future<({String name, Uint8List bytes})?> pickFile() async =>
      content == null ? null : (name: 'old.csv', bytes: utf8.encode(content!));

  @override
  Future<Directory> shareFolder() async => folder;

  @override
  Future<void> makePdf(Map<String, Object> page, String path) async {
    if (pdfFails) throw PlatformException(code: 'pdf');
    pages.add(page);
  }

  @override
  Future<void> shareFile(String path) async => shared.add(path);

  @override
  Future<BillPhotos> billPhotos() async => BillPhotos(folder);
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late FileTools tools;

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tools = FileTools(Directory.systemTemp.createTempSync('cashbook_io'));
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async {
    await db.close();
    tools.folder.deleteSync(recursive: true);
  });

  Future<void> open(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    Size size = const Size(360, 760),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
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
  }

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await tester.pumpAndSettle();
  }

  Finder key(String name) => find.byKey(Key(name));

  bool enabled(WidgetTester tester, String name) =>
      tester.widget<FilledButton>(key(name)).onPressed != null;

  Future<void> openImport(WidgetTester tester) async {
    await tap(tester, key('more'));
    await tap(tester, find.text('Import old entries'));
  }

  testWidgets('PDF of the period on screen, of this account only', (
    tester,
  ) async {
    await addSampleEntries(db);
    await open(tester);
    await tap(tester, find.byTooltip('PDF export'));
    expect(find.text('01-Nov-2026 -> 30-Nov-2026'), findsNWidgets(2));
    await tap(tester, key('export-period'));
    final page = tools.pages.single;
    expect(page['title'], 'Cashbook');
    expect(page['rtl'], false);
    expect(page['rows'], hasLength(5));
    expect((page['totals']! as List).first, ['Total Income', '₹6,070']);
    expect(
      tools.shared.single,
      endsWith('Cashbook 01-Nov-2026 to 30-Nov-2026.pdf'),
    );
  });

  testWidgets('Excel of picked dates takes both end days whole', (
    tester,
  ) async {
    await addSampleEntries(db);
    // The test font is wider than the phone's: give the date picker room.
    await open(tester, size: const Size(450, 900));
    await tap(tester, key('more'));
    await tap(tester, find.text('Export to Excel'));
    await tap(tester, key('export-dates'));
    // 27 to 28 November 2026 on the phone's date range picker.
    await tester.tap(find.text('27').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('28').first);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Save'));
    final path = tools.shared.single;
    expect(path, endsWith('.xlsx'));
    final rows = readTableFile(File(path).readAsBytesSync(), path).single.rows;
    // 27 Nov at 23:59 (70 in) and 28 Nov at midnight (300 out).
    expect(
      rows.where((r) => r.isNotEmpty && r.first.contains('-Nov-2026 ')),
      isNotEmpty,
    );
    final dates = [
      for (final r in rows)
        if (r.isNotEmpty && RegExp(r'^\d\d-\w{3}-\d{4}$').hasMatch(r.first))
          r.first,
    ];
    expect(dates, hasLength(2));
    expect(dates.map((d) => d.substring(0, 2)), ['27', '28']);
  });

  testWidgets('nothing to export, or a PDF that fails, is said', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, find.byTooltip('PDF export'));
    await tap(tester, key('export-period'));
    expect(find.text('No entries in these dates'), findsOneWidget);
    expect(tools.shared, isEmpty);

    await addSampleEntries(db);
    tools.pdfFails = true;
    await tap(tester, find.byTooltip('PDF export'));
    await tap(tester, key('export-period'));
    expect(find.text('The file could not be made. Try again.'), findsOneWidget);
    expect(tools.shared, isEmpty);
    expect(tester.takeException(), isNotNull); // reported, not swallowed
  });

  testWidgets('import: file, columns, check, import, done', (tester) async {
    await open(tester);
    await openImport(tester);
    expect(find.text('Step 1 of 4: File'), findsOneWidget);
    await tap(tester, key('choose-file'));
    expect(find.text('Step 2 of 4: Columns'), findsOneWidget);
    expect(find.text('Details · for example Salary'), findsOneWidget);
    await tap(tester, key('to-check'));
    expect(find.text('Ready: 2'), findsOneWidget);
    expect(find.text('Need a look: 1'), findsOneWidget);
    expect(find.text('Already here: 0'), findsOneWidget);
    expect(await db.query('entries'), isEmpty);
    await tap(tester, key('show-needsLook'));
    expect(find.text('Row 4: the date cannot be read'), findsOneWidget);
    expect(find.text('Salary'), findsNothing);
    await tap(tester, find.text('Import 2 entries'));
    expect(find.text('2 entries imported'), findsOneWidget);
    expect(find.text('1 line needs a look and was left out.'), findsOneWidget);
    await tap(tester, key('import-done'));
    // Back on the main screen, with them in the list and totals.
    expect(find.text('Salary'), findsOneWidget);
    expect(tester.widget<Text>(key('total-balance')).data, '₹4,879.50');

    // The same file again: everything is already here.
    await openImport(tester);
    await tap(tester, key('choose-file'));
    await tap(tester, key('to-check'));
    expect(find.text('Already here: 2'), findsOneWidget);
    expect(find.text('Nothing to import'), findsOneWidget);
    expect(enabled(tester, 'import'), isFalse);
  });

  testWidgets('import goes into the chosen account', (tester) async {
    final home = await addAccount(db, 'Home');
    await open(tester);
    await openImport(tester);
    await tap(tester, key('import-account'));
    await tap(tester, find.text('Home').last);
    await tap(tester, key('choose-file'));
    await tap(tester, key('to-check'));
    await tap(tester, key('import'));
    expect(await listEntries(db, 1, null), isEmpty);
    expect(await listEntries(db, home, null), hasLength(2));
  });

  testWidgets('a wrongly guessed column can be changed', (tester) async {
    tools.content = 'When,Money\n05/11/2026,-45\n';
    await open(tester);
    await openImport(tester);
    await tap(tester, key('choose-file'));
    expect(enabled(tester, 'to-check'), isFalse);
    expect(
      find.text('Choose the Date column and an amount column.'),
      findsOneWidget,
    );
    await tap(tester, key('column-0-0-skip'));
    await tap(tester, find.text('Date').last);
    await tap(tester, key('column-0-1-skip'));
    await tap(tester, find.text('Amount').last);
    // Choosing Date again elsewhere takes it from the first column.
    await tap(tester, key('column-0-1-amount'));
    await tap(tester, find.text('Date').last);
    expect(key('column-0-0-skip'), findsOneWidget);
    await tap(tester, key('column-0-1-date'));
    await tap(tester, find.text('Amount').last);
    await tap(tester, key('column-0-0-skip'));
    await tap(tester, find.text('Date').last);
    await tap(tester, key('to-check'));
    await tap(tester, key('import'));
    final e = (await listEntries(db, 1, null)).single;
    expect((e.income, e.paise), (false, 4500));
  });

  testWidgets('Back goes one step back; nothing is added', (tester) async {
    await open(tester);
    await openImport(tester);
    await tap(tester, key('choose-file'));
    await tap(tester, key('to-check'));
    await tap(tester, find.byType(BackButton));
    expect(find.text('Step 2 of 4: Columns'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Step 1 of 4: File'), findsOneWidget);
    await tap(tester, find.byType(BackButton));
    expect(key('add-income'), findsOneWidget);
    expect(await db.query('entries'), isEmpty);
  });

  testWidgets('a closed chooser, an empty or an old file', (tester) async {
    await open(tester);
    await openImport(tester);
    tools.content = null;
    await tap(tester, key('choose-file'));
    expect(find.text('Step 1 of 4: File'), findsOneWidget);
    tools.content = '\n\n';
    await tap(tester, key('choose-file'));
    expect(find.text('This file has nothing in it'), findsOneWidget);
    tools.content = '';
    await tap(tester, key('choose-file'));
    expect(find.textContaining('could not be read'), findsOneWidget);
    expect(find.text('Step 1 of 4: File'), findsOneWidget);
  });

  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('export and import, large text: no overflow ($locale)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await addSampleEntries(db);
      tools.content =
          'Date,A very long column name indeed,Income,Expense\n'
          '05/11/2026,${'long words ' * 8},999999999.99,\n'
          'someday,x,,9\n';
      await open(tester, locale: locale, size: const Size(320, 640));
      await tap(tester, find.byIcon(Icons.picture_as_pdf_outlined));
      expect(tester.takeException(), isNull);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      await tap(tester, key('more'));
      expect(tester.takeException(), isNull);
      await tap(tester, find.byType(PopupMenuItem<void>).at(2)); // Import
      for (final next in ['choose-file', 'to-check', 'import']) {
        expect(tester.takeException(), isNull, reason: 'before $next');
        await tap(tester, key(next));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
