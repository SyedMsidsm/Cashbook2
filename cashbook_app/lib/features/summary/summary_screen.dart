import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/account_look.dart';
import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/export.dart';
import '../../data/groups.dart';
import '../../l10n/app_localizations.dart';
import '../home/period_widgets.dart';
import 'groups_screen.dart';

/// What a tap on an account closes the screen with: open it, in that period.
typedef Opened = ({int account, Period period});

/// Account Summary (spec §3.7): each account's Total Income, Total Expense and
/// Balance for a period. Accounts can be put in groups, each with its own
/// total, and the Grand total comes with the first group.
class SummaryScreen extends StatefulWidget {
  const SummaryScreen({
    super.key,
    required this.db,
    required this.period,
    this.tools = const PhoneTools(),
    this.now = DateTime.now,
  });
  final Database db;

  /// The one on the main screen, to start with.
  final Period period;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen> {
  late Period _period = widget.period;

  /// The figures, with the period they belong to.
  ({Period period, List<Summary> accounts, List<Group> groups})? _read;

  /// The groups he has opened; kept for next time.
  final _open = <int>{};
  Map<int, Look> _looks = const {};
  bool _making = false;

  @override
  void initState() {
    super.initState();
    _load();
    readOpenGroups().then((ids) {
      if (mounted) setState(() => _open.addAll(ids));
    });
  }

  Future<void> _load() async {
    final period = _period;
    final accounts = await accountSummary(widget.db, period.range);
    final groups = await listGroups(widget.db);
    final looks = await accountLooks(widget.db);
    if (!mounted || period != _period) return;
    _looks = looks;
    setState(
      () => _read = (period: period, accounts: accounts, groups: groups),
    );
  }

  void _show(Period period) {
    _period = period;
    _load();
  }

  Future<void> _pdf() async {
    final read = _read;
    if (read == null || _making) return;
    _making = true;
    final t = AppL10n.of(context);
    final urdu = Localizations.localeOf(context).languageCode == 'ur';
    final messenger = ScaffoldMessenger.of(context);
    void say(String message) => messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    try {
      say(t.makingFile);
      final folder = await widget.tools.shareFolder();
      final path =
          '${folder.path}/'
          '${exportFileName(t, t.accountSummary, read.period.range, 'pdf')}';
      await widget.tools.makePdf(
        summaryPdfPage(
          t,
          read.period.range,
          read.accounts,
          rtl: urdu,
          groups: read.groups,
        ),
        path,
      );
      await widget.tools.shareFile(path);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      say(t.exportError);
    } finally {
      _making = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final read = _read;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            t.accountSummary,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        actions: [
          IconButton(
            tooltip: t.groups,
            icon: const Icon(Icons.workspaces_outlined),
            onPressed: () async {
              await Navigator.push<void>(
                context,
                MaterialPageRoute(builder: (_) => GroupsScreen(db: widget.db)),
              );
              await _load();
            },
          ),
          IconButton(
            tooltip: t.pdfExport,
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: _pdf,
          ),
        ],
      ),
      body: read == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                children: [
                  PeriodChips(
                    kind: read.period.kind,
                    onChosen: (k) => _show(Period(k, _period.at)),
                  ),
                  PeriodBar(
                    period: read.period,
                    today: widget.now(),
                    onStep: (by) => _show(_period.step(by)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(t.summaryHelp),
                  ),
                  ..._body(t, read),
                ],
              ),
            ),
    );
  }

  /// The groups first, each with its accounts when opened, then the accounts
  /// in no group, then the Grand total (only once there is a group).
  List<Widget> _body(
    AppL10n t,
    ({Period period, List<Summary> accounts, List<Group> groups}) read,
  ) {
    final byId = {for (final a in read.accounts) a.id: a};
    final grouped = {for (final g in read.groups) ...g.accountIds};
    return [
      for (final g in read.groups) ..._group(t, g, byId, read.period),
      for (final a in read.accounts)
        if (!grouped.contains(a.id)) _card(t, a, read.period),
      if (read.groups.isNotEmpty)
        _totals(
          t,
          key: const Key('grand-total'),
          name: t.grandTotal,
          income: read.accounts.fold(0, (sum, a) => sum + a.income),
          expense: read.accounts.fold(0, (sum, a) => sum + a.expense),
        ),
    ];
  }

  List<Widget> _group(
    AppL10n t,
    Group g,
    Map<int, Summary> byId,
    Period period,
  ) {
    final mine = [for (final id in g.accountIds) ?byId[id]];
    final open = _open.contains(g.id);
    return [
      _totals(
        t,
        key: Key('group-${g.id}'),
        name: g.name,
        income: mine.fold(0, (sum, a) => sum + a.income),
        expense: mine.fold(0, (sum, a) => sum + a.expense),
        open: open,
        onTap: () {
          setState(() => open ? _open.remove(g.id) : _open.add(g.id));
          saveOpenGroups(_open);
        },
      ),
      if (open)
        for (final a in mine)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 16),
            child: _card(t, a, period),
          ),
    ];
  }

  /// A card of totals: a group, or the Grand total. [open] is null when it
  /// does not open.
  Widget _totals(
    AppL10n t, {
    required Key key,
    required String name,
    required int income,
    required int expense,
    bool? open,
    VoidCallback? onTap,
  }) => _figures(
    t,
    key: key,
    name: name,
    income: income,
    expense: expense,
    onTap: onTap,
    open: open,
    filled: true,
  );

  Widget _card(AppL10n t, Summary a, Period period) => _figures(
    t,
    key: Key('summary-${a.id}'),
    name: a.name,
    look: _looks[a.id],
    income: a.income,
    expense: a.expense,
    onTap: () =>
        Navigator.pop<Opened>(context, (account: a.id, period: period)),
  );

  Widget _figures(
    AppL10n t, {
    required Key key,
    required String name,
    required int income,
    required int expense,
    required VoidCallback? onTap,
    Look? look,
    bool? open,
    bool filled = false,
  }) {
    final balance = income - expense;
    // With large text the amount drops under its name.
    Widget line(String name, int paise, Color color) => Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      children: [
        Text(name),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatRupees(paise),
            textDirection: TextDirection.ltr,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
    return Card(
      key: key,
      color: filled ? Theme.of(context).colorScheme.secondaryContainer : null,
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              Row(
                spacing: 8,
                children: [
                  if (look != null)
                    AccountDot(color: look.color, icon: look.icon),
                  Expanded(
                    child: UserText(
                      name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (open != null)
                    Icon(open ? Icons.expand_less : Icons.expand_more),
                ],
              ),
              line(t.totalIncome, income, balanceColor(context, 1)),
              line(t.totalExpense, expense, balanceColor(context, -1)),
              const Divider(height: 8),
              line(t.balance, balance, balanceColor(context, balance)),
            ],
          ),
        ),
      ),
    );
  }
}
