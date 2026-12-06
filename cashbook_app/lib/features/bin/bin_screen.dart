import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../core/text_direction.dart';
import '../../data/bin.dart';
import '../../data/entries.dart';
import '../../l10n/app_localizations.dart';
import '../shared/confirm_delete.dart';
import '../shared/remove_photos.dart';

/// Deleted Transactions (spec §3.7): restore, delete forever, empty the bin.
class BinScreen extends StatefulWidget {
  const BinScreen({
    super.key,
    required this.db,
    this.tools = const PhoneTools(),
    this.now = DateTime.now,
  });
  final Database db;
  final PhoneTools tools;
  final DateTime Function() now;

  @override
  State<BinScreen> createState() => _BinScreenState();
}

class _BinScreenState extends State<BinScreen> {
  List<Binned>? _entries;

  /// True while one change is running, so a second tap does nothing.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _change(
      () async =>
          removePhotos(widget.tools, await purgeBin(widget.db, widget.now())),
    );
  }

  /// Runs [job], then reads the bin again.
  Future<void> _change(Future<void> Function() job, [String? done]) async {
    if (_busy) return;
    _busy = true;
    String? message = done;
    try {
      await job();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) message = AppL10n.of(context).saveError;
    }
    final entries = await listBin(widget.db);
    _busy = false;
    if (!mounted) return;
    setState(() => _entries = entries);
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  Future<void> _forever(Binned b) async {
    final t = AppL10n.of(context);
    final money = formatRupees(b.entry.paise);
    final sure = await confirmDelete(
      context,
      b.entry.transfer == null
          ? t.deleteForeverAsk(money)
          : t.deleteTransferForeverAsk(money),
      delete: t.deleteForever,
    );
    if (!sure) return;
    await _change(
      () async => removePhotos(
        widget.tools,
        await deleteForever(widget.db, [b.entry.id]),
      ),
    );
  }

  Future<void> _empty() async {
    final t = AppL10n.of(context);
    final sure = await confirmDelete(
      context,
      t.emptyBinAsk,
      delete: t.emptyBin,
    );
    if (!sure) return;
    await _change(
      () async => removePhotos(widget.tools, await emptyBin(widget.db)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            t.deletedTransactions,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
      ),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(8),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(t.binHelp),
                  ),
                  if (entries.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(t.binEmpty, textAlign: TextAlign.center),
                    )
                  else ...[
                    for (final b in entries) _row(t, b),
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: OutlinedButton.icon(
                        key: const Key('empty-bin'),
                        onPressed: _empty,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                        icon: const Icon(Icons.delete_forever_outlined),
                        label: Text(t.emptyBin),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _row(AppL10n t, Binned b) {
    final e = b.entry;
    final details = entryDetails(e);
    return Card(
      key: Key('binned-${e.id}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 2,
          children: [
            UserText(
              t.binAccount(b.account),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text('${barDate(e.at)} ${clockTime(e.at)}'),
            if (details.isNotEmpty) UserText(details),
            Text(
              '${e.income ? t.income : t.expense} ${formatRupees(e.paise)}',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: balanceColor(context, e.income ? 1 : -1),
              ),
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => _change(
                    () => restoreFromBin(widget.db, [e.id]),
                    t.entryRestored,
                  ),
                  child: Text(t.restore),
                ),
                TextButton(
                  onPressed: () => _forever(b),
                  style: TextButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
                  ),
                  child: Text(t.deleteForever),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
