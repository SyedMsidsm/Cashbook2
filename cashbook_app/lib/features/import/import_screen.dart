import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../core/table_reader.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/entries.dart';
import '../../data/import.dart';
import '../../l10n/app_localizations.dart';
import '../shared/bottom_bar.dart';

enum _Step { file, columns, check, done }

/// "Import old entries" (spec §3.5): choose the account and the file, match
/// the columns, check, import.
class ImportScreen extends StatefulWidget {
  const ImportScreen({
    super.key,
    required this.db,
    required this.account,
    this.tools = const PhoneTools(),
    this.now = DateTime.now,
  });

  final Database db;

  /// The account on screen, chosen to start with.
  final int account;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  _Step _step = _Step.file;
  late int _account = widget.account;
  List<Account> _accounts = const [];

  List<TableSheet> _sheets = const [];
  int _sheet = 0;
  int _headerRow = 0;
  List<ImportField> _mapping = const [];
  List<ImportRow> _rows = const [];

  /// Null shows every row on the Check step.
  RowStatus? _shown;
  int _imported = 0;
  String? _problem;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    listAccounts(widget.db).then((accounts) {
      if (mounted) setState(() => _accounts = accounts);
    });
  }

  Future<void> _choose() async {
    final t = AppL10n.of(context);
    if (_busy) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final file = await widget.tools.pickFile();
      if (file == null) return;
      // shortcut: read on the screen's own thread; fine for a few thousand
      // lines, move to another isolate if a big file ever freezes it.
      final sheets = [
        for (final s in readTableFile(file.bytes, file.name))
          if (!s.hidden && !s.isEmpty) s,
      ];
      if (!mounted) return;
      if (sheets.isEmpty) {
        setState(() => _problem = t.fileEmpty);
        return;
      }
      setState(() {
        _sheets = sheets;
        _useSheet(0);
        _step = _Step.columns;
      });
    } on TableFormatException catch (e) {
      if (!mounted) return;
      setState(
        () => _problem = switch (e.problem) {
          TableProblem.oldFormat => t.fileOldFormat,
          TableProblem.tooBig => t.fileTooBig,
          _ => t.fileUnreadable,
        },
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _problem = t.fileUnreadable);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _useSheet(int i) {
    final rows = _sheets[i].rows;
    _sheet = i;
    _headerRow = findHeaderRow(rows);
    final names = guessMapping(rows[_headerRow]);
    _mapping = [
      for (var c = 0; c < _sheets[i].columnCount; c++)
        c < names.length ? names[c] : ImportField.skip,
    ];
  }

  /// Enough is matched to read entries: a date and some amount.
  bool get _enough =>
      _mapping.contains(ImportField.date) &&
      (_mapping.contains(ImportField.amount) ||
          _mapping.contains(ImportField.income) ||
          _mapping.contains(ImportField.expense));

  Future<void> _check() async {
    if (_busy) return;
    setState(() => _busy = true);
    final rows = readRows(_sheets[_sheet].rows, _mapping, from: _headerRow + 1);
    checkRows(rows, await listEntries(widget.db, _account, null));
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _shown = null;
      _step = _Step.check;
      _busy = false;
    });
  }

  Future<void> _import() async {
    if (_busy) return;
    final t = AppL10n.of(context);
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final count = await importRows(widget.db, _account, _rows, widget.now());
      widget.tools.widgets.notice(
        'n10',
        'Import finished',
        '$count entries added.',
      );
      if (!mounted) return;
      setState(() {
        _imported = count;
        _step = _Step.done;
      });
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _problem = t.saveError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int _count(RowStatus status) => _rows.where((r) => r.status == status).length;

  /// Back goes one step back; from the first and last it leaves.
  void _back() {
    if (_busy) return;
    switch (_step) {
      case _Step.columns:
        setState(() => _step = _Step.file);
      case _Step.check:
        setState(() => _step = _Step.columns);
      case _Step.file || _Step.done:
        Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final steps = [t.stepFile, t.stepColumns, t.stepCheck, t.stepDone];
    final (body, action) = switch (_step) {
      _Step.file => (
        _fileStep(t),
        _action('choose-file', t.chooseFile, _busy ? null : _choose),
      ),
      _Step.columns => (
        _columnsStep(t),
        _action('to-check', t.next, _enough && !_busy ? _check : null),
      ),
      _Step.check => (
        _checkStep(t),
        _action(
          'import',
          t.importCount(_count(RowStatus.ready)),
          _count(RowStatus.ready) > 0 && !_busy ? _import : null,
        ),
      ),
      _Step.done => (
        _doneStep(t),
        _action('import-done', t.done, () => Navigator.pop(context)),
      ),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            t.importTitle,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        body: CustomScrollView(
          key: ValueKey(_step),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(12),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    Text(
                      t.stepOf(_step.index + 1, steps[_step.index]),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (_problem != null)
                      Text(
                        _problem!,
                        style: TextStyle(
                          fontSize: 16,
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ...body,
                  ],
                ),
              ),
            ),
            if (_step == _Step.check) _rowList(t),
          ],
        ),
        bottomNavigationBar: BottomBar(
          child: SafeArea(
            top: false,
            child: Padding(padding: const EdgeInsets.all(12), child: action),
          ),
        ),
      ),
    );
  }

  Widget _action(String key, String text, VoidCallback? onTap) => FilledButton(
    key: Key(key),
    onPressed: onTap,
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      backgroundColor: CbColors.zeroText,
      foregroundColor: Colors.white,
    ),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    ),
  );

  InputDecoration _box(String label) => InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    filled: true,
    fillColor: Theme.of(context).cardTheme.color,
  );

  Widget _picker<T>({
    required Key key,
    required String label,
    required T value,
    required Map<T, String> choices,
    required ValueChanged<T> onChanged,
  }) => DropdownButtonFormField<T>(
    key: key,
    initialValue: value,
    isExpanded: true,
    // Large text makes the choices taller.
    itemHeight: null,
    decoration: _box(label),
    items: [
      for (final MapEntry(:key, value: name) in choices.entries)
        DropdownMenuItem(value: key, child: Text(name)),
    ],
    onChanged: (v) => setState(() => onChanged(v as T)),
  );

  List<Widget> _fileStep(AppL10n t) => [
    if (_accounts.isNotEmpty)
      _picker<int>(
        key: const Key('import-account'),
        label: t.importInto,
        value: _account,
        choices: {for (final a in _accounts) a.id: a.name},
        onChanged: (v) => _account = v,
      ),
    Text(t.importHelp, style: const TextStyle(fontSize: 16)),
  ];

  List<Widget> _columnsStep(AppL10n t) {
    final rows = _sheets[_sheet].rows;
    final header = rows[_headerRow];
    final names = {
      ImportField.date: t.columnDate,
      ImportField.time: t.fieldTime,
      ImportField.type: t.fieldType,
      ImportField.amount: t.fieldAmount,
      ImportField.income: t.income,
      ImportField.expense: t.expense,
      ImportField.description: t.descriptionCategory,
      ImportField.notes: t.notes,
      ImportField.skip: t.fieldSkip,
    };
    // The first filled value under a column, to show what is in it.
    String example(int c) => rows
        .skip(_headerRow + 1)
        .map((r) => c < r.length ? r[c].trim() : '')
        .firstWhere((v) => v.isNotEmpty, orElse: () => '');
    return [
      if (_sheets.length > 1)
        _picker<int>(
          key: const Key('import-sheet'),
          label: t.sheet,
          value: _sheet,
          choices: {for (final (i, s) in _sheets.indexed) i: s.name},
          onChanged: _useSheet,
        ),
      Text(t.matchHelp, style: const TextStyle(fontSize: 16)),
      for (var c = 0; c < _mapping.length; c++)
        _picker<ImportField>(
          key: Key('column-$_sheet-$c-${_mapping[c].name}'),
          label: [
            if (c < header.length && header[c].trim().isNotEmpty)
              header[c].trim()
            else
              t.columnNumber(c + 1),
            if (example(c).isNotEmpty) t.forExample(example(c)),
          ].join(' · '),
          value: _mapping[c],
          choices: names,
          // Each meaning belongs to one column: the old one lets it go.
          onChanged: (v) => _mapping = [
            for (var i = 0; i < _mapping.length; i++)
              i == c
                  ? v
                  : (v != ImportField.skip && _mapping[i] == v
                        ? ImportField.skip
                        : _mapping[i]),
          ],
        ),
      if (!_enough)
        Text(
          t.needDateAmount,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ];
  }

  List<Widget> _checkStep(AppL10n t) {
    Widget chip(RowStatus status, String name) => ChoiceChip(
      key: Key('show-${status.name}'),
      label: Text('$name: ${_count(status)}'),
      selected: _shown == status,
      onSelected: (on) => setState(() => _shown = on ? status : null),
    );
    return [
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          chip(RowStatus.ready, t.rowReady),
          chip(RowStatus.needsLook, t.rowNeedsLook),
          chip(RowStatus.duplicate, t.rowDuplicate),
        ],
      ),
      Text(t.checkHelp, style: const TextStyle(fontSize: 15)),
    ];
  }

  Widget _rowList(AppL10n t) {
    final rows = [
      for (final r in _rows)
        if (_shown == null || r.status == _shown) r,
    ];
    return SliverList.builder(
      itemCount: rows.length,
      itemBuilder: (context, i) {
        final r = rows[i];
        final words = [
          r.description,
          r.notes,
        ].where((s) => s.isNotEmpty).join(' - ');
        final status = switch (r.problem) {
          RowProblem.noDate => t.problemDate,
          RowProblem.noAmount => t.problemAmount,
          RowProblem.noType => t.problemType,
          null when r.status == RowStatus.duplicate => t.rowDuplicate,
          null => t.rowReady,
        };
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
          child: ListTile(
            title: UserText(
              words.isNotEmpty ? words : t.rowNumber(r.sourceRow),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (r.day != null)
                  Text(barDate(r.day!), textDirection: TextDirection.ltr),
                if (r.paise != null && r.income != null)
                  Text(
                    '${r.income! ? t.income : t.expense} '
                    '${formatRupees(r.paise!)}',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: balanceColor(context, r.income! ? 1 : -1),
                    ),
                  ),
                Text(
                  r.status == RowStatus.needsLook
                      ? '${t.rowNumber(r.sourceRow)}: $status'
                      : status,
                  style: r.status == RowStatus.needsLook
                      ? TextStyle(color: Theme.of(context).colorScheme.error)
                      : null,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _doneStep(AppL10n t) => [
    const Icon(Icons.check_circle, size: 64, color: CbColors.green),
    Text(
      t.importedCount(_imported),
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
    ),
    if (_count(RowStatus.needsLook) > 0)
      Text(t.leftOut(_count(RowStatus.needsLook)), textAlign: TextAlign.center),
  ];
}
