import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../core/router/app_router.dart';
import '../../../../models/transaction.dart';
import '../../../../services/storage_service.dart';
import '../../../../services/theme_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../../subscriptions/presentation/widgets/subscription_widgets.dart'
    show SegmentedPills;
import '../../data/sms_import_repository.dart';
import '../../domain/bank_message.dart';
import '../../domain/import_item.dart';
import '../../domain/import_month.dart';
import '../../services/shared_message_inbox.dart';
import '../../services/sms_auto_read.dart';
import '../../services/sms_import_access.dart';
import '../sms_import_session.dart';
import '../widgets/auto_read_card.dart';
import '../widgets/edit_import_item_sheet.dart';
import '../widgets/import_intro_views.dart';
import '../widgets/import_item_card.dart';
import '../widgets/month_widgets.dart';
import 'sms_auto_read_setup_screen.dart';

enum _Tab { waiting, added, removed }

/// Brings bank messages into the user's records after they have checked them,
/// one month at a time. Messages are pasted or shared; builds that allow it can
/// also read bank SMS if the user turns that on.
class SmsImportScreen extends StatefulWidget {
  const SmsImportScreen({super.key});

  @override
  State<SmsImportScreen> createState() => _SmsImportScreenState();
}

class _SmsImportScreenState extends State<SmsImportScreen>
    with WidgetsBindingObserver {
  final _auto = SmsAutoRead.instance;
  final _session = SmsImportSession.instance;
  final _inbox = SharedMessageInbox.instance;
  final _access = SmsImportAccess.instance;

  /// Kept because each call returns a new listenable.
  late final _records = StorageService.transactionsListenable();

  var _month = monthOf(DateTime.now());
  var _tab = _Tab.waiting;

  /// Alerts of the month shown that the user removed earlier.
  var _removed = <ImportItem>[];
  var _loading = false;

  /// Tells a late answer about a month the user has already left.
  var _request = 0;

  @override
  void initState() {
    super.initState();
    _inbox.attach(_takeShared);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
  }

  @override
  void dispose() {
    _inbox.detach(_takeShared);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _open() async {
    await _auto.check();
    if (!mounted) return;
    _show(_newestWaitingMonth() ?? _month);
    _takeShared();
  }

  Future<void> _refresh() async {
    await _auto.check();
    if (mounted) await _loadMonth();
  }

  /// Reads the month on screen from the inbox, if reading is on.
  Future<void> _loadMonth() async {
    final request = ++_request;
    setState(() => _loading = _auto.isOn);
    final removed = await _auto.readMonth(_month);
    if (!mounted || request != _request) return;
    setState(() {
      _removed = [...removed];
      _loading = false;
    });
  }

  void _show(DateTime month, {_Tab? tab}) {
    setState(() {
      if (month != _month) _removed = [];
      _month = month;
      if (tab != null) _tab = tab;
    });
    _loadMonth();
  }

  bool _inView(ImportItem item) => isInMonth(item.date, _month);

  DateTime? _newestWaitingMonth([bool Function(ImportItem)? where]) {
    for (final item in _session.items) {
      // The list is newest first.
      if (!item.isBlocked && (where?.call(item) ?? true)) {
        return monthOf(item.date);
      }
    }
    return null;
  }

  List<Transaction> _imported() =>
      StorageService.getAllTransactions().where(isImported).toList();

  /// The first and last month the month bar can show.
  ({DateTime first, DateTime last}) _range(List<Transaction> imported) {
    var last = monthOf(DateTime.now());
    var first = shiftMonth(last, 1 - SmsAutoRead.historyMonths);
    for (final date in [
      ...imported.map((t) => t.date),
      ..._session.items.map((item) => item.date),
    ]) {
      final month = monthOf(date);
      if (month.isBefore(first)) first = month;
      if (month.isAfter(last)) last = month;
    }
    return (first: first, last: last);
  }

  Future<void> _pickMonth() async {
    final imported = _imported();
    final range = _range(imported);
    final months = <MonthChoice>[
      for (
        var month = range.last;
        !month.isBefore(range.first);
        month = shiftMonth(month, -1)
      )
        (
          month: month,
          toReview: _session.items
              .where((i) => !i.isBlocked && isInMonth(i.date, month))
              .length,
          added: imported.where((t) => isInMonth(t.date, month)).length,
        ),
    ];
    final picked = await showMonthPicker(
      context,
      months: months,
      selected: _month,
    );
    if (mounted && picked != null) _show(picked);
  }

  /// Turns automatic reading on, or changes which senders are read.
  Future<void> _setUpAutoRead() async {
    final found = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const SmsAutoReadSetupScreen()),
    );
    if (!mounted || found == null) return;
    _show(_newestWaitingMonth() ?? monthOf(DateTime.now()), tab: _Tab.waiting);
    _sayFound(found);
  }

  Future<void> _checkNow() async {
    final found = await _auto.check();
    if (!mounted) return;
    await _loadMonth();
    if (mounted && _auto.problem == null) _sayFound(found);
  }

  void _sayFound(int found) {
    _say(switch (found) {
      0 => 'No new bank messages found.',
      1 => '1 new bank message to check.',
      _ => '$found new bank messages to check.',
    });
  }

  Future<void> _turnAutoReadOff() async {
    await _auto.turnOff();
    if (!mounted) return;
    setState(() {
      _removed = [];
      if (_tab == _Tab.removed) _tab = _Tab.waiting;
    });
    _say('Automatic reading is off.', 'Permissions', openAppSettings);
  }

  void _takeShared() {
    if (!mounted || !_inbox.hasMessages) return;
    if (!_access.isAvailable) {
      _inbox.take(); // Not offered here, so not read either.
      return;
    }
    // Waits for the explanation to be accepted.
    if (!SmsImportRepository.introAccepted) {
      setState(() {});
      return;
    }
    _read(_inbox.take().join('\n\n'));
  }

  void _read(String text) {
    final before = _session.items.toSet();
    final summary = _session.addText(text);
    final fresh = _session.items.where((item) => !before.contains(item));
    if (fresh.isNotEmpty) {
      _show(monthOf(fresh.first.date), tab: _Tab.waiting);
    } else {
      setState(() => _tab = _Tab.waiting);
    }
    if (summary.isNothing) {
      _say('No bank message found in that text.');
    } else if (summary.repeats > 0) {
      _say(
        summary.repeats == 1
            ? 'That message is already in the list.'
            : '${summary.repeats} messages are already in the list.',
      );
    }
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (!mounted) return;
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      _say('Your clipboard is empty. Copy a bank message first.');
      return;
    }
    _read(text);
  }

  Future<void> _type() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => const _TextSheet(),
    );
    if (mounted && text != null && text.trim().isNotEmpty) _read(text);
  }

  Future<void> _edit(ImportItem item) async {
    final result = await showEditImportItemSheet(
      context,
      item: item,
      suggester: _session.suggester,
    );
    if (!mounted) return;
    if (result == EditResult.remove) _remove(item);
    if (result == EditResult.done) {
      _session.edited(item);
      // A changed date can move the entry out of sight; follow it.
      if (!_inView(item)) _show(monthOf(item.date));
    }
  }

  void _remove(ImportItem item) {
    _session.remove(item);
    if (item.keys.inbox != null && _inView(item)) {
      setState(() => _removed.add(item));
    }
    _say('Removed from the list.', 'Undo', () => _restore(item));
  }

  Future<void> _restore(ImportItem item) async {
    setState(() => _removed.remove(item));
    await _session.restore(item);
  }

  Future<void> _save() async {
    final batch = await _session.saveSelected(_inView);
    if (!mounted || batch.count == 0) return;
    _say(
      batch.count == 1
          ? '1 transaction added'
          : '${batch.count} transactions added',
      'Undo',
      () => _session.undo(batch),
    );
  }

  Future<void> _openAdded(Transaction transaction) async {
    await context.goToEditTransaction<bool>(transaction);
    // A deleted transaction frees its message to be imported again.
    if (mounted) await _loadMonth();
  }

  Future<void> _forgetMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Forget import memory?'),
        content: const Text(
          'Finzo will forget which messages you have added or removed and your '
          'category and account choices for them. Your transactions stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Forget'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await SmsImportRepository.clearMemory();
    _session.clear();
    if (!mounted) return;
    await _loadMonth();
    if (mounted) _say('Import memory cleared.');
  }

  void _showPrivacy() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => const SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppSheetHandle(),
            Padding(padding: EdgeInsets.all(16), child: ImportPrivacyCard()),
          ],
        ),
      ),
    );
  }

  void _say(String text, [String? action, VoidCallback? onAction]) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          action: action == null
              ? null
              : SnackBarAction(label: action, onPressed: onAction!),
          duration: Duration(seconds: action == null ? 4 : 6),
          persist: false,
        ),
      );
  }

  void _leave() => Navigator.maybePop(context);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        ThemeService(),
        _access,
        _session,
        _auto,
        _records,
      ]),
      builder: (context, _) {
        final available = _access.isAvailable;
        final accepted = SmsImportRepository.introAccepted;
        final ready = available && accepted;
        final imported = ready ? _imported() : const <Transaction>[];
        // The month view is pointless until there is something to show in it.
        final browsing =
            ready && (_auto.isOn || !_session.isEmpty || imported.isNotEmpty);

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: const Text('Bank messages'),
            actions: [
              if (browsing)
                IconButton(
                  tooltip: 'Paste a message',
                  onPressed: _paste,
                  icon: const Icon(Icons.content_paste_go_rounded),
                ),
              if (ready) _menu(browsing),
            ],
          ),
          body: browsing
              ? _browser(imported)
              : _introduction(available, accepted),
          bottomNavigationBar: browsing && _tab == _Tab.waiting
              ? _actionBar()
              : null,
        );
      },
    );
  }

  Widget _menu(bool browsing) {
    return PopupMenuButton<String>(
      tooltip: 'More options',
      onSelected: (value) {
        if (value == 'type') _type();
        if (value == 'check') _checkNow();
        if (value == 'senders') _setUpAutoRead();
        if (value == 'off') _turnAutoReadOff();
        if (value == 'privacy') _showPrivacy();
        if (value == 'clear') _session.clear();
        if (value == 'forget') _forgetMemory();
      },
      itemBuilder: (context) => [
        if (browsing)
          const PopupMenuItem(value: 'type', child: Text('Type a message')),
        if (_auto.isOn) ...const [
          PopupMenuItem(value: 'check', child: Text('Check for new messages')),
          PopupMenuItem(value: 'senders', child: Text('Choose senders')),
          PopupMenuItem(
            value: 'off',
            child: Text('Turn off automatic reading'),
          ),
        ],
        const PopupMenuItem(
          value: 'privacy',
          child: Text('How your messages are used'),
        ),
        if (!_session.isEmpty)
          const PopupMenuItem(
            value: 'clear',
            child: Text('Clear the waiting list'),
          ),
        const PopupMenuItem(
          value: 'forget',
          child: Text('Forget import memory'),
        ),
      ],
    );
  }

  /// What is shown before there is a month view.
  Widget _introduction(bool available, bool accepted) {
    if (!available) {
      return ImportUnavailableView(
        onOpenConfiguration: context.goToConfiguration,
      );
    }
    if (!accepted) {
      return ImportIntroView(
        messageWaiting: _inbox.hasMessages,
        onContinue: () async {
          await SmsImportRepository.acceptIntro();
          if (!mounted) return;
          setState(() {});
          _takeShared();
        },
        onDecline: () {
          _inbox.take();
          _leave();
        },
      );
    }
    return ImportStartView(
      onPaste: _paste,
      onType: _type,
      autoRead: _auto.isSupported ? _autoCard() : null,
    );
  }

  Widget _autoCard() => AutoReadCard(
    auto: _auto,
    onSetUp: _setUpAutoRead,
    onCheck: _checkNow,
    onTurnOff: _turnAutoReadOff,
  );

  Widget _browser(List<Transaction> imported) {
    final waiting = _session.items.where(_inView).toList();
    final added = imported.where((t) => isInMonth(t.date, _month)).toList();
    final range = _range(imported);
    final working = _auto.isOn && _auto.problem == null;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: MonthBar(
            month: _month,
            onPrevious: _month.isAfter(range.first)
                ? () => _show(shiftMonth(_month, -1))
                : null,
            onNext: _month.isBefore(range.last)
                ? () => _show(shiftMonth(_month, 1))
                : null,
            onPick: _pickMonth,
          ),
        ),
        SizedBox(
          height: 2,
          child: _loading ? const LinearProgressIndicator() : null,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
            children: [
              MonthOverviewCard(
                summary: MonthSummary.of(waiting, added),
                footer: working
                    ? AutoReadStatus(auto: _auto, onManage: _setUpAutoRead)
                    : null,
              ),
              if (_auto.isSupported && !working) ...[
                const SizedBox(height: 10),
                _autoCard(),
              ],
              ?_elsewhere(),
              const SizedBox(height: 12),
              SegmentedPills<_Tab>(
                options: [
                  (_Tab.waiting, _label('New', waiting.length), null),
                  (_Tab.added, _label('Added', added.length), null),
                  if (_auto.isOn)
                    (_Tab.removed, _label('Removed', _removed.length), null),
                ],
                selected: _tab,
                onChanged: (tab) => setState(() => _tab = tab),
              ),
              const SizedBox(height: 8),
              ...switch (_tab) {
                _Tab.waiting => _waitingList(waiting, added.length),
                _Tab.added => _addedList(added),
                _Tab.removed => _removedList(),
              },
            ],
          ),
        ),
      ],
    );
  }

  String _label(String name, int count) => count == 0 ? name : '$name · $count';

  String get _monthName => DateFormat('MMMM').format(_month);

  /// Points to entries waiting in months that are not on screen.
  Widget? _elsewhere() {
    final others = _session.items
        .where((item) => !item.isBlocked && !_inView(item))
        .toList();
    if (others.isEmpty) return null;
    final month = monthOf(others.first.date);
    final oneMonth = others.every((item) => isInMonth(item.date, month));
    final where = oneMonth
        ? 'in ${DateFormat('MMMM yyyy').format(month)}'
        : 'in other months';
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Material(
        color: AppColors.brandSoft,
        clipBehavior: Clip.antiAlias,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          onTap: () => _show(month, tab: _Tab.waiting),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${others.length} more to review $where',
                    style: AppFonts.body(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.onBrandSoft,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_forward_rounded,
                  size: 18,
                  color: AppColors.onBrandSoft,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _waitingList(List<ImportItem> waiting, int addedCount) {
    final skipped = _session.skipped;
    if (waiting.isEmpty) {
      return [
        _emptyWaiting(addedCount),
        if (skipped.isNotEmpty) _skippedCard(skipped),
      ];
    }
    final savable = waiting.where((item) => item.canSave).toList();
    final ticked = savable.where((item) => item.selected).length;
    final all = ticked == savable.length;
    return [
      Row(
        children: [
          Expanded(
            child: Text(
              'Tap to edit · swipe left to remove',
              style: AppFonts.body(fontSize: 12, color: AppColors.textMuted),
            ),
          ),
          if (savable.isNotEmpty)
            TextButton(
              onPressed: () => _session.selectAll(!all, _inView),
              child: Text(all ? 'Untick all' : 'Tick all'),
            ),
        ],
      ),
      for (final group in groupByDay(waiting, (ImportItem i) => i.date)) ...[
        DayHeader(day: group.day, today: DateTime.now()),
        for (final item in group.entries)
          Dismissible(
            key: ObjectKey(item),
            direction: DismissDirection.endToStart,
            background: const _RemoveBackground(),
            onDismissed: (_) => _remove(item),
            child: ImportItemCard(
              item: item,
              onTap: () => _edit(item),
              onSelected: (value) => _session.select(item, value),
            ),
          ),
      ],
      if (skipped.isNotEmpty) _skippedCard(skipped),
    ];
  }

  Widget _emptyWaiting(int addedCount) {
    if (_loading) {
      return const _Empty(
        icon: Icons.hourglass_empty_rounded,
        title: 'Reading your messages…',
        body: 'This takes a moment.',
      );
    }
    if (addedCount > 0) {
      return _Empty(
        icon: Icons.task_alt_rounded,
        title: 'All caught up',
        body: 'Nothing is waiting for $_monthName.',
        action: 'See what was added',
        onAction: () => setState(() => _tab = _Tab.added),
      );
    }
    if (_auto.isOn && _month.isBefore(_auto.earliestMonth)) {
      return _Empty(
        icon: Icons.history_toggle_off_rounded,
        title: 'Too far back',
        body:
            'Finzo reads SMS up to ${SmsAutoRead.historyMonths} months back. '
            'You can still paste an older message.',
        action: 'Paste a message',
        onAction: _paste,
      );
    }
    return _Empty(
      icon: Icons.inbox_outlined,
      title: 'No bank messages in $_monthName',
      body: _auto.isOn
          ? 'Use the arrows above to look at another month, or check your '
                'senders.'
          : 'Paste a message from your bank to add it.',
      action: _auto.isOn ? 'Choose senders' : 'Paste a message',
      onAction: _auto.isOn ? _setUpAutoRead : _paste,
    );
  }

  List<Widget> _addedList(List<Transaction> added) {
    if (added.isEmpty) {
      return [
        _Empty(
          icon: Icons.playlist_add_check_rounded,
          title: 'Nothing added for $_monthName',
          body: 'Transactions you add from bank messages are listed here.',
        ),
      ];
    }
    return [
      for (final group in groupByDay(added, (Transaction t) => t.date)) ...[
        DayHeader(day: group.day, today: DateTime.now()),
        for (final transaction in group.entries)
          AddedEntryCard(
            transaction: transaction,
            onTap: () => _openAdded(transaction),
          ),
      ],
    ];
  }

  List<Widget> _removedList() {
    if (_removed.isEmpty) {
      return [
        _Empty(
          icon: Icons.delete_outline_rounded,
          title: 'Nothing removed in $_monthName',
          body: 'Messages you remove from the list can be brought back here.',
        ),
      ];
    }
    return [
      for (final group in groupByDay(_removed, (ImportItem i) => i.date)) ...[
        DayHeader(day: group.day, today: DateTime.now()),
        for (final item in group.entries)
          RemovedEntryCard(item: item, onRestore: () => _restore(item)),
      ],
    ];
  }

  Widget _skippedCard(List<ParseOutcome> skipped) {
    return AppCard(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Left out of what you brought in (${skipped.length})',
            style: AppFonts.body(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          for (final outcome in skipped) ...[
            const SizedBox(height: 10),
            Text(
              outcome.skipReason!.label,
              style: AppFonts.body(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            if (outcome.rawText.isNotEmpty)
              Text(
                outcome.rawText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppFonts.body(fontSize: 12, color: AppColors.textMuted),
              ),
          ],
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () => context.goToAddTransaction(),
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add a transaction by hand'),
          ),
        ],
      ),
    );
  }

  /// The button that saves the ticked entries of the month on screen.
  Widget? _actionBar() {
    final waiting = _session.items.where(_inView).toList();
    if (!waiting.any((item) => !item.isBlocked)) return null;
    final count = _session.ready.where(_inView).length;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: count == 0 || _session.isSaving ? null : _save,
              icon: const Icon(Icons.add_task_rounded, size: 19),
              label: Text(switch (count) {
                0 => 'Tick the entries to add',
                1 => 'Add 1 transaction',
                _ => 'Add $count transactions',
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      alignment: Alignment.centerRight,
      decoration: BoxDecoration(
        color: AppColors.expense,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Icon(
        Icons.delete_outline_rounded,
        color: AppColors.onAccent,
        semanticLabel: 'Remove',
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  const _Empty({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 32),
      child: Column(
        children: [
          AppIconTile(
            size: 56,
            color: AppColors.primary.withValues(alpha: 0.13),
            child: Icon(icon, size: 27, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppFonts.display(fontSize: 16, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: AppFonts.body(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

class _TextSheet extends StatefulWidget {
  const _TextSheet();

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        12 +
            MediaQuery.viewInsetsOf(context).bottom +
            MediaQuery.paddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: AppSheetHandle()),
          const SizedBox(height: 8),
          Text(
            'Bank message',
            style: AppFonts.display(fontSize: 17, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _controller,
            autofocus: true,
            minLines: 4,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            // Keeps account details out of the keyboard's learned words.
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText:
                  'Paste one or more messages. Leave a blank line between them.',
              hintMaxLines: 3,
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, _controller.text),
            child: const Text('Read message'),
          ),
        ],
      ),
    );
  }
}
