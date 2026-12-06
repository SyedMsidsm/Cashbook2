import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/bin.dart';
import '../../data/transfers.dart';
import '../../l10n/app_localizations.dart';
import '../entry/calculator_sheet.dart';
import '../entry/when_row.dart';
import '../shared/bottom_bar.dart';
import '../shared/confirm_delete.dart';

/// Transfer between accounts (spec §3.7): a new one from [account], or
/// transfer [transfer] being changed.
class TransferScreen extends StatefulWidget {
  const TransferScreen({
    super.key,
    required this.db,
    required this.account,
    this.transfer,
    this.to,
    this.now = DateTime.now,
  });
  final Database db;
  final int account;
  final int? transfer;

  /// The other account already chosen, for a new one from a widget.
  final int? to;
  final DateTime Function() now;

  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  List<Account>? _accounts;

  /// The transfer as it was opened; null for a new one.
  Transfer? _old;
  int? _from;
  int? _to;
  late DateTime _at = widget.now();
  final _amount = TextEditingController();
  final _notes = TextEditingController();
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final accounts = await listAccounts(widget.db);
    final old = widget.transfer == null
        ? null
        : await loadTransfer(widget.db, widget.transfer!);
    if (!mounted) return;
    // It was deleted meanwhile: nothing to change.
    if (widget.transfer != null && old == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _accounts = accounts;
      _old = old;
      _from = old?.from ?? widget.account;
      _to =
          old?.to ??
          (widget.to != _from && accounts.any((a) => a.id == widget.to)
              ? widget.to
              : null);
      if (old != null) {
        _at = old.at;
        _amount.text = paiseToInput(old.paise);
        _notes.text = old.notes;
      }
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  bool get _unsaved {
    final old = _old;
    if (old == null) {
      return _amount.text.trim().isNotEmpty || _notes.text.trim().isNotEmpty;
    }
    return _from != old.from ||
        _to != old.to ||
        _at != old.at ||
        _amount.text.trim() != paiseToInput(old.paise) ||
        _notes.text.trim() != old.notes;
  }

  Future<void> _leave() async {
    if (_busy) return;
    if (_unsaved) {
      final t = AppL10n.of(context);
      final leave = await confirmDelete(
        context,
        t.leaveAsk,
        keep: t.keepEditing,
        delete: t.leave,
      );
      if (!leave || !mounted) return;
    }
    Navigator.pop(context);
  }

  void _say(String message) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );

  String _name(int id) => _accounts!.firstWhere((a) => a.id == id).name;

  Future<void> _save() async {
    if (_busy) return;
    final t = AppL10n.of(context);
    final paise = parseRupees(_amount.text);
    final from = _from!;
    final to = _to;
    if (to == null) return _say(t.chooseAccount);
    if (paise == null || paise == 0) {
      return _say(_amount.text.trim().isEmpty ? t.amountFirst : t.amountWrong);
    }
    if (_old != null) {
      if (!_unsaved) return Navigator.pop(context);
      final sure = await confirmDelete(
        context,
        t.changeTransferAsk,
        keep: t.cancel,
        delete: t.save,
      );
      if (!sure || !mounted) return;
    }
    await _run(
      () => saveTransfer(
        widget.db,
        id: _old?.id,
        from: from,
        to: to,
        paise: paise,
        at: _at,
        notes: _notes.text,
        outWords: t.transferToWords(_name(to)),
        inWords: t.transferFromWords(_name(from)),
        now: widget.now(),
      ),
      t.transferSaved(formatRupees(paise)),
      t.saveError,
    );
  }

  Future<void> _delete() async {
    if (_busy) return;
    final t = AppL10n.of(context);
    final old = _old!;
    final sure = await confirmDelete(
      context,
      t.deleteTransferAsk(formatRupees(old.paise)),
    );
    if (!sure || !mounted) return;
    await _run(
      () async {
        final rows = await widget.db.query(
          'entries',
          where: 'transfer_id = ?',
          whereArgs: [old.id],
          limit: 1,
        );
        // The bin takes the other half with it.
        await binEntries(widget.db, [
          for (final r in rows) r['id']! as int,
        ], widget.now());
      },
      t.transferDeleted,
      t.deleteError,
    );
  }

  /// Does [job], says [done] and closes; stays open and says [failed] if not.
  Future<void> _run(
    Future<void> Function() job,
    String done,
    String failed,
  ) async {
    setState(() => _busy = true);
    try {
      await job();
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      _say(failed);
      return;
    }
    if (!mounted) return;
    _say(done);
    Navigator.pop(context);
  }

  Future<void> _calculator() async {
    final paise = await showCalculator(context, _amount.text);
    if (paise != null && mounted) _amount.text = paiseToInput(paise);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final accounts = _accounts;
    final tooFew = accounts != null && accounts.length < 2;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            t.transfer,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          actions: [
            if (_old != null)
              PopupMenuButton<void>(
                itemBuilder: (_) => [
                  PopupMenuItem(onTap: _delete, child: Text(t.deleteTransfer)),
                ],
              ),
          ],
        ),
        body: accounts == null
            ? const Center(child: CircularProgressIndicator())
            : tooFew
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(t.needTwoAccounts, textAlign: TextAlign.center),
                ),
              )
            : SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 16,
                      children: [
                        _choose(
                          'transfer-from',
                          t.transferFrom,
                          _from,
                          accounts,
                          (id) => setState(() {
                            _from = id;
                            // Never the same account on both sides.
                            if (_to == id) _to = null;
                          }),
                        ),
                        _choose('transfer-to', t.transferTo, _to, [
                          for (final a in accounts)
                            if (a.id != _from) a,
                        ], (id) => setState(() => _to = id)),
                        WhenRow(
                          at: _at,
                          onChanged: (at) => setState(() => _at = at),
                        ),
                        TextField(
                          key: const Key('transfer-amount'),
                          controller: _amount,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                          ),
                          decoration: _box(
                            t.transferAmount,
                            IconButton(
                              tooltip: t.calculator,
                              color: CbColors.zeroText,
                              icon: const Icon(Icons.calculate_outlined),
                              onPressed: _calculator,
                            ),
                          ),
                        ),
                        FollowsTyping(
                          controller: _notes,
                          builder: (direction) => TextField(
                            key: const Key('transfer-notes'),
                            controller: _notes,
                            textDirection: direction,
                            textCapitalization: TextCapitalization.sentences,
                            minLines: 1,
                            maxLines: 4,
                            decoration: _box(t.notes),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        bottomNavigationBar: accounts == null || tooFew
            ? null
            : BottomBar(
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                    child: FilledButton(
                      key: const Key('transfer-save'),
                      onPressed: _busy ? null : _save,
                      style: FilledButton.styleFrom(
                        backgroundColor: CbColors.zeroText,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(54),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        t.save,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  InputDecoration _box(String label, [Widget? button]) => InputDecoration(
    labelText: label,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    suffixIcon: button,
  );

  Widget _choose(
    String key,
    String label,
    int? chosen,
    List<Account> accounts,
    ValueChanged<int?> onChosen,
  ) => InputDecorator(
    decoration: _box(label),
    isEmpty: chosen == null,
    child: DropdownButtonHideUnderline(
      child: DropdownButton<int>(
        key: Key(key),
        value: chosen,
        isExpanded: true,
        // As tall as its words: a dense one cut the name in half.
        itemHeight: null,
        items: [
          for (final a in accounts)
            DropdownMenuItem(
              value: a.id,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: UserText(a.name),
              ),
            ),
        ],
        onChanged: onChosen,
      ),
    ),
  );
}
