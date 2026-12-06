import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../data/accounts.dart';
import '../../data/entries.dart';
import '../../l10n/app_localizations.dart';
import '../accounts/accounts_screen.dart';
import '../home/entry_list.dart';
import '../home/period_widgets.dart';
import '../shared/bottom_bar.dart';
import '../summary/summary_screen.dart' show Opened;

/// A month as it was read: the account, and each day's entries.
typedef _Month = ({Account account, Period period, List<Entry> entries});

/// Calendar: one account's month, each day with its income and expense.
/// A tap on a day closes it with that account and day, to open on the main
/// screen.
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.db,
    required this.account,
    required this.month,
    this.now = DateTime.now,
  });
  final Database db;

  /// The main screen's, to start with.
  final int account;

  /// Any day of the month to start on.
  final DateTime month;
  final DateTime Function() now;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late int _account = widget.account;
  late Period _period = Period(PeriodKind.month, widget.month);
  _Month? _read;

  /// Counts the readings, so a slow old one never replaces a newer one.
  int _reading = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final reading = ++_reading;
    final period = _period;
    final accounts = await listAccounts(widget.db);
    // The one on show may just have been deleted.
    final account = accounts.firstWhere(
      (a) => a.id == _account,
      orElse: () => accounts.first,
    );
    final entries = await listEntries(widget.db, account.id, period.range);
    if (!mounted || reading != _reading) return;
    _account = account.id;
    setState(
      () => _read = (account: account, period: period, entries: entries),
    );
  }

  void _step(int by) {
    _period = _period.step(by);
    _load();
  }

  Future<void> _openAccounts() async {
    final chosen = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => AccountsScreen(db: widget.db, now: widget.now),
      ),
    );
    if (!mounted) return;
    if (chosen != null) _account = chosen;
    // Read again even after Back: it may have been renamed or deleted.
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final read = _read;
    final sums = totals(read?.entries ?? const []);
    // With very large text the totals would hide the days.
    final large = largeText(context);
    final bar = read == null
        ? null
        : TotalsBar(income: sums.income, expense: sums.expense);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                t.calendar,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            // Whose month this is.
            if (read != null)
              Text(
                read.account.name,
                key: const Key('calendar-account'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textScaler: TextScaler.noScaling,
                style: const TextStyle(fontSize: 14),
              ),
          ],
        ),
        actions: [
          PopupMenuButton<void>(
            key: const Key('calendar-more'),
            itemBuilder: (_) => [
              PopupMenuItem(onTap: _openAccounts, child: Text(t.accounts)),
            ],
          ),
        ],
      ),
      body: read == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              children: [
                PeriodBar(
                  period: read.period,
                  today: widget.now(),
                  onStep: _step,
                ),
                _grid(t, read),
                if (large) bar!,
              ],
            ),
      bottomNavigationBar: bar == null || large ? null : BottomBar(child: bar),
    );
  }

  Widget _grid(AppL10n t, _Month read) {
    final first = read.period.range!.$1;
    final days = DateTime(first.year, first.month + 1, 0).day;
    // The weeks start on Sunday.
    final blanks = first.weekday % 7;
    final byDay = <int, List<Entry>>{};
    for (final e in read.entries) {
      (byDay[e.at.day] ??= []).add(e);
    }
    final line = BorderSide(color: Theme.of(context).dividerColor);
    Widget name(String day) => Padding(
      padding: const EdgeInsets.all(2),
      child: FittedBox(fit: BoxFit.scaleDown, child: Text(day)),
    );
    return Material(
      color: Theme.of(context).cardTheme.color,
      child: Table(
        // Sunday is on the left, as dates read, in Urdu too.
        textDirection: TextDirection.ltr,
        border: TableBorder.symmetric(inside: line, outside: line),
        children: [
          TableRow(
            children: [
              // 3 November 2024 was a Sunday.
              for (var i = 0; i < 7; i++)
                name(weekdayName(DateTime(2024, 11, 3 + i))),
            ],
          ),
          for (var start = 1 - blanks; start <= days; start += 7)
            TableRow(
              children: [
                for (var day = start; day < start + 7; day++)
                  day < 1 || day > days
                      ? const SizedBox()
                      : _cell(
                          t,
                          DateTime(first.year, first.month, day),
                          totals(byDay[day] ?? const []),
                        ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(AppL10n t, DateTime date, ({int income, int expense}) sums) {
    // A day with no entries stays blank (an amount is never zero).
    Widget amount(String key, int paise, Color color) => paise == 0
        ? const SizedBox()
        : FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatRupees(paise),
              key: Key('$key-${date.day}'),
              textDirection: TextDirection.ltr,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          );
    return Semantics(
      button: true,
      // The colours alone would not say which amount is which.
      label: [
        dayTitle(date),
        if (sums.income > 0) '${t.totalIncome} ${formatRupees(sums.income)}',
        if (sums.expense > 0) '${t.totalExpense} ${formatRupees(sums.expense)}',
      ].join(', '),
      excludeSemantics: true,
      onTap: () => _open(date),
      child: InkWell(
        key: Key('day-${date.day}'),
        onTap: () => _open(date),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Column(
              children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text('${date.day}')),
                amount('day-in', sums.income, balanceColor(context, 1)),
                amount('day-out', sums.expense, balanceColor(context, -1)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _open(DateTime date) => Navigator.pop<Opened>(context, (
    account: _account,
    period: Period(PeriodKind.day, date),
  ));
}
