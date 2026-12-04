import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../core/router/app_router.dart';
import '../../../../models/note.dart';
import '../../../../models/reminder.dart';
import '../../../../models/todo.dart';
import '../../../../models/transaction.dart';
import '../../../../services/storage_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../../../../utils/note_organizer.dart';
import '../../../../widgets/note_card.dart' show noteColor;
import '../../../../widgets/ui_kit.dart';
import '../../../subscriptions/data/subscription_repository.dart';
import '../../../subscriptions/domain/subscription.dart';
import '../../../subscriptions/presentation/widgets/subscription_widgets.dart'
    show ProviderAvatar;
import '../../domain/global_search.dart';
import '../widgets/transaction_item.dart';

/// Global search: transactions, bookmarks, notes, todos, reminders and
/// subscriptions, narrowed with the option chips.
class HomeSearchScreen extends StatefulWidget {
  final String initialQuery;

  const HomeSearchScreen({super.key, required this.initialQuery});

  @override
  State<HomeSearchScreen> createState() => _HomeSearchScreenState();
}

class _HomeSearchScreenState extends State<HomeSearchScreen> {
  /// Rows shown per group on the "All" view before "Show all".
  static const _previewCount = 4;

  late final TextEditingController _controller;
  SearchScope _scope = SearchScope.all;
  SearchData _data = const SearchData();
  SearchResults _results = const SearchResults(SearchData());

  /// Groups the user opened up on the "All" view.
  final _expanded = <String>{};

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuery);
    _load();
    _controller.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    _controller.removeListener(_onQueryChanged);
    _controller.dispose();
    super.dispose();
  }

  void _load() {
    _data = SearchData(
      transactions: StorageService.getAllTransactions(),
      notes: StorageService.getAllNotes(),
      todos: StorageService.getAllTodos(),
      reminders: StorageService.getAllReminders(),
      subscriptions: SubscriptionRepository.getAll(),
    );
    _results = GlobalSearch.run(_data, _controller.text);
  }

  void _onQueryChanged() {
    setState(() => _results = GlobalSearch.run(_data, _controller.text));
  }

  /// Opens an item, then reloads in case it was edited or deleted.
  Future<void> _open(Future<Object?> Function() push) async {
    FocusScope.of(context).unfocus();
    await push();
    if (mounted) setState(_load);
  }

  List<String> get _terms => NoteOrganizer.searchTerms(_controller.text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          _header(),
          Expanded(
            child: _results.count(_scope) == 0 ? _emptyState() : _resultList(),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide(color: color),
    );

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  AppIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Back',
                    size: 40,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      style: AppFonts.body(
                        fontSize: 14,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Search everything...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 11,
                        ),
                        border: border(AppColors.outline),
                        enabledBorder: border(AppColors.outline),
                        focusedBorder: border(AppColors.primary),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: AppColors.textMuted,
                        ),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.textMuted,
                                ),
                                onPressed: _controller.clear,
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                itemCount: SearchScope.values.length,
                separatorBuilder: (context, index) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final scope = SearchScope.values[index];
                  return _ScopeChip(
                    label: scope.label,
                    count: _results.count(scope),
                    selected: scope == _scope,
                    onTap: () => setState(() => _scope = scope),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultList() {
    final rows = _scope == SearchScope.all ? _groupedRows() : _scopeRows();
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        4,
        16,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index],
    );
  }

  /// The "All" view: one titled group per kind of item.
  List<Widget> _groupedRows() {
    final matches = _results.matches;
    final rows = <Widget>[];

    void group<T>(String title, List<T> items, Widget Function(T) row) {
      if (items.isEmpty) return;
      final expanded = _expanded.contains(title);
      rows.add(_GroupHeader(title: title, count: items.length));
      rows.addAll(
        (expanded ? items : items.take(_previewCount)).map<Widget>(row),
      );
      if (items.length > _previewCount) {
        rows.add(
          Center(
            child: TextButton(
              onPressed: () => setState(
                () => expanded ? _expanded.remove(title) : _expanded.add(title),
              ),
              child: Text(expanded ? 'Show less' : 'Show all ${items.length}'),
            ),
          ),
        );
      }
    }

    group('Transactions', matches.transactions, _transactionRow);
    group('Notes', matches.notes, _noteRow);
    group('Todos', matches.todos, _todoRow);
    group('Reminders', matches.reminders, _reminderRow);
    group('Subscriptions', matches.subscriptions, _subscriptionRow);
    return rows;
  }

  /// A single option chip: a summary line, then every match.
  List<Widget> _scopeRows() {
    final matches = _results.matches;
    final count = _results.count(_scope);
    final showTotal =
        _scope.isTransactionScope && _scope != SearchScope.bookmarks;

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                count == 1 ? '1 result' : '$count results',
                style: AppFonts.body(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
            if (showTotal)
              Text(
                'Total ${Helpers.formatCurrency(_results.totalAmount(_scope))}',
                style: AppFonts.money(
                  fontSize: 13,
                  color: _scope == SearchScope.income
                      ? AppColors.income
                      : _scope == SearchScope.expenses
                      ? AppColors.expense
                      : AppColors.transfer,
                ),
              ),
          ],
        ),
      ),
      ...switch (_scope) {
        SearchScope.notes => matches.notes.map(_noteRow),
        SearchScope.todos => matches.todos.map(_todoRow),
        SearchScope.reminders => matches.reminders.map(_reminderRow),
        SearchScope.subscriptions => matches.subscriptions.map(
          _subscriptionRow,
        ),
        _ => _results.transactionsIn(_scope).map(_transactionRow),
      },
    ];
  }

  String _day(DateTime date) => DateFormat('d MMM yyyy').format(date);

  Widget _card(Widget child) => AppCard(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: child,
  );

  Widget _transactionRow(Transaction t) {
    final category = t.category ?? '';
    return _card(
      TransactionItem(
        transaction: t,
        subtitle: [if (category.isNotEmpty) category, _day(t.date)].join(' • '),
        terms: _terms,
        showBookmark: t.isBookmarked,
        onTap: () => _open(() => context.goToEditTransaction<bool>(t)),
      ),
    );
  }

  Widget _noteRow(Note note) {
    final color = noteColor(note.color);
    final preview = NoteOrganizer.preview(
      NoteOrganizer.bodyBelowTitle(note),
      _terms,
    );
    return _card(
      _ResultTile(
        leading: AppIconTile(
          color: color.withValues(alpha: 0.14),
          child: Icon(Icons.sticky_note_2_outlined, size: 19, color: color),
        ),
        title: note.title,
        subtitle: preview.isEmpty ? 'Note' : preview,
        trailing: _day(note.createdAt),
        terms: _terms,
        onTap: () => _open(() => context.goToEditNote<Object>(note)),
      ),
    );
  }

  Widget _todoRow(Todo todo) {
    final color = todo.isDone ? AppColors.income : AppColors.primary;
    final description = todo.description?.trim() ?? '';
    final status = todo.isDone ? 'Done' : 'Pending';
    return _card(
      _ResultTile(
        leading: AppIconTile(
          color: color.withValues(alpha: 0.14),
          child: Icon(
            todo.isDone
                ? Icons.check_circle_outline_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 19,
            color: color,
          ),
        ),
        title: todo.title,
        subtitle: description.isEmpty ? status : '$status • $description',
        trailing: _day(todo.scheduledDate),
        terms: _terms,
        onTap: () => _open(() => context.goToEditTodo(todo)),
      ),
    );
  }

  Widget _reminderRow(Reminder reminder) {
    final kind = switch (reminder.type) {
      ReminderType.loan => 'Loan',
      ReminderType.package => 'Package',
      ReminderType.general => switch (reminder.recurrence) {
        ReminderRecurrence.daily => 'Daily',
        ReminderRecurrence.monthly => 'Monthly',
        ReminderRecurrence.annually => 'Annually',
      },
    };
    final detail = [
      reminder.label,
      reminder.note,
    ].map((v) => v?.trim() ?? '').where((v) => v.isNotEmpty).join(' • ');
    final date = reminder.effectiveDate;
    return _card(
      _ResultTile(
        leading: AppIconTile(
          color: AppColors.warning.withValues(alpha: 0.16),
          child: const Icon(
            Icons.notifications_none_rounded,
            size: 20,
            color: AppColors.warning,
          ),
        ),
        title: reminder.title,
        subtitle: detail.isEmpty ? kind : '$kind • $detail',
        trailing: date == null ? null : _day(date),
        terms: _terms,
        onTap: () => _open(() => context.goToEditReminder<Object>(reminder)),
      ),
    );
  }

  Widget _subscriptionRow(Subscription s) {
    final verb = s.isPackage ? 'Expires' : 'Renews';
    final status = switch (s.status) {
      SubscriptionStatus.active => '$verb ${_day(s.nextRenewalDate)}',
      SubscriptionStatus.paused => 'Paused',
      SubscriptionStatus.cancelled => 'Cancelled',
      SubscriptionStatus.expired => 'Expired',
    };
    return _card(
      _ResultTile(
        leading: ProviderAvatar(
          name: s.displayName,
          isPackage: s.isPackage,
          size: 38,
        ),
        title: s.displayName,
        subtitle: status,
        trailing: s.formattedAmount,
        terms: _terms,
        onTap: () => _open(() => context.goToSubscriptionDetail(s.id)),
      ),
    );
  }

  Widget _emptyState() {
    final query = _controller.text.trim();
    final elsewhere = _results.count(SearchScope.all);
    final String title;
    final String message;
    if (query.isNotEmpty) {
      title = 'No results for "$query"';
      message = _scope == SearchScope.all
          ? 'Try a different word, amount or date.'
          : 'Nothing in ${_scope.label.toLowerCase()} matches.';
    } else if (_scope == SearchScope.bookmarks) {
      title = 'No bookmarks yet';
      message = 'Bookmarked transactions show up here.';
    } else if (_scope == SearchScope.all) {
      title = 'Nothing to search yet';
      message = 'Your transactions, notes and reminders show up here.';
    } else {
      title = 'No ${_scope.label.toLowerCase()} yet';
      message = 'They show up here once you add some.';
    }

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIconTile(
              size: 64,
              color: AppColors.brandSoft,
              child: Icon(
                query.isEmpty ? Icons.search_rounded : Icons.search_off_rounded,
                size: 30,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppFonts.display(
                fontSize: 17,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppFonts.body(fontSize: 13, color: AppColors.textMuted),
            ),
            if (_scope != SearchScope.all && elsewhere > 0) ...[
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => setState(() => _scope = SearchScope.all),
                child: Text('Search all ($elsewhere)'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScopeChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _ScopeChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.onPrimary : AppColors.textPrimary;
    return Semantics(
      selected: selected,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.outline,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: AppFonts.body(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: foreground,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppFonts.money(
                    fontSize: 11.5,
                    color: selected
                        ? AppColors.onPrimary.withValues(alpha: 0.85)
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  final String title;
  final int count;

  const _GroupHeader({required this.title, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 12, 2, 8),
      child: Row(
        children: [
          Text(
            title,
            style: AppFonts.display(fontSize: 14, color: AppColors.textPrimary),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: AppFonts.money(fontSize: 12, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

/// A result that is not a transaction.
class _ResultTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final String? trailing;
  final List<String> terms;
  final VoidCallback onTap;

  const _ResultTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.terms,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HighlightedText(
                    title,
                    terms: terms,
                    style: AppFonts.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  HighlightedText(
                    subtitle,
                    terms: terms,
                    style: AppFonts.body(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 10),
              Text(
                trailing!,
                style: AppFonts.body(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
