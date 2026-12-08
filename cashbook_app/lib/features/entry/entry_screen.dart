import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/app_theme.dart';
import '../../core/money.dart';
import '../../core/phone_tools.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/bin.dart';
import '../../data/entries.dart';
import '../../data/repeats.dart';
import '../../l10n/app_localizations.dart';
import '../repeats/repeat_picker.dart';
import '../shared/bottom_bar.dart';
import '../shared/confirm_delete.dart';
import 'account_picker.dart';
import 'bill_strip.dart';
import 'calculator_sheet.dart';
import 'items_sheet.dart';
import 'when_row.dart';

/// A bill photo on the form: already saved ([name]) or just taken ([path]).
typedef Bill = ({String? name, String? path});

/// The entry screen (spec §3.3): a new income or expense, or [entry] being
/// changed.
class EntryScreen extends StatefulWidget {
  const EntryScreen({
    super.key,
    required this.db,
    required this.account,
    required this.income,
    this.entry,
    this.initialPaise,
    this.initialDescription,
    this.tools = const PhoneTools(),
    this.voice = 'en-IN',
    this.now = DateTime.now,
  });

  final Database db;

  /// The account on screen: the entry is saved into it.
  final int account;

  /// Which button he tapped; he can still switch.
  final bool income;

  final Entry? entry;

  /// An amount already filled in, from the Cash Calculator.
  final int? initialPaise;

  /// A name already filled in, from the Quick names widget.
  final String? initialDescription;
  final PhoneTools tools;

  /// The language the microphone listens in.
  final String voice;
  final DateTime Function() now;

  @override
  State<EntryScreen> createState() => _EntryScreenState();
}

class _EntryScreenState extends State<EntryScreen> {
  late bool _income = widget.entry?.income ?? widget.income;
  late DateTime _at = widget.entry?.at ?? widget.now();
  late final _amount = TextEditingController(
    text: switch (widget.entry?.paise ?? widget.initialPaise) {
      null => '',
      final paise => paiseToInput(paise),
    },
  );
  late final _notes = TextEditingController(text: widget.entry?.notes);
  late final _description = TextEditingController(
    text: widget.entry?.description ?? widget.initialDescription,
  );

  /// Whether the new entry repeats; null is "Never". Until he picks a day of
  /// the month it is the entry's own.
  Every? _every;
  int? _monthDay;
  final _amountFocus = FocusNode();
  final _descriptionFocus = FocusNode();
  final _notesFocus = FocusNode();

  List<String> _suggestions = const [];

  /// Notes he wrote before, offered while he types a note.
  List<String> _noteHints = const [];

  /// The account the new entry goes into: the one on screen unless he picks
  /// another here.
  late int _account = widget.account;
  List<Account> _accounts = const [];
  List<Item> _items = const [];
  List<Item> _savedItems = const [];
  List<Bill> _bills = const [];

  /// The photos the entry had when it was opened.
  List<String> _savedPhotos = const [];
  BillPhotos? _store;

  /// False until an old entry's items and photos are read: saving before
  /// that would lose them.
  bool _ready = false;

  /// True while saving or deleting, so a second tap does nothing.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _loadSuggestions();
    _loadNoteHints();
  }

  Future<void> _loadNoteHints() async {
    final found = await noteSuggestions(widget.db);
    if (mounted) setState(() => _noteHints = found);
  }

  Future<void> _load() async {
    final store = await widget.tools.billPhotos();
    final extras = widget.entry == null
        ? null
        : await entryExtras(widget.db, widget.entry!.id);
    final accounts = await listAccounts(widget.db);
    if (!mounted) return;
    setState(() {
      _accounts = accounts;
      _store = store;
      _items = _savedItems = extras?.items ?? const [];
      _savedPhotos = extras?.photos ?? const [];
      _bills = [for (final name in _savedPhotos) (name: name, path: null)];
      _ready = true;
    });
  }

  Future<void> _loadSuggestions() async {
    final income = _income;
    final found = await descriptionSuggestions(widget.db, income);
    if (mounted && income == _income) setState(() => _suggestions = found);
  }

  @override
  void dispose() {
    _amount.dispose();
    _notes.dispose();
    _description.dispose();
    _amountFocus.dispose();
    _descriptionFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  /// Whether leaving now would lose something he typed or changed.
  bool get _unsaved {
    final e = widget.entry;
    if (_amount.text.trim() != (e == null ? '' : paiseToInput(e.paise)) ||
        _notes.text.trim() != (e?.notes ?? '') ||
        _description.text.trim() !=
            (e?.description ?? widget.initialDescription ?? '') ||
        !listEquals(_items, _savedItems) ||
        !listEquals([for (final b in _bills) b.name], _savedPhotos)) {
      return true;
    }
    // On a new entry the type, date or account alone is nothing typed.
    return e != null &&
        (_income != e.income || _at != e.at || _account != widget.account);
  }

  /// Back, and the arrow on the top bar.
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
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );

  Future<void> _save({required bool another}) async {
    if (_busy || !_ready) return;
    final t = AppL10n.of(context);
    final paise = parseRupees(_amount.text);
    if (paise == null || paise == 0) {
      _say(_amount.text.trim().isEmpty ? t.amountFirst : t.amountWrong);
      _amountFocus.requestFocus();
      return;
    }
    setState(() => _busy = true);
    final store = _store!;
    final copied = <String>[];
    final photos = <String>[];
    try {
      for (final bill in _bills) {
        var name = bill.name;
        if (name == null) copied.add(name = store.add(bill.path!));
        photos.add(name);
      }
      await saveEntry(
        widget.db,
        repeat: _repeat,
        id: widget.entry?.id,
        account: _account,
        income: _income,
        paise: paise,
        at: _at,
        description: _description.text,
        notes: _notes.text,
        items: _items,
        photos: photos,
        now: widget.now(),
      );
    } catch (error, stack) {
      _removeFiles(copied);
      _failed(error, stack, t.saveError);
      return;
    }
    // Only now are the photos he took off the entry really gone.
    _removeFiles([
      for (final name in _savedPhotos)
        if (!photos.contains(name)) name,
    ]);
    _savedPhotos = photos;
    _savedItems = _items;
    if (!mounted) return;
    final money = formatRupees(paise);
    var saved = _income ? t.savedIncome(money) : t.savedExpense(money);
    if (_account != widget.account) {
      // It is not in the list on screen: say where it went.
      final name = _accounts.where((a) => a.id == _account).firstOrNull?.name;
      if (name != null) saved = t.savedInAccount(saved, name);
    }
    final repeat = _repeat;
    _say(
      repeat == null
          ? saved
          : t.savedRepeats(
              saved,
              repeatDate(firstRepeat(_at, repeat, widget.now())),
            ),
    );
    if (another && widget.entry == null) {
      // The type, date and time stay for the next one.
      setState(() {
        // The next one does not repeat unless he says so again.
        _every = null;
        _monthDay = null;
        _amount.clear();
        _notes.clear();
        _description.clear();
        _items = _savedItems = const [];
        _savedPhotos = const [];
        _bills = const [];
        _busy = false;
      });
      _amountFocus.requestFocus();
      _loadSuggestions();
      _loadNoteHints();
    } else {
      Navigator.pop(context);
    }
  }

  RepeatChoice? get _repeat {
    final every = _every;
    return every == null || widget.entry != null
        ? null
        : (every: every, monthDay: _monthDay ?? _at.day);
  }

  Future<void> _delete() async {
    if (_busy || !_ready) return;
    final t = AppL10n.of(context);
    final entry = widget.entry!;
    final details = entryDetails(entry);
    final sure = await confirmDelete(
      context,
      t.deleteEntryAsk(
        details.isNotEmpty ? details : (entry.income ? t.income : t.expense),
        formatRupees(entry.paise),
      ),
    );
    if (!sure || !mounted) return;
    setState(() => _busy = true);
    try {
      // Its bill photos stay with it in the bin.
      await binEntries(widget.db, [entry.id], widget.now());
    } catch (error, stack) {
      _failed(error, stack, t.deleteError);
      return;
    }
    if (!mounted) return;
    _say(t.entryDeleted);
    Navigator.pop(context);
  }

  void _failed(Object error, StackTrace stack, String message) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stack),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    _say(message);
  }

  /// A photo file that cannot be removed is only wasted space: it must not
  /// undo what was just saved or deleted.
  void _removeFiles(List<String> names) {
    try {
      _store!.delete(names);
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  Future<void> _calculator() async {
    final paise = await showCalculator(context, _amount.text);
    if (paise != null && mounted) _amount.text = paiseToInput(paise);
  }

  Future<void> _editItems() async {
    final items = await showItems(context, _items);
    if (items == null || !mounted) return;
    setState(() => _items = items);
    final total = itemsTotal(items);
    if (total > 0) _amount.text = paiseToInput(total);
  }

  Future<void> _speak() async {
    final t = AppL10n.of(context);
    try {
      final words = await widget.tools.listen(widget.voice);
      if (words == null || words.isEmpty || !mounted) return;
      final before = _notes.text.trimRight();
      _notes.text = before.isEmpty ? words : '$before $words';
    } catch (_) {
      if (mounted) _say(t.noVoice);
    }
  }

  Future<void> _addBill() async {
    final t = AppL10n.of(context);
    final camera = await showModalBottomSheet<bool>(
      context: context,
      builder: (context) {
        Widget choice(bool camera, IconData icon, String name) => ListTile(
          leading: Icon(icon),
          title: Text(name, style: const TextStyle(fontSize: 18)),
          onTap: () => Navigator.pop(context, camera),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                choice(true, Icons.photo_camera_outlined, t.takePhoto),
                choice(false, Icons.photo_library_outlined, t.fromPhotos),
              ],
            ),
          ),
        );
      },
    );
    if (camera == null || !mounted) return;
    try {
      final path = await widget.tools.pickPhoto(camera: camera);
      if (path == null || !mounted) return;
      setState(() => _bills = [..._bills, (name: null, path: path)]);
    } catch (_) {
      if (mounted) _say(t.noPhoto);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: _screen(t),
    );
  }

  Widget _screen(AppL10n t) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _income ? t.income : t.expense,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        actions: [
          if (widget.entry != null)
            PopupMenuButton<void>(
              itemBuilder: (_) => [
                PopupMenuItem(onTap: _delete, child: Text(t.deleteEntry)),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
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
                      _typeSwitch(t),
                      WhenRow(
                        at: _at,
                        onChanged: (at) => setState(() => _at = at),
                      ),
                      _amountBox(t),
                      _notesBox(t),
                      _descriptionBox(t),
                      // Only when there is a choice. A transfer's halves stay
                      // where they are.
                      if (_accounts.length > 1 &&
                          widget.entry?.transfer == null)
                        _accountBox(t),
                      // A saved entry's repeat is changed in Repeat entries.
                      if (widget.entry == null)
                        RepeatPicker(
                          every: _every,
                          monthDay: _monthDay ?? _at.day,
                          onChanged: (every, day) => setState(() {
                            if (day != (_monthDay ?? _at.day)) _monthDay = day;
                            _every = every;
                          }),
                        ),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        alignment: WrapAlignment.center,
                        children: [
                          _addButton(
                            t.addBills,
                            Icons.add_a_photo_outlined,
                            _ready ? _addBill : null,
                          ),
                          _addButton(
                            _items.isEmpty
                                ? t.addItems
                                : t.itemCount(_items.length),
                            Icons.format_list_bulleted,
                            _ready ? _editItems : null,
                          ),
                        ],
                      ),
                      if (_bills.isNotEmpty && _store != null)
                        BillStrip(
                          files: [
                            for (final b in _bills)
                              b.name == null
                                  ? b.path!
                                  : _store!.file(b.name!).path,
                          ],
                          onDelete: (i) =>
                              setState(() => _bills = [..._bills]..removeAt(i)),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomBar(child: _saveButtons(t)),
    );
  }

  Widget _typeSwitch(AppL10n t) {
    Widget choice(bool income, String name, Color color) => Semantics(
      selected: _income == income,
      child: FilledButton(
        key: Key(income ? 'type-income' : 'type-expense'),
        onPressed: () {
          if (_income == income) return;
          setState(() {
            _income = income;
            _suggestions = const [];
          });
          _loadSuggestions();
        },
        style: FilledButton.styleFrom(
          minimumSize: const Size(44, 48),
          backgroundColor: _income == income ? color : const Color(0xFFE0E0E0),
          foregroundColor: _income == income
              ? Colors.white
              : const Color(0xFF16191A),
        ),
        child: Text(
          name,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return Wrap(
      spacing: 12,
      runSpacing: 8,
      children: [
        choice(true, t.income, CbColors.green),
        choice(false, t.expense, CbColors.red),
      ],
    );
  }

  InputDecoration _box(String label, [Widget? button]) => InputDecoration(
    // A long name gets smaller instead of ending in "...".
    label: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
    suffixIcon: button,
  );

  Widget _amountBox(AppL10n t) {
    final color = balanceColor(context, _income ? 1 : -1);
    return TextField(
      key: const Key('amount'),
      controller: _amount,
      focusNode: _amountFocus,
      // A new entry starts at the amount.
      autofocus: widget.entry == null,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textDirection: TextDirection.ltr,
      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      decoration: _box(
        _income ? t.income : t.expense,
        IconButton(
          tooltip: t.calculator,
          color: CbColors.zeroText,
          icon: const Icon(Icons.calculate_outlined),
          onPressed: _calculator,
        ),
      ).copyWith(floatingLabelStyle: TextStyle(color: color)),
    );
  }

  /// The account the entry goes into; tapping it opens the list.
  Widget _accountBox(AppL10n t) {
    final name = _accounts.where((a) => a.id == _account).firstOrNull?.name;
    return InkWell(
      key: const Key('account'),
      borderRadius: BorderRadius.circular(8),
      onTap: _pickAccount,
      child: InputDecorator(
        decoration: _box(t.accounts, const Icon(Icons.arrow_drop_down)),
        child: UserText(name ?? '', style: const TextStyle(fontSize: 17)),
      ),
    );
  }

  Future<void> _pickAccount() async {
    final id = await showDialog<int>(
      context: context,
      builder: (_) => AccountPicker(accounts: _accounts),
    );
    if (id != null && mounted) setState(() => _account = id);
  }

  /// The notes, with the notes he wrote before offered as he types.
  Widget _notesBox(AppL10n t) => LayoutBuilder(
    builder: (context, box) => RawAutocomplete<String>(
      textEditingController: _notes,
      focusNode: _notesFocus,
      // Upwards: downwards the list would lie over the Save buttons.
      optionsViewOpenDirection: OptionsViewOpenDirection.up,
      optionsBuilder: (value) {
        final typed = value.text.trim().toLowerCase();
        if (typed.isEmpty) return const [];
        return _noteHints
            .where((n) {
              final low = n.toLowerCase();
              return low.contains(typed) && low != typed;
            })
            .take(8);
      },
      fieldViewBuilder: (context, controller, focus, onSubmitted) =>
          FollowsTyping(
            controller: controller,
            builder: (direction) => TextField(
              key: const Key('notes'),
              controller: controller,
              focusNode: focus,
              textDirection: direction,
              onTapOutside: (_) => focus.unfocus(),
              textCapitalization: TextCapitalization.sentences,
              minLines: 1,
              maxLines: 4,
              decoration: _box(
                t.notes,
                IconButton(
                  tooltip: t.speakNotes,
                  icon: const Icon(Icons.mic_none),
                  onPressed: _speak,
                ),
              ),
            ),
          ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth, maxHeight: 220),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    title: UserText(option),
                    onTap: () => onSelected(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _descriptionBox(AppL10n t) => LayoutBuilder(
    builder: (context, box) => RawAutocomplete<String>(
      // Rebuilt when the list changes, so the new one is offered.
      key: ValueKey(_suggestions.join('\n')),
      textEditingController: _description,
      focusNode: _descriptionFocus,
      // Upwards: downwards the list would lie over the Save buttons.
      optionsViewOpenDirection: OptionsViewOpenDirection.up,
      optionsBuilder: (value) {
        final typed = value.text.trim().toLowerCase();
        return _suggestions.where(
          (s) => s.toLowerCase().contains(typed) && s.toLowerCase() != typed,
        );
      },
      fieldViewBuilder: (context, controller, focus, onSubmitted) =>
          FollowsTyping(
            controller: controller,
            builder: (direction) => TextField(
              key: const Key('description'),
              controller: controller,
              focusNode: focus,
              textDirection: direction,
              onTapOutside: (_) => focus.unfocus(),
              textCapitalization: TextCapitalization.sentences,
              decoration: _box(t.descriptionCategory),
            ),
          ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: AlignmentDirectional.bottomStart,
        child: Material(
          elevation: 4,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: box.maxWidth, maxHeight: 220),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final option in options)
                  ListTile(
                    title: UserText(option),
                    onTap: () => onSelected(option),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _addButton(String text, IconData icon, VoidCallback? onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(130, 52),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        iconAlignment: IconAlignment.end,
        icon: Icon(icon),
        label: Text(text, style: const TextStyle(fontSize: 16)),
      );

  Widget _saveButtons(AppL10n t) {
    Widget button(
      String key,
      String text,
      Color color,
      Color ink, {
      required bool another,
    }) => Expanded(
      child: FilledButton(
        key: Key(key),
        onPressed: _busy || !_ready ? null : () => _save(another: another),
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: ink,
          minimumSize: const Size.fromHeight(54),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
      ),
    );
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              button(
                'save-exit',
                t.saveExit,
                const Color(0xFFBBDEFB),
                const Color(0xFF0D47A1),
                another: false,
              ),
              const SizedBox(width: 12),
              button(
                'save-continue',
                t.saveContinue,
                CbColors.zeroText,
                Colors.white,
                another: true,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
