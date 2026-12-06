import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';
import '../shared/name_dialog.dart';

/// The accounts list (spec §3.1): switch, add, rename, delete.
/// Closes with the id of the account that was tapped.
class AccountsScreen extends StatefulWidget {
  const AccountsScreen({super.key, required this.db, this.now = DateTime.now});
  final Database db;
  final DateTime Function() now;

  @override
  State<AccountsScreen> createState() => _AccountsScreenState();
}

class _AccountsScreenState extends State<AccountsScreen> {
  List<Account>? _accounts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await listAccounts(widget.db);
    if (mounted) setState(() => _accounts = accounts);
  }

  Future<void> _add() async {
    final t = AppL10n.of(context);
    final name = await askName(
      context,
      title: t.newAccount,
      label: t.accountName,
    );
    if (name == null) return;
    await addAccount(widget.db, name);
    await _load();
  }

  Future<void> _rename(Account a) async {
    final t = AppL10n.of(context);
    final name = await askName(
      context,
      title: t.renameAccount,
      label: t.accountName,
      name: a.name,
    );
    if (name == null) return;
    await renameAccount(widget.db, a.id, name);
    await _load();
  }

  Future<void> _delete(Account a) async {
    final t = AppL10n.of(context);
    final sure = await confirmDelete(
      context,
      t.deleteAccountAsk(a.name, a.entries),
    );
    if (!sure) return;
    await deleteAccount(widget.db, a.id, widget.now());
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final accounts = _accounts;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.accounts,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: accounts == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  for (final a in accounts) _row(t, a, accounts.length > 1),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: FilledButton.icon(
                      onPressed: _add,
                      style: FilledButton.styleFrom(
                        backgroundColor: CbColors.blue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(
                        t.newAccount,
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _row(AppL10n t, Account a, bool canDelete) => Card(
    key: Key('account-${a.id}'),
    child: Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: () => Navigator.pop(context, a.id),
            child: Padding(
              padding: const EdgeInsets.all(14),
              // The balance sits under the name, so large text still fits.
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserText(
                    a.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    formatRupees(a.balancePaise),
                    textDirection: TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 17,
                      color: balanceColor(context, a.balancePaise),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: t.rename,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _rename(a),
        ),
        IconButton(
          tooltip: t.delete,
          icon: const Icon(Icons.delete_outline),
          onPressed: canDelete ? () => _delete(a) : null,
        ),
      ],
    ),
  );
}
