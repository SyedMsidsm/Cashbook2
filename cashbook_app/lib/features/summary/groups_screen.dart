import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/groups.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';
import '../shared/name_dialog.dart';

/// Groups for Account Summary: make, edit, delete and put in order.
class GroupsScreen extends StatefulWidget {
  const GroupsScreen({super.key, required this.db});
  final Database db;

  @override
  State<GroupsScreen> createState() => _GroupsScreenState();
}

class _GroupsScreenState extends State<GroupsScreen> {
  List<Group>? _groups;
  List<Account> _accounts = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final groups = await listGroups(widget.db);
    final accounts = await listAccounts(widget.db);
    if (mounted) {
      setState(() {
        _groups = groups;
        _accounts = accounts;
      });
    }
  }

  /// A new group when [group] is null.
  Future<void> _edit(Group? group) async {
    final t = AppL10n.of(context);
    final groups = _groups!;
    final done = await showDialog<({String name, List<int> accounts})>(
      context: context,
      builder: (_) => _GroupDialog(
        title: group == null ? t.newGroup : t.editGroup,
        group: group,
        accounts: _accounts,
        groups: groups,
      ),
    );
    if (done == null) return;
    if (group == null) {
      await addGroup(widget.db, done.name, done.accounts);
    } else {
      await saveGroup(widget.db, group.id, done.name, done.accounts);
    }
    await _load();
  }

  Future<void> _delete(Group g) async {
    final sure = await confirmDelete(
      context,
      AppL10n.of(context).deleteGroupAsk(g.name),
    );
    if (!sure) return;
    await deleteGroup(widget.db, g.id);
    await _load();
  }

  Future<void> _move(int from, int to) async {
    final groups = [..._groups!];
    groups.insert(to, groups.removeAt(from));
    setState(() => _groups = groups);
    await orderGroups(widget.db, [for (final g in groups) g.id]);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final groups = _groups;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.groups,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: groups == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: groups.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                t.noGroups,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                          )
                        : ReorderableListView(
                            padding: const EdgeInsets.all(8),
                            buildDefaultDragHandles: false,
                            onReorderItem: _move,
                            children: [
                              for (final (i, g) in groups.indexed)
                                _row(t, g, i),
                            ],
                          ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton.icon(
                      onPressed: () => _edit(null),
                      style: FilledButton.styleFrom(
                        backgroundColor: CbColors.blue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(
                        t.newGroup,
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _row(AppL10n t, Group g, int index) => Card(
    key: Key('group-${g.id}'),
    child: Row(
      children: [
        ReorderableDragStartListener(
          index: index,
          child: Tooltip(
            message: t.moveGroup,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Icon(Icons.drag_handle),
            ),
          ),
        ),
        Expanded(
          child: UserText(
            g.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
        ),
        IconButton(
          tooltip: t.edit,
          icon: const Icon(Icons.edit_outlined),
          onPressed: () => _edit(g),
        ),
        IconButton(
          tooltip: t.delete,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(g),
        ),
      ],
    ),
  );
}

/// The name and the accounts of one group. An account already in another group
/// is shown with that group's name; ticking it moves it here.
class _GroupDialog extends StatefulWidget {
  const _GroupDialog({
    required this.title,
    required this.group,
    required this.accounts,
    required this.groups,
  });
  final String title;
  final Group? group;
  final List<Account> accounts;
  final List<Group> groups;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  late String _name = widget.group?.name ?? '';
  late final Set<int> _picked = {...?widget.group?.accountIds};

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final mine = widget.group?.id;
    return AlertDialog(
      scrollable: true,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            key: const Key('group-name'),
            initialValue: _name,
            autofocus: widget.group == null,
            maxLength: nameLength,
            textCapitalization: TextCapitalization.words,
            textDirection: directionOf(_name),
            decoration: InputDecoration(labelText: t.groupName),
            onChanged: (v) => setState(() => _name = v),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              t.groupAccounts,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final a in widget.accounts)
            CheckboxListTile(
              key: Key('pick-${a.id}'),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _picked.contains(a.id),
              title: UserText(a.name),
              subtitle: _elsewhere(t, a, mine),
              onChanged: (on) => setState(
                () => on! ? _picked.add(a.id) : _picked.remove(a.id),
              ),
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
                  // In the order of the accounts list.
                  accounts: [
                    for (final a in widget.accounts)
                      if (_picked.contains(a.id)) a.id,
                  ],
                )),
          child: Text(t.save),
        ),
      ],
    );
  }

  Widget? _elsewhere(AppL10n t, Account a, int? mine) {
    for (final g in widget.groups) {
      if (g.id != mine && g.accountIds.contains(a.id)) {
        return UserText(t.inGroup(g.name));
      }
    }
    return null;
  }
}
