import 'package:intl/intl.dart';
import '../../../models/note.dart';
import '../../../models/reminder.dart';
import '../../../models/todo.dart';
import '../../../models/transaction.dart';
import '../../../utils/note_organizer.dart';
import '../../subscriptions/domain/subscription.dart';

/// The option chips of the search screen.
enum SearchScope {
  all,
  expenses,
  income,
  transfers,
  bookmarks,
  notes,
  todos,
  reminders,
  subscriptions,
}

extension SearchScopeInfo on SearchScope {
  String get label {
    switch (this) {
      case SearchScope.all:
        return 'All';
      case SearchScope.expenses:
        return 'Expenses';
      case SearchScope.income:
        return 'Income';
      case SearchScope.transfers:
        return 'Transfers';
      case SearchScope.bookmarks:
        return 'Bookmarks';
      case SearchScope.notes:
        return 'Notes';
      case SearchScope.todos:
        return 'Todos';
      case SearchScope.reminders:
        return 'Reminders';
      case SearchScope.subscriptions:
        return 'Subscriptions';
    }
  }

  /// Scopes whose results are all transactions.
  bool get isTransactionScope =>
      this == SearchScope.expenses ||
      this == SearchScope.income ||
      this == SearchScope.transfers ||
      this == SearchScope.bookmarks;
}

/// Everything that can be searched.
class SearchData {
  final List<Transaction> transactions;
  final List<Note> notes;
  final List<Todo> todos;
  final List<Reminder> reminders;
  final List<Subscription> subscriptions;

  const SearchData({
    this.transactions = const [],
    this.notes = const [],
    this.todos = const [],
    this.reminders = const [],
    this.subscriptions = const [],
  });
}

/// What matched a query, each list already in display order.
class SearchResults {
  final SearchData matches;

  const SearchResults(this.matches);

  List<Transaction> transactionsIn(SearchScope scope) {
    final all = matches.transactions;
    switch (scope) {
      case SearchScope.all:
        return all;
      case SearchScope.expenses:
        return all.where((t) => t.type == TransactionType.expense).toList();
      case SearchScope.income:
        return all.where((t) => t.type == TransactionType.income).toList();
      case SearchScope.transfers:
        return all.where((t) => t.type == TransactionType.transfer).toList();
      case SearchScope.bookmarks:
        return all.where((t) => t.isBookmarked).toList();
      case SearchScope.notes:
      case SearchScope.todos:
      case SearchScope.reminders:
      case SearchScope.subscriptions:
        return const [];
    }
  }

  int count(SearchScope scope) {
    switch (scope) {
      case SearchScope.all:
        return matches.transactions.length +
            matches.notes.length +
            matches.todos.length +
            matches.reminders.length +
            matches.subscriptions.length;
      case SearchScope.expenses:
      case SearchScope.income:
      case SearchScope.transfers:
      case SearchScope.bookmarks:
        return transactionsIn(scope).length;
      case SearchScope.notes:
        return matches.notes.length;
      case SearchScope.todos:
        return matches.todos.length;
      case SearchScope.reminders:
        return matches.reminders.length;
      case SearchScope.subscriptions:
        return matches.subscriptions.length;
    }
  }

  double totalAmount(SearchScope scope) =>
      transactionsIn(scope).fold(0, (sum, t) => sum + t.amount);
}

/// Search across the whole app. Kept free of widgets and storage so it can be
/// tested.
class GlobalSearch {
  /// Every word of [query] must appear somewhere in an item for it to match.
  /// An empty query matches everything.
  static SearchResults run(SearchData data, String query) {
    final terms = NoteOrganizer.searchTerms(query);

    final transactions =
        data.transactions
            .where((t) => _contains(_transactionText(t), terms))
            .toList()
          ..sort((a, b) => b.date.compareTo(a.date));
    final notes =
        data.notes.where((n) => NoteOrganizer.matches(n, terms)).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    final todos =
        data.todos.where((t) => _contains(_todoText(t), terms)).toList()
          ..sort((a, b) => b.scheduledDate.compareTo(a.scheduledDate));
    final reminders =
        data.reminders.where((r) => _contains(_reminderText(r), terms)).toList()
          ..sort(
            (a, b) => (a.effectiveDate ?? a.createdAt).compareTo(
              b.effectiveDate ?? b.createdAt,
            ),
          );
    final subscriptions =
        data.subscriptions
            .where((s) => _contains(_subscriptionText(s), terms))
            .toList()
          ..sort((a, b) => a.nextRenewalDate.compareTo(b.nextRenewalDate));

    return SearchResults(
      SearchData(
        transactions: transactions,
        notes: notes,
        todos: todos,
        reminders: reminders,
        subscriptions: subscriptions,
      ),
    );
  }

  static bool _contains(List<String?> fields, List<String> terms) {
    if (terms.isEmpty) return true;
    final haystack = fields.whereType<String>().join('\n').toLowerCase();
    return terms.every(haystack.contains);
  }

  static String _date(DateTime date) =>
      DateFormat('d MMMM yyyy EEEE').format(date);

  /// Plain and grouped, so both "12000" and "12,000" find an amount.
  static String _amount(double amount) =>
      '${amount.toStringAsFixed(2)} '
      '${NumberFormat('#,##0.00', 'en_US').format(amount)}';

  static List<String?> _transactionText(Transaction t) => [
    t.title,
    t.category,
    t.note,
    t.fromAccount,
    t.toAccount,
    t.accountType.name,
    t.type.name,
    _amount(t.amount),
    _date(t.date),
  ];

  static List<String?> _todoText(Todo t) => [
    t.title,
    t.description,
    t.isDone ? 'done' : 'pending',
    _date(t.scheduledDate),
  ];

  static List<String?> _reminderText(Reminder r) => [
    r.title,
    r.label,
    r.note,
    r.type == ReminderType.general ? r.recurrence.name : r.type.name,
    if (r.loanAmount != null) _amount(r.loanAmount!),
    if (r.effectiveDate != null) _date(r.effectiveDate!),
  ];

  static List<String?> _subscriptionText(Subscription s) => [
    s.displayName,
    s.notes,
    s.status.name,
    s.isPackage ? 'package' : 'subscription',
    s.formattedAmount,
    _date(s.nextRenewalDate),
  ];
}
