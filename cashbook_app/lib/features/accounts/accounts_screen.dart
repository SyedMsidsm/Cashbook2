import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/account_look.dart';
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
  Map<int, Look> _looks = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await listAccounts(widget.db);
    final looks = await accountLooks(widget.db);
    // Pinned ones first, in the order they were pinned; the rest as before.
    accounts.sort((a, b) {
      final x = looks[a.id]?.pin, y = looks[b.id]?.pin;
      return x == null && y == null
          ? 0
          : x == null
          ? 1
          : y == null
          ? -1
          : x.compareTo(y);
    });
    if (mounted) {
      setState(() {
        _accounts = accounts;
        _looks = looks;
      });
    }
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
    final look = _looks[a.id];
    final done = await showDialog<({String name, int? color, int? icon})>(
      context: context,
      builder: (_) => _EditDialog(
        title: t.renameAccount,
        name: a.name,
        color: look?.color,
        icon: look?.icon,
      ),
    );
    if (done == null) return;
    await renameAccount(widget.db, a.id, done.name);
    await setLook(widget.db, a.id, color: done.color, icon: done.icon);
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
              child: Row(
                spacing: 10,
                children: [
                  AccountDot(
                    color: _looks[a.id]?.color,
                    icon: _looks[a.id]?.icon,
                  ),
                  Expanded(child: _nameAndBalance(a)),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: _looks[a.id]?.pin == null ? t.pinAccount : t.unpinAccount,
          icon: Icon(
            _looks[a.id]?.pin == null
                ? Icons.push_pin_outlined
                : Icons.push_pin,
          ),
          onPressed: () async {
            await pinAccount(
              widget.db,
              a.id,
              pinned: _looks[a.id]?.pin == null,
            );
            await _load();
          },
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

  Widget _nameAndBalance(Account a) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      UserText(
        a.name,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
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
  );
}

/// The name, color and icon of an account.
class _EditDialog extends StatefulWidget {
  const _EditDialog({
    required this.title,
    required this.name,
    required this.color,
    required this.icon,
  });
  final String title;
  final String name;
  final int? color;
  final int? icon;

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late String _name = widget.name;
  late int? _color = widget.color;
  late int? _icon = widget.icon;

  /// One round choice; [i] null is "None".
  Widget _choice(
    String kind,
    int? i,
    int? chosen,
    void Function(int?) set,
    Widget face,
  ) => InkResponse(
    key: Key('$kind-${i ?? 'none'}'),
    onTap: () => setState(() => set(i)),
    child: Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          width: 3,
          color: i == chosen
              ? Theme.of(context).colorScheme.primary
              : Colors.transparent,
        ),
      ),
      child: face,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final none = Icon(Icons.block, color: Theme.of(context).disabledColor);
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            initialValue: widget.name,
            autofocus: true,
            maxLength: nameLength,
            textCapitalization: TextCapitalization.words,
            textDirection: directionOf(_name),
            decoration: InputDecoration(labelText: t.accountName),
            onChanged: (v) => setState(() => _name = v),
          ),
          Text(
            t.accountColor,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            children: [
              _choice(
                'color',
                null,
                _color,
                (i) => _color = i,
                Tooltip(message: t.lookNone, child: none),
              ),
              for (final (i, c) in accountColors.indexed)
                _choice(
                  'color',
                  i,
                  _color,
                  (i) => _color = i,
                  CircleAvatar(radius: 13, backgroundColor: c),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            t.accountIcon,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Wrap(
            children: [
              _choice(
                'icon',
                null,
                _icon,
                (i) => _icon = i,
                Tooltip(message: t.lookNone, child: none),
              ),
              for (final (i, ic) in accountIcons.indexed)
                _choice('icon', i, _icon, (i) => _icon = i, Icon(ic)),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        TextButton(
          onPressed: _name.trim().isEmpty
              ? null
              : () => Navigator.pop(context, (
                  name: _name.trim(),
                  color: _color,
                  icon: _icon,
                )),
          child: Text(t.save),
        ),
      ],
    );
  }
}
