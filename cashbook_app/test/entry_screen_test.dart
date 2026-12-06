import 'dart:convert';
import 'dart:io';

import 'package:cashbook_app/core/phone_tools.dart';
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

/// A one-dot picture.
final _dot = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGNgYGD4DwABBAEA'
  'X8r5AwAAAABJRU5ErkJggg==',
);

class FakeTools extends PhoneTools {
  FakeTools(this.folder);
  final Directory folder;

  /// What voice typing hears; null means the phone has none.
  String? heard = 'paid in full';
  final languages = <String>[];

  /// For each photo asked for: true for the camera.
  final sources = <bool>[];

  /// False means he closed the camera without a photo.
  bool snaps = true;
  var _photos = 0;

  @override
  Future<String?> pickPhoto({required bool camera}) async {
    sources.add(camera);
    if (!snaps) return null;
    final shot = File('${folder.path}/camera_${_photos++}.jpg')
      ..writeAsBytesSync(_dot);
    return shot.path;
  }

  @override
  Future<String?> listen(String language) async {
    languages.add(language);
    if (heard == null) throw PlatformException(code: 'unavailable');
    return heard;
  }

  @override
  Future<BillPhotos> billPhotos() async =>
      BillPhotos(Directory('${folder.path}/bills'));

  List<File> get saved {
    final bills = Directory('${folder.path}/bills');
    return bills.existsSync() ? bills.listSync().cast<File>() : [];
  }
}

void main() {
  sqfliteFfiInit();
  late Database db;
  late FakeTools tools;
  final now = DateTime(2026, 11, 30, 18, 56);

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    tools = FakeTools(Directory.systemTemp.createTempSync('cashbook_entry'));
    db = await openCashDb(
      factory: databaseFactoryFfiNoIsolate,
      path: inMemoryDatabasePath,
    );
  });
  tearDown(() async {
    await db.close();
    try {
      tools.folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows may still hold a picture open; the system clears it later.
    }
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
        home: HomeScreen(db: Future.value(db), tools: tools, now: () => now),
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

  Future<void> write(WidgetTester tester, String box, String text) async {
    await tester.enterText(key(box), text);
    await tester.pumpAndSettle();
  }

  String inBox(WidgetTester tester, String box) =>
      tester.widget<TextField>(key(box)).controller!.text;

  String shown(WidgetTester tester, String name) =>
      tester.widget<Text>(key(name)).data!;

  Future<List<Entry>> saved() => listEntries(db, 1, null);

  Future<void> addBill(
    WidgetTester tester, [
    String from = 'Take a photo',
  ]) async {
    await tap(tester, find.text('Add Bills'));
    await tap(tester, find.text(from));
  }

  final leaveQuestion = find.textContaining('Leave without saving?');

  Future<int> oldEntry({
    int paise = 5000,
    List<Item> items = const [],
    List<String> photos = const [],
  }) => saveEntry(
    db,
    account: 1,
    income: false,
    paise: paise,
    at: DateTime(2026, 11, 20, 9, 5),
    description: 'Medical',
    notes: '',
    items: items,
    photos: photos,
    now: now,
  );

  testWidgets('Expense: date and time are now; Save and exit', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    expect(shown(tester, 'entry-date'), '30-Nov-2026');
    // The time sits beside the date, on two lines.
    expect(
      tester.getCenter(find.text('6:56\nPM')).dy,
      moreOrLessEquals(tester.getCenter(key('entry-date')).dy, epsilon: 2),
    );
    await write(tester, 'amount', '1,250.50');
    await write(tester, 'notes', 'two kilos');
    await write(tester, 'description', 'Groceries');
    await tap(tester, key('save-exit'));
    final e = (await saved()).single;
    expect(
      (e.income, e.paise, e.description, e.notes, e.at),
      (false, 125050, 'Groceries', 'two kilos', now),
    );
    // Back on the main screen, with the new total.
    expect(find.text('Groceries - two kilos'), findsOneWidget);
    expect(shown(tester, 'total-expense'), '₹1,250.50');
    expect(find.text('₹1,250.50 saved as an expense'), findsOneWidget);
  });

  testWidgets('Save and continue clears the boxes but keeps type and date', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-income'));
    await tap(tester, find.byTooltip('Day before'));
    await write(tester, 'amount', '100');
    await write(tester, 'description', 'Gift');
    await tap(tester, key('save-continue'));
    expect(inBox(tester, 'amount'), '');
    expect(inBox(tester, 'description'), '');
    expect(shown(tester, 'entry-date'), '29-Nov-2026');
    await write(tester, 'amount', '200');
    await tap(tester, key('save-continue'));
    await tap(tester, find.byType(BackButton));
    expect((await saved()).map((e) => (e.paise, e.income, e.at.day)), [
      (20000, true, 29),
      (10000, true, 29),
    ]);
    expect(shown(tester, 'total-income'), '₹300');
  });

  testWidgets('no amount, zero or nonsense saves nothing', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await tap(tester, key('save-exit'));
    expect(find.text('Enter an amount first'), findsOneWidget);
    for (final bad in ['0', '1.234', 'abc']) {
      await write(tester, 'amount', bad);
      await tap(tester, key('save-exit'));
      expect(find.text('Check the amount'), findsOneWidget, reason: bad);
    }
    expect(await saved(), isEmpty);
    expect(key('amount'), findsOneWidget);
  });

  testWidgets('two quick taps on Save save once', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await write(tester, 'amount', '10');
    await tester.tap(key('save-exit'));
    await tester.tap(key('save-exit'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(await saved(), hasLength(1));
  });

  testWidgets('the entry goes into the account on screen', (tester) async {
    final home = await addAccount(db, 'Home');
    await saveLastAccount(home);
    await open(tester);
    await tap(tester, key('add-income'));
    await write(tester, 'amount', '7');
    await tap(tester, key('save-exit'));
    expect(await saved(), isEmpty);
    expect(await listEntries(db, home, null), hasLength(1));
  });

  testWidgets('the type can be switched, with its own suggestions', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-income'));
    await tap(tester, key('description'));
    expect(find.widgetWithText(ListTile, 'Salary'), findsOneWidget);
    // A tap elsewhere closes the list, which lies over the switch.
    await tester.tapAt(const Offset(4, 600)); // the empty left edge
    await tester.pumpAndSettle();
    expect(find.byType(ListTile), findsNothing);
    await tap(tester, key('type-expense'));
    expect(find.widgetWithText(AppBar, 'Expense'), findsOneWidget);
    await tap(tester, key('description'));
    expect(find.widgetWithText(ListTile, 'Salary'), findsNothing);
    await write(tester, 'description', 'elec');
    await tap(tester, find.widgetWithText(ListTile, 'Electricity'));
    expect(inBox(tester, 'description'), 'Electricity');
    await write(tester, 'amount', '1');
    await tap(tester, key('save-exit'));
    expect((await saved()).single.income, isFalse);
  });

  testWidgets('a tap on an entry changes it; the time stays', (tester) async {
    final id = await oldEntry();
    await open(tester);
    await tap(tester, key('entry-$id'));
    expect(inBox(tester, 'amount'), '50');
    expect(inBox(tester, 'description'), 'Medical');
    expect(shown(tester, 'entry-date'), '20-Nov-2026');
    await write(tester, 'amount', '75.25');
    await tap(tester, find.byTooltip('Next day'));
    // Save and continue on a change saves it and goes back too.
    await tap(tester, key('save-continue'));
    final e = (await saved()).single;
    expect((e.id, e.paise, e.at), (id, 7525, DateTime(2026, 11, 21, 9, 5)));
    expect(shown(tester, 'total-expense'), '₹75.25');
  });

  testWidgets('the calendar changes the day and keeps the time', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await tap(tester, key('pick-date'));
    await tap(tester, find.text('12'));
    await tap(tester, find.text('OK'));
    expect(shown(tester, 'entry-date'), '12-Nov-2026');
    await write(tester, 'amount', '1');
    await tap(tester, key('save-exit'));
    expect((await saved()).single.at, DateTime(2026, 11, 12, 18, 56));
  });

  testWidgets('Back without saving changes nothing', (tester) async {
    final id = await oldEntry();
    await open(tester);
    await tap(tester, key('entry-$id'));
    await write(tester, 'amount', '999');
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Leave'));
    expect((await saved()).single.paise, 5000);
  });

  testWidgets('delete asks first; Keep keeps, Delete deletes', (tester) async {
    final id = await oldEntry();
    await open(tester);
    await tap(tester, key('entry-$id'));
    await tap(tester, find.byType(PopupMenuButton<void>));
    await tap(tester, find.text('Delete this entry'));
    expect(find.textContaining('Delete Medical (₹50)?'), findsOneWidget);
    await tap(tester, find.text('Keep'));
    expect(await saved(), hasLength(1));
    await tap(tester, find.byType(PopupMenuButton<void>));
    await tap(tester, find.text('Delete this entry'));
    await tap(tester, find.text('Delete'));
    expect(await saved(), isEmpty);
    expect(shown(tester, 'total-expense'), '₹0');
  });

  testWidgets('a new entry has no ⋮', (tester) async {
    await open(tester);
    await tap(tester, key('add-income'));
    expect(find.byType(PopupMenuButton<void>), findsNothing);
  });

  testWidgets('the calculator fills the amount', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await tap(tester, find.byTooltip('Calculator'));
    final use = find.widgetWithText(FilledButton, 'Use this amount');
    bool usable() => tester.widget<FilledButton>(use).onPressed != null;
    expect(usable(), isFalse);
    for (final bad in ['12+', '5-9', '0']) {
      await write(tester, 'calc-sum', bad);
      expect(usable(), isFalse, reason: bad);
    }
    await write(tester, 'calc-sum', '120+80-15');
    expect(shown(tester, 'calc-result'), '= ₹185');
    await tap(tester, use);
    expect(inBox(tester, 'amount'), '185');
  });

  testWidgets('items: the total fills the amount and is saved', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await tap(tester, find.text('Add Items'));
    Finder boxes(String label) => find.widgetWithText(TextFormField, label);
    await tester.enterText(boxes('Item').at(0), 'Rice');
    await tester.enterText(boxes('₹').at(0), '300');
    await tester.enterText(boxes('Item').at(1), 'Oil');
    await tester.enterText(boxes('₹').at(1), '1.234');
    await tester.pumpAndSettle();
    expect(shown(tester, 'items-total'), 'Check the amount');
    await tester.enterText(boxes('₹').at(1), '150.50');
    await tester.pumpAndSettle();
    expect(shown(tester, 'items-total'), 'Total ₹450.50');
    await tap(tester, find.text('Add a line'));
    expect(boxes('Item'), findsNWidgets(4));
    await tap(tester, find.text('Use the total'));
    expect(inBox(tester, 'amount'), '450.50');
    expect(find.text('2 items'), findsOneWidget);
    await tap(tester, key('save-exit'));
    final e = (await saved()).single;
    expect(e.paise, 45050);
    expect((await entryExtras(db, e.id)).items, [
      (name: 'Rice', paise: 30000),
      (name: 'Oil', paise: 15050),
    ]);
  });

  testWidgets('an item line is deleted only after asking', (tester) async {
    final id = await oldEntry(items: [(name: 'Rice', paise: 5000)]);
    await open(tester);
    await tap(tester, key('entry-$id'));
    await tap(tester, find.text('1 item'));
    await tap(tester, find.byTooltip('Delete this line'));
    expect(find.text('Delete the line Rice?'), findsOneWidget);
    await tap(tester, find.text('Keep'));
    expect(find.text('Rice'), findsOneWidget);
    await tap(tester, find.byTooltip('Delete this line'));
    await tap(tester, find.text('Delete'));
    await tap(tester, find.text('Use the total'));
    // No items left: the amount he had stays.
    expect(inBox(tester, 'amount'), '50');
    await tap(tester, key('save-exit'));
    expect((await entryExtras(db, id)).items, isEmpty);
  });

  testWidgets('a bill photo is kept only when the entry is saved', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    // Closing the choice, or the camera, adds nothing.
    await tap(tester, find.text('Add Bills'));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(tools.sources, isEmpty);
    tools.snaps = false;
    await addBill(tester);
    expect(key('bill-0'), findsNothing);
    tools.snaps = true;
    await addBill(tester);
    expect(key('bill-0'), findsOneWidget);
    expect(tools.saved, isEmpty);
    await write(tester, 'amount', '5');
    await tap(tester, key('save-exit'));
    final photos = (await entryExtras(db, (await saved()).single.id)).photos;
    expect(photos, hasLength(1));
    expect(tools.saved.single.path, endsWith(photos.single));
  });

  testWidgets('a bill is deleted after asking; the file goes on Save', (
    tester,
  ) async {
    final store = await tools.billPhotos();
    final source = File('${tools.folder.path}/s.jpg')..writeAsBytesSync(_dot);
    final name = store.add(source.path);
    final id = await oldEntry(photos: [name]);
    await open(tester);

    await tap(tester, key('entry-$id'));
    await tap(tester, key('bill-0'));
    await tap(tester, find.byTooltip('Delete this bill'));
    await tap(tester, find.text('Delete'));
    expect(key('bill-0'), findsNothing);
    // Leaving without saving keeps it.
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Leave'));
    expect(store.file(name).existsSync(), isTrue);

    await tap(tester, key('entry-$id'));
    await tap(tester, key('bill-0'));
    await tap(tester, find.byTooltip('Delete this bill'));
    await tap(tester, find.text('Delete'));
    await tap(tester, key('save-exit'));
    expect((await entryExtras(db, id)).photos, isEmpty);
    expect(store.file(name).existsSync(), isFalse);
  });

  testWidgets('bill photos go only when the bin is emptied', (tester) async {
    final store = await tools.billPhotos();
    final source = File('${tools.folder.path}/s.jpg')..writeAsBytesSync(_dot);
    final first = store.add(source.path);
    final second = store.add(source.path);
    final id = await oldEntry(photos: [first]);
    final home = await addAccount(db, 'Home');
    await saveEntry(
      db,
      account: home,
      income: true,
      paise: 1,
      at: now,
      description: '',
      notes: '',
      items: const [],
      photos: [second],
      now: now,
    );
    await open(tester);
    await tap(tester, key('entry-$id'));
    await tap(tester, find.byType(PopupMenuButton<void>));
    await tap(tester, find.text('Delete this entry'));
    await tap(tester, find.text('Delete'));
    expect(store.file(first).existsSync(), isTrue);

    await tap(tester, key('account-switcher'));
    await tap(
      tester,
      find.descendant(
        of: key('account-$home'),
        matching: find.byTooltip('Delete'),
      ),
    );
    await tap(tester, find.text('Delete'));
    expect(store.file(second).existsSync(), isTrue);

    await tap(tester, find.byType(BackButton));
    await tap(tester, find.byType(DrawerButton));
    await tap(tester, key('menu-bin'));
    await tap(tester, key('empty-bin'));
    await tap(tester, find.widgetWithText(TextButton, 'Empty bin'));
    expect(store.file(first).existsSync(), isFalse);
    expect(store.file(second).existsSync(), isFalse);
  });

  testWidgets('a bill can come from the phone’s photos', (tester) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await addBill(tester, "From the phone's photos");
    await addBill(tester);
    expect(tools.sources, [false, true]);
    await write(tester, 'amount', '5');
    await tap(tester, key('save-exit'));
    expect(
      (await entryExtras(db, (await saved()).single.id)).photos,
      hasLength(2),
    );
  });

  testWidgets('calculator buttons put + − × ÷ where the cursor is', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await write(tester, 'amount', '100');
    await tap(tester, find.byTooltip('Calculator'));
    final box = tester.widget<TextField>(key('calc-sum')).controller!;
    // Each sign, then the next number typed after it.
    for (final (sign, number) in [
      ('+', '60'),
      ('÷', '4'),
      ('×', '3'),
      ('−', '5'),
    ]) {
      await tap(tester, key('calc-$sign'));
      await write(tester, 'calc-sum', '${box.text}$number');
    }
    expect(box.text, '100+60÷4×3−5');
    expect(shown(tester, 'calc-result'), '= ₹140');
    // In the middle of the sum.
    box.selection = const TextSelection.collapsed(offset: 1);
    await tap(tester, key('calc-+'));
    expect(box.text, '1+00+60÷4×3−5');
    expect(box.selection.baseOffset, 2);
  });

  testWidgets('Back on an untouched entry just leaves', (tester) async {
    final id = await oldEntry(items: [(name: 'Rice', paise: 5000)]);
    await open(tester);
    await tap(tester, key('entry-$id'));
    await tap(tester, find.byType(BackButton));
    expect(leaveQuestion, findsNothing);
    expect(key('amount'), findsNothing);

    // A new one with only the type and date changed has nothing typed.
    await tap(tester, key('add-expense'));
    await tap(tester, key('type-income'));
    await tap(tester, find.byTooltip('Day before'));
    await tap(tester, find.byType(BackButton));
    expect(leaveQuestion, findsNothing);
    expect(key('amount'), findsNothing);
  });

  testWidgets('the phone’s Back asks before dropping what was typed', (
    tester,
  ) async {
    await open(tester);
    for (final box in ['amount', 'notes', 'description']) {
      await tap(tester, key('add-expense'));
      await write(tester, box, '5');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(leaveQuestion, findsOneWidget, reason: box);
      await tap(tester, find.text('Keep editing'));
      expect(inBox(tester, box), '5');
      await tap(tester, find.byType(BackButton));
      await tap(tester, find.text('Leave'));
      expect(key('amount'), findsNothing);
    }
    expect(await saved(), isEmpty);
  });

  testWidgets('Back asks after a photo, or a change of type or date', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await addBill(tester);
    await tap(tester, find.byType(BackButton));
    await tap(tester, find.text('Leave'));

    final id = await oldEntry();
    await tap(tester, find.byTooltip('Search entries'));
    await tap(tester, find.byTooltip('Search entries'));
    await tap(tester, key('period-all'));
    for (final change in [key('type-income'), find.byTooltip('Next day')]) {
      await tap(tester, key('entry-$id'));
      await tap(tester, change);
      await tap(tester, find.byType(BackButton));
      expect(leaveQuestion, findsOneWidget);
      await tap(tester, find.text('Leave'));
    }
  });

  testWidgets('after Save and continue there is nothing to ask about', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await write(tester, 'amount', '5');
    await addBill(tester);
    await tap(tester, key('save-continue'));
    await tap(tester, find.byType(BackButton));
    expect(leaveQuestion, findsNothing);
    expect(key('amount'), findsNothing);
  });

  testWidgets('bug: the suggestions never lie over the Save buttons', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tap(tester, key('description'));
    expect(find.byType(ListTile), findsWidgets);
    final list = tester.getRect(find.byType(ListView).last);
    expect(
      list.bottom,
      lessThanOrEqualTo(tester.getRect(key('description')).top + 1),
    );
    expect(list.overlaps(tester.getRect(key('save-exit'))), isFalse);
  });

  testWidgets('Urdu typed in an entry reads from the right, English as usual', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    TextDirection? way(String box) =>
        tester.widget<TextField>(key(box)).textDirection;
    for (final box in ['notes', 'description']) {
      await write(tester, box, 'Rent');
      expect(way(box), isNull, reason: box);
      await write(tester, box, 'کرایہ ادا کیا۔');
      expect(way(box), TextDirection.rtl, reason: box);
      await write(tester, box, '');
      expect(way(box), isNull, reason: box);
    }
    await tap(tester, find.text('Add Items'));
    final item = find.widgetWithText(TextFormField, 'Item').first;
    await tester.enterText(item, 'چاول');
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<EditableText>(
            find.descendant(of: item, matching: find.byType(EditableText)),
          )
          .textDirection,
      TextDirection.rtl,
    );
    await tester.enterText(find.widgetWithText(TextFormField, '₹').first, '5');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Use the total'));
    await write(tester, 'description', 'کرایہ');
    await write(tester, 'notes', 'نومبر');
    await tap(tester, key('save-exit'));
    final e = (await saved()).single;
    expect((e.description, e.notes), ('کرایہ', 'نومبر'));
    expect((await entryExtras(db, e.id)).items.single.name, 'چاول');
    // On the main screen it reads right to left but stays in its column.
    final row = tester.widget<Text>(find.text('کرایہ - نومبر'));
    expect(
      (row.textDirection, row.textAlign),
      (TextDirection.rtl, TextAlign.left),
    );
    // And it can be searched for in Urdu.
    await tap(tester, find.byTooltip('Search entries'));
    await tester.enterText(find.byType(TextField), 'کرا');
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).textDirection,
      TextDirection.rtl,
    );
    expect(find.text('کرایہ - نومبر'), findsOneWidget);
  });

  testWidgets('voice typing adds to the notes, in the app’s language', (
    tester,
  ) async {
    await open(tester);
    await tap(tester, key('add-expense'));
    await write(tester, 'notes', 'Rent');
    await tap(tester, find.byTooltip('Speak the notes'));
    expect(inBox(tester, 'notes'), 'Rent paid in full');
    expect(tools.languages, ['en-IN']);
    tools.heard = null;
    await tap(tester, find.byTooltip('Speak the notes'));
    expect(find.text('This phone has no voice typing'), findsOneWidget);
    expect(inBox(tester, 'notes'), 'Rent paid in full');
  });

  testWidgets('opening a search result remembers the search', (tester) async {
    final id = await oldEntry();
    await open(tester);
    await tap(tester, find.byTooltip('Search entries'));
    await tester.enterText(find.byType(TextField), 'medi');
    await tester.pumpAndSettle();
    await tap(tester, key('entry-$id'));
    expect(await oldSearches(db), ['medi']);
  });

  for (final locale in const [Locale('en'), Locale('ur')]) {
    testWidgets('entry screen, large text: no overflow ($locale)', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final id = await oldEntry(
        paise: 99999999999,
        items: [(name: 'Rice', paise: 99999999999)],
      );
      await open(tester, locale: locale, size: const Size(320, 640));
      // With text this large the entry starts below the fold.
      await tester.scrollUntilVisible(
        key('entry-$id'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tap(tester, key('entry-$id'));
      expect(key('amount'), findsOneWidget);
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      // The calculator and the items sheet, keyboard up.
      await tap(tester, find.byIcon(Icons.calculate_outlined));
      expect(tester.takeException(), isNull);
      Navigator.of(tester.element(key('calc-sum'))).pop();
      await tester.pumpAndSettle();
      await tap(tester, find.byIcon(Icons.format_list_bulleted));
      expect(tester.takeException(), isNull);
    });
  }
}
