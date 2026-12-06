import 'package:cashbook_app/core/settings.dart';
import 'package:cashbook_app/core/widget_link.dart';
import 'package:cashbook_app/features/settings/settings_screen.dart';
import 'package:cashbook_app/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Settings > Add widgets to the home screen.
class ListedWidgets extends WidgetLink {
  final added = <String>[];
  bool works = true;

  @override
  Future<List<({String id, String title, String about})>> list() async => [
    (id: 'a.One', title: 'Month balance', about: 'This month’s balance'),
    (id: 'a.Two', title: 'Today', about: 'Today’s income and expense'),
  ];

  @override
  Future<bool> add(String id) async {
    added.add(id);
    return works;
  }
}

void main() {
  Future<ListedWidgets> open(WidgetTester tester) async {
    final fake = ListedWidgets();
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: SettingsScreen(settings: AppSettings(), widgets: fake),
      ),
    );
    await tester.ensureVisible(find.byKey(const Key('add-widgets')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('add-widgets')));
    await tester.pumpAndSettle();
    return fake;
  }

  testWidgets('every widget is listed and Add asks the phone for it', (
    tester,
  ) async {
    final fake = await open(tester);
    expect(find.text('Month balance'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.byKey(const Key('add-a.Two')));
    await tester.pump();
    expect(fake.added, ['a.Two']);
    expect(find.textContaining('Say yes'), findsOneWidget);
  });

  testWidgets('says how to add it by hand when the phone cannot', (
    tester,
  ) async {
    final fake = await open(tester);
    fake.works = false;
    await tester.tap(find.byKey(const Key('add-a.One')));
    await tester.pump();
    expect(find.textContaining('Press and hold'), findsOneWidget);
  });
}
