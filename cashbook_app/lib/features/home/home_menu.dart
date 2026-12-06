import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';

/// The ☰ menu's places, in the order of spec §3.7. Repeat entries and About
/// join it in step 6.6.
enum MenuPlace {
  accounts,
  summary,
  calendar,
  transfer,
  repeats,
  names,
  cash,
  bin,
  backup,
  settings,
  about,
}

class HomeMenu extends StatelessWidget {
  const HomeMenu({super.key, required this.onChosen});
  final ValueChanged<MenuPlace> onChosen;

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final places = {
      MenuPlace.accounts: (Icons.account_balance_wallet_outlined, t.accounts),
      MenuPlace.summary: (Icons.summarize_outlined, t.accountSummary),
      MenuPlace.calendar: (Icons.calendar_month_outlined, t.calendar),
      MenuPlace.transfer: (Icons.swap_horiz, t.transfer),
      MenuPlace.repeats: (Icons.repeat, t.repeatEntries),
      MenuPlace.names: (Icons.label_outline, t.transactionNames),
      MenuPlace.cash: (Icons.payments_outlined, t.cashCalculator),
      MenuPlace.bin: (Icons.delete_outline, t.deletedTransactions),
      MenuPlace.backup: (Icons.backup_outlined, t.backupAndRestore),
      MenuPlace.settings: (Icons.settings_outlined, t.settings),
      MenuPlace.about: (Icons.info_outline, t.aboutTitle),
    };
    return Drawer(
      child: SafeArea(
        // Not a lazy list: every place must be reachable with large text.
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  t.appName,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              for (final MapEntry(key: place, value: (icon, name))
                  in places.entries)
                ListTile(
                  key: Key('menu-${place.name}'),
                  leading: Icon(icon),
                  title: Text(name, style: const TextStyle(fontSize: 17)),
                  onTap: () {
                    // The drawer closes first, so Back returns to the book.
                    Navigator.pop(context);
                    onChosen(place);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}
