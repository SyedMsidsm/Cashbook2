import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/text_direction.dart';
import '../../data/categories.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';
import '../shared/name_dialog.dart';

/// Transaction names (spec §3.7): the saved names of income and of expense.
/// Add, rename, delete.
class NamesScreen extends StatefulWidget {
  const NamesScreen({super.key, required this.db});
  final Database db;

  @override
  State<NamesScreen> createState() => _NamesScreenState();
}

class _NamesScreenState extends State<NamesScreen> {
  bool _income = true;
  List<Category>? _names;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final income = _income;
    final names = await listCategories(widget.db, income);
    if (mounted && income == _income) setState(() => _names = names);
  }

  void _show(bool income) {
    setState(() {
      _income = income;
      _names = null;
    });
    _load();
  }

  /// A new name, or [old] renamed.
  Future<void> _edit([Category? old]) async {
    final t = AppL10n.of(context);
    final name = await askName(
      context,
      title: old == null ? t.newName : t.renameName,
      label: t.nameLabel,
      name: old?.name ?? '',
    );
    if (name == null) return;
    final saved = await saveCategory(widget.db, _income, name, id: old?.id);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(t.nameTaken),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
    await _load();
  }

  Future<void> _delete(Category c) async {
    final sure = await confirmDelete(
      context,
      AppL10n.of(context).deleteNameAsk(c.name),
    );
    if (!sure) return;
    await deleteCategory(widget.db, c.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final names = _names;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          t.transactionNames,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: names == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 8,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final income in [true, false])
                              ChoiceChip(
                                key: Key(income ? 'names-in' : 'names-out'),
                                label: Text(income ? t.income : t.expense),
                                selected: income == _income,
                                onSelected: (_) => _show(income),
                              ),
                          ],
                        ),
                        Text(t.transactionNamesHelp),
                      ],
                    ),
                  ),
                  for (final c in names)
                    Card(
                      key: Key('category-${c.id}'),
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(start: 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: UserText(
                                c.name,
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                            IconButton(
                              tooltip: t.rename,
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _edit(c),
                            ),
                            IconButton(
                              tooltip: t.delete,
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () => _delete(c),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: FilledButton.icon(
                      onPressed: _edit,
                      style: FilledButton.styleFrom(
                        backgroundColor: CbColors.blue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                      ),
                      icon: const Icon(Icons.add),
                      label: Text(
                        t.newName,
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
