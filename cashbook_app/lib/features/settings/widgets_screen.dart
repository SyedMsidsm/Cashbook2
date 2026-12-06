import 'package:material_ui/material_ui.dart';

import '../../core/widget_link.dart';
import '../../l10n/app_localizations.dart';

/// Every home screen widget with an Add button; the phone asks where to put it.
class WidgetsScreen extends StatelessWidget {
  const WidgetsScreen({super.key, required this.widgets});
  final WidgetLink widgets;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.addWidgets,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder(
          future: widgets.list(),
          builder: (context, snapshot) {
            final all = snapshot.data ?? [];
            return ListView(
              padding: const EdgeInsets.all(8),
              children: [
                for (final w in all)
                  Card(
                    child: ListTile(
                      key: Key('widget-${w.id}'),
                      title: Text(
                        w.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(w.about),
                      trailing: FilledButton(
                        key: Key('add-${w.id}'),
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          final asked = await widgets.add(w.id);
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                asked ? t.addWidgetAsked : t.addWidgetNo,
                              ),
                            ),
                          );
                        },
                        child: Text(t.addWidget),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
