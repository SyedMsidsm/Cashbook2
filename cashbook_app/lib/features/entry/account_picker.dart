import 'package:material_ui/material_ui.dart';

import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../l10n/app_localizations.dart';

/// "Accounts": a search box over the list; tapping one answers with its id.
class AccountPicker extends StatefulWidget {
  const AccountPicker({super.key, required this.accounts});
  final List<Account> accounts;

  @override
  State<AccountPicker> createState() => _AccountPickerState();
}

class _AccountPickerState extends State<AccountPicker> {
  String _typed = '';

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final q = _typed.trim().toLowerCase();
    final shown = [
      for (final a in widget.accounts)
        if (a.name.toLowerCase().contains(q)) a,
    ];
    return AlertDialog(
      title: Text(t.accounts),
      contentPadding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                key: const Key('account-search'),
                onChanged: (v) => setState(() => _typed = v),
                decoration: InputDecoration(
                  hintText: t.search,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final a in shown)
                    ListTile(
                      key: Key('account-${a.id}'),
                      title: UserText(a.name),
                      onTap: () => Navigator.pop(context, a.id),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
      ],
    );
  }
}
