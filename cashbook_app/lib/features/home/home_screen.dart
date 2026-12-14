import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../../core/account_look.dart';
import '../../core/period.dart';
import '../../core/phone_tools.dart';
import '../../core/settings.dart';
import '../../core/text_direction.dart';
import '../../data/accounts.dart';
import '../../data/bin.dart';
import '../../data/entries.dart';
import '../../data/repeats.dart';
import '../../l10n/app_localizations.dart';
import '../accounts/accounts_screen.dart';
import '../bin/bin_screen.dart';
import '../calendar/calendar_screen.dart';
import '../cash/cash_screen.dart';
import '../entry/entry_screen.dart';
import '../export/export_sheet.dart';
import '../import/import_screen.dart';
import '../names/names_screen.dart';
import '../repeats/repeats_screen.dart';
import '../settings/backup_screen.dart';
import '../settings/about_screen.dart';
import '../settings/settings_screen.dart';
import '../shared/bottom_bar.dart';
import '../shared/confirm_delete.dart';
import '../shared/remove_photos.dart';
import '../summary/summary_screen.dart';
import '../transfer/transfer_screen.dart';
import 'entry_list.dart';
import 'home_menu.dart';
import 'period_widgets.dart';
import 'search_box.dart';
import 'selection_bar.dart';

/// What the main screen shows, read from the database in one go.
typedef _Pinned = ({Account account, Look look});
typedef _Book = ({
  Account account,
  Period period,
  List<Entry> entries,
  List<_Pinned> pinned,
  Look? look,
});

/// The main screen (spec §3.2): one account, one period.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.db,
    this.settings,
    this.now = DateTime.now,
    this.tools = const PhoneTools(),
    this.open,
  });
  final Future<Database> db;

  /// What a home screen widget asked to open; set back to null once done.
  final ValueNotifier<String?>? open;
  final PhoneTools tools;

  /// Null (in tests of this screen alone) uses fresh ones.
  final AppSettings? settings;

  /// The clock; the tests give their own.
  final DateTime Function() now;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  _Book? _book;
  bool _failed = false;

  late final AppSettings _settings = widget.settings ?? AppSettings();

  /// It opens on the period chosen in Settings (Monthly unless changed).
  late Period _period = Period(_settings.openOn, widget.now());
  bool _opened = false;

  /// Null while the search box is closed.
  TextEditingController? _search;
  List<String> _oldSearches = const [];

  /// The ticked entries while selecting several to delete; null otherwise.
  Set<int>? _selected;

  /// Counts the readings, so a slow old one never replaces a newer one.
  int _reading = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.open?.addListener(_openAsked);
    _load().then((_) => _openAsked());
    _purge();
  }

  /// Shows the account a widget named. False if it has since been deleted.
  Future<bool> _switchTo(int id) async {
    final accounts = await listAccounts(await widget.db);
    if (!mounted || !accounts.any((a) => a.id == id)) return false;
    await saveLastAccount(id);
    if (!mounted) return false;
    _closeSearch();
    _selected = null;
    await _load();
    return mounted && _book?.account.id == id;
  }

  /// A new transfer, between the two accounts a widget named if they are
  /// still there.
  Future<void> _openTransfer({int? from, int? to}) async {
    final db = await widget.db;
    final accounts = await listAccounts(db);
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final known = accounts.any((a) => a.id == from);
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TransferScreen(
          db: db,
          account: known ? from! : _book!.account.id,
          to: known ? to : null,
          now: widget.now,
        ),
      ),
    );
    if (mounted) await _load();
  }

  /// Closes what is open over the cash book, so that what a widget asked for
  /// is seen. It stops at any screen that asks before closing (an entry, a
  /// transfer, an import): nothing half-typed is lost.
  void _toCashBook() => Navigator.of(context).popUntil(
    (route) =>
        route.isFirst || route.popDisposition == RoutePopDisposition.doNotPop,
  );

  /// Does what a widget's tap asked, once the cash book has been read.
  void _openAsked() {
    final asked = widget.open?.value;
    if (asked == null || _book == null || !mounted) return;
    widget.open!.value = null;
    final [kind, ...rest] = asked.split(':');
    // A new entry goes on top of whatever is open; the rest is shown by the
    // cash book itself.
    if (kind != 'income' && kind != 'expense' && kind != 'name') _toCashBook();
    switch (asked) {
      case 'income' || 'expense':
        // On top of whatever is open, so nothing half-typed is lost.
        _openEntry(income: asked == 'income');
      case 'search':
        // Only from the cash book itself, for the same reason.
        if ((ModalRoute.of(context)?.isCurrent ?? true) && _search == null) {
          _toggleSearch();
        }
      case 'calendar' || 'summary':
        // This month, whatever the cash book is showing.
        _openMenu(
          asked == 'calendar' ? MenuPlace.calendar : MenuPlace.summary,
          showing: Period(PeriodKind.month, widget.now()),
        );
      case 'cash' || 'bin' || 'backup' || 'repeats':
        _openMenu(MenuPlace.values.byName(asked));
      case 'pdf' || 'excel':
        _export(
          asked == 'pdf' ? ExportKind.pdf : ExportKind.excel,
          showing: Period(PeriodKind.month, widget.now()),
        );
      case 'import':
        _openImport();
      case 'transfer':
        _openTransfer();
      default:
        final value = rest.join(':');
        final id = int.tryParse(value);
        if (kind == 'account' && id != null) {
          _switchTo(id);
        } else if (kind == 'entry' && id != null) {
          // Never into another account: a deleted one opens nothing.
          _switchTo(id).then((there) {
            if (there) _openEntry();
          });
        } else if (kind == 'transfer' && rest.length == 2) {
          _openTransfer(from: int.tryParse(rest[0]), to: int.tryParse(rest[1]));
        } else if (kind == 'name' && rest.length > 1) {
          // "name:in:Sales"; the name may have a colon of its own.
          _openEntry(
            income: rest.first == 'in',
            description: rest.skip(1).join(':'),
          );
        } else if (kind == 'day') {
          final day = value == 'today'
              ? widget.now()
              : DateTime.tryParse(value);
          if (day == null) return;
          _closeSearch();
          _selected = null;
          _show(Period(PeriodKind.day, day));
        }
    }
  }

  /// What has been in the bin for 30 days goes. Trying again later is fine.
  Future<void> _purge() async {
    try {
      await removePhotos(
        widget.tools,
        await purgeBin(await widget.db, widget.now()),
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
    }
  }

  /// A repeat may have fallen due while the app was away.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.open?.removeListener(_openAsked);
    _search?.dispose();
    super.dispose();
  }

  /// Reads the last account used (the first one if that one is gone) and its
  /// entries in the period.
  Future<void> _load() async {
    final reading = ++_reading;
    try {
      if (!_opened) {
        await _settings.ready;
        if (!_opened) {
          _opened = true;
          _period = Period(_settings.openOn, widget.now());
        }
      }
      final period = _period;
      final db = await widget.db;
      // What has fallen due is added before the figures are read.
      final added = await runRepeats(db, widget.now());
      if (added > 0) {
        widget.tools.widgets.notice(
          'n5',
          'Repeat entry added',
          added == 1
              ? 'A repeat entry was added.'
              : '$added repeat entries were added.',
        );
      }
      final accounts = await listAccounts(db);
      final last = await readLastAccount();
      final account = accounts.firstWhere(
        (a) => a.id == last,
        orElse: () => accounts.first,
      );
      final entries = await listEntries(db, account.id, period.range);
      final looks = await accountLooks(db);
      final pinned = [
        for (final a in accounts)
          if (looks[a.id]?.pin != null) (account: a, look: looks[a.id]!),
      ]..sort((a, b) => a.look.pin!.compareTo(b.look.pin!));
      if (!mounted || reading != _reading) return;
      setState(
        () => _book = (
          account: account,
          period: period,
          entries: entries,
          pinned: pinned,
          look: looks[account.id],
        ),
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      if (mounted) setState(() => _failed = true);
    }
  }

  void _show(Period period) {
    _period = period;
    // Ticks never stay on entries that are no longer on screen.
    _selected?.clear();
    _load();
  }

  Future<void> _openAccounts() async {
    final db = await widget.db;
    if (!mounted) return;
    final chosen = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        builder: (_) => AccountsScreen(db: db, now: widget.now),
      ),
    );
    if (chosen != null) await saveLastAccount(chosen);
    // Reload even after Back: it may have been renamed or deleted.
    if (!mounted) return;
    if (chosen != null && chosen != _book?.account.id) _closeSearch();
    await _load();
  }

  /// A new entry ([income] says which button), or [entry] to change.
  Future<void> _openEntry({
    bool income = true,
    Entry? entry,
    String? description,
  }) async {
    final db = await widget.db;
    // Opening a result is one of the ways a search is remembered.
    final searched = _search?.text ?? '';
    if (entry != null && searched.trim().isNotEmpty) {
      await rememberSearch(db, searched, widget.now());
      await _readSearches(db);
    }
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final account = _book!.account.id;
    final transfer = entry?.transfer;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => transfer != null
            ? TransferScreen(
                db: db,
                account: account,
                transfer: transfer,
                now: widget.now,
              )
            : _entryScreen(
                db,
                account,
                income,
                entry: entry,
                initialDescription: description,
              ),
      ),
    );
    if (mounted) await _load();
  }

  EntryScreen _entryScreen(
    Database db,
    int account,
    bool income, {
    Entry? entry,
    int? initialPaise,
    String? initialDescription,
  }) => EntryScreen(
    db: db,
    account: account,
    income: income,
    entry: entry,
    initialPaise: initialPaise,
    initialDescription: initialDescription,
    tools: widget.tools,
    voice: _settings.voice.tag,
    now: widget.now,
  );

  void _select(Set<int>? selected) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _selected = selected);
  }

  void _tick(int id) => setState(() {
    if (!_selected!.remove(id)) _selected!.add(id);
  });

  /// Deletes the ticked entries after asking. Only ones on screen are given.
  Future<void> _deleteSelected(List<Entry> ticked) async {
    final t = AppL10n.of(context);
    var question = t.deleteEntriesAsk(ticked.length);
    if (ticked.any((e) => e.transfer != null)) {
      question = '$question ${t.transferOtherToo}';
    }
    if (!await confirmDelete(context, question)) return;
    final messenger = mounted ? ScaffoldMessenger.of(context) : null;
    try {
      await binEntries(await widget.db, [
        for (final e in ticked) e.id,
      ], widget.now());
      messenger?.showSnackBar(
        SnackBar(
          content: Text(t.entriesDeleted(ticked.length)),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
    } catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stack),
      );
      messenger?.showSnackBar(
        SnackBar(
          content: Text(t.deleteError),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _selected = null);
    await _load();
  }

  Future<void> _export(ExportKind kind, {Period? showing}) async {
    final db = await widget.db;
    if (!mounted) return;
    final book = _book!;
    FocusManager.instance.primaryFocus?.unfocus();
    await exportEntries(
      context,
      kind: kind,
      db: db,
      account: book.account,
      period: showing ?? book.period,
      tools: widget.tools,
      now: widget.now(),
    );
  }

  Future<void> _openImport() async {
    final db = await widget.db;
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => ImportScreen(
          db: db,
          account: _book!.account.id,
          tools: widget.tools,
          now: widget.now,
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _openMenu(MenuPlace place, {Period? showing}) async {
    if (place == MenuPlace.accounts) return _openAccounts();
    final db = await widget.db;
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final account = _book!.account.id;
    final opened = await Navigator.push<Object?>(
      context,
      MaterialPageRoute(
        builder: (context) => switch (place) {
          MenuPlace.accounts => throw StateError('handled above'),
          MenuPlace.summary => SummaryScreen(
            db: db,
            period: showing ?? _period,
            tools: widget.tools,
            now: widget.now,
          ),
          MenuPlace.calendar => CalendarScreen(
            db: db,
            account: account,
            month: (showing ?? _period).at,
            now: widget.now,
          ),
          MenuPlace.transfer => TransferScreen(
            db: db,
            account: account,
            now: widget.now,
          ),
          MenuPlace.repeats => RepeatsScreen(db: db, now: widget.now),
          MenuPlace.names => NamesScreen(db: db),
          MenuPlace.cash => _cashScreen(db, account),
          MenuPlace.bin => BinScreen(
            db: db,
            tools: widget.tools,
            now: widget.now,
          ),
          MenuPlace.backup => BackupScreen(
            db: db,
            tools: widget.tools,
            now: widget.now,
          ),
          MenuPlace.about => AboutScreen(tools: widget.tools),
          MenuPlace.settings => SettingsScreen(
            settings: _settings,
            widgets: widget.tools.widgets,
          ),
        },
      ),
    );
    if (opened is Opened) {
      await saveLastAccount(opened.account);
      _period = opened.period;
    }
    // A restore or a delete may have changed everything.
    if (!mounted) return;
    if (place == MenuPlace.backup || place == MenuPlace.bin || opened != null) {
      _closeSearch();
    }
    await _load();
  }

  Widget _cashScreen(Database db, int account) => Builder(
    builder: (context) => CashScreen(
      db: db,
      onUse: (income, paise) => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              _entryScreen(db, account, income, initialPaise: paise),
        ),
      ),
    ),
  );

  void _closeSearch() {
    final old = _search;
    if (old == null) return;
    setState(() => _search = null);
    // Disposed once the box is off the screen.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _toggleSearch() async {
    if (_search != null) return _closeSearch();
    final searches = await oldSearches(await widget.db);
    if (!mounted) return;
    setState(() {
      _oldSearches = searches;
      _search = TextEditingController();
    });
  }

  /// The keyboard's search key, or a tap on an old search.
  Future<void> _searchFor(String text) async {
    _search?.text = text;
    final db = await widget.db;
    await rememberSearch(db, text, widget.now());
    await _readSearches(db);
  }

  Future<void> _forget(String text) async {
    final db = await widget.db;
    await forgetSearch(db, text);
    await _readSearches(db);
  }

  Future<void> _readSearches(Database db) async {
    final searches = await oldSearches(db);
    if (mounted) setState(() => _oldSearches = searches);
  }

  /// The pinned accounts, one tap each; the one on screen is marked.
  Widget _pinnedRow(_Book book) => SizedBox(
    height: 52,
    child: ListView(
      key: const Key('pinned'),
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      children: [
        for (final p in book.pinned)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              key: Key('pin-${p.account.id}'),
              selected: p.account.id == book.account.id,
              avatar: p.look.color == null && p.look.icon == null
                  ? null
                  : AccountDot(
                      color: p.look.color,
                      icon: p.look.icon,
                      size: 24,
                    ),
              label: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 140),
                child: Text(
                  p.account.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: directionOf(p.account.name),
                ),
              ),
              onSelected: (_) {
                if (p.account.id != book.account.id) _switchTo(p.account.id);
              },
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppL10n.of(context);
    final book = _book;
    if (_failed || book == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: _failed
                ? Text(t.openError, textAlign: TextAlign.center)
                : const CircularProgressIndicator(),
          ),
        ),
      );
    }
    final search = _search;
    final entries = matching(book.entries, search?.text ?? '');
    final sums = totals(entries);
    final selecting = _selected;
    // Ticked and on screen: nothing hidden is ever deleted.
    final ticked = [
      for (final e in entries)
        if (selecting?.contains(e.id) ?? false) e.id,
    ];
    // With the keyboard up for a search, the results get the room.
    final typingSearch =
        search != null && MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      // Back first stops selecting.
      canPop: selecting == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _select(null);
      },
      child: Scaffold(
        // Not while selecting: the top bar then has its own way out.
        drawer: selecting == null ? HomeMenu(onChosen: _openMenu) : null,
        appBar: selecting != null
            ? selectionAppBar(t, ticked.length, () => _select(null))
            : AppBar(
                title: _title(t, book.account.name, book.look),
                actions: [
                  IconButton(
                    tooltip: t.searchEntries,
                    icon: Icon(
                      search == null ? Icons.search : Icons.search_off,
                    ),
                    onPressed: _toggleSearch,
                  ),
                  IconButton(
                    tooltip: t.pdfExport,
                    icon: const Icon(Icons.picture_as_pdf_outlined),
                    onPressed: () => _export(ExportKind.pdf),
                  ),
                  PopupMenuButton<void>(
                    key: const Key('more'),
                    itemBuilder: (_) => [
                      PopupMenuItem(
                        onTap: () => _export(ExportKind.excel),
                        child: Text(t.excelExport),
                      ),
                      PopupMenuItem(
                        enabled: entries.isNotEmpty,
                        onTap: () => _select({}),
                        child: Text(t.selectEntries),
                      ),
                      PopupMenuItem(
                        onTap: _openImport,
                        child: Text(t.importTitle),
                      ),
                    ],
                  ),
                ],
              ),
        body: Column(
          children: [
            if (selecting == null && book.pinned.isNotEmpty) _pinnedRow(book),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  if (search != null)
                    SliverToBoxAdapter(
                      child: SearchBox(
                        controller: search,
                        old: searchesToShow(_oldSearches, search.text),
                        onChanged: () => setState(() {}),
                        onSearch: _searchFor,
                        onForget: _forget,
                      ),
                    ),
                  // The period buttons and the date bar: they scroll away,
                  // and come back as soon as he scrolls up a little.
                  FloatingWhenRoom(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        PeriodChips(
                          kind: book.period.kind,
                          onChosen: (k) => _show(Period(k, _period.at)),
                        ),
                        PeriodBar(
                          period: book.period,
                          today: widget.now(),
                          onStep: (by) => _show(_period.step(by)),
                        ),
                      ],
                    ),
                  ),
                  // The header sticks only as long as its own list.
                  SliverMainAxisGroup(
                    slivers: [
                      const PinnedHeaderSliver(child: ColumnHeader()),
                      if (entries.isEmpty)
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Text(
                              (search?.text.trim().isEmpty ?? true)
                                  ? t.noEntries
                                  : t.noMatch,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        EntrySliver(
                          entries: entries,
                          selected: selecting,
                          onTap: (e) => selecting == null
                              ? _openEntry(entry: e)
                              : _tick(e.id),
                          onLongPress: (e) =>
                              selecting == null ? _select({e.id}) : _tick(e.id),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: selecting != null
            ? BottomBar(
                child: SelectionBar(
                  count: ticked.length,
                  allTicked:
                      ticked.length == entries.length && ticked.isNotEmpty,
                  onAll: (all) => setState(
                    () => _selected = {
                      if (all)
                        for (final e in entries) e.id,
                    },
                  ),
                  onDelete: () => _deleteSelected([
                    for (final e in entries)
                      if (ticked.contains(e.id)) e,
                  ]),
                ),
              )
            : typingSearch
            ? null
            : BottomBar(
                child: TotalsBar(
                  income: sums.income,
                  expense: sums.expense,
                  onAdd: (income) => _openEntry(income: income),
                ),
              ),
      ),
    );
  }

  /// "Shop cash ▾": tapping it opens the accounts list (spec §3.1).
  Widget _title(AppL10n t, String name, Look? look) => Tooltip(
    message: t.accounts,
    child: InkWell(
      key: const Key('account-switcher'),
      onTap: _openAccounts,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            AccountDot(color: look?.color, icon: look?.icon),
            // A long name gets smaller rather than being cut off.
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    ),
  );
}
