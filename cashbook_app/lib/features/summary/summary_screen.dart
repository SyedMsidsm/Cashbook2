import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/export.dart';
import '../../l10n/app_localizations.dart';
import '../home/period_widgets.dart';

/// What a tap on an account closes the screen with: open it, in that period.
typedef Opened = ({int account, Period period});

/// Account Summary (spec §3.7): each account's Total Income, Total Expense and
/// Balance for a period. There is no grand total.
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
  ({Period period, List<Summary> accounts})? _read;
  bool _making = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final period = _period;
    final accounts = await accountSummary(widget.db, period.range);
    if (!mounted || period != _period) return;
    setState(() => _read = (period: period, accounts: accounts));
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
        summaryPdfPage(t, read.period.range, read.accounts, rtl: urdu),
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
                  for (final a in read.accounts) _card(t, a, read.period),
                ],
              ),
            ),
    );
  }

  Widget _card(AppL10n t, Summary a, Period period) {
    final balance = a.income - a.expense;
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
      key: Key('summary-${a.id}'),
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      child: InkWell(
        onTap: () =>
            Navigator.pop<Opened>(context, (account: a.id, period: period)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 4,
            children: [
              UserText(
                a.name,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              line(t.totalIncome, a.income, balanceColor(context, 1)),
              line(t.totalExpense, a.expense, balanceColor(context, -1)),
              const Divider(height: 8),
              line(t.balance, balance, balanceColor(context, balance)),
            ],
          ),
        ),
      ),
    );
  }
}
