import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/home/domain/global_search.dart';
import 'package:money_man/models/note.dart';
import 'package:money_man/models/reminder.dart';
import 'package:money_man/models/todo.dart';
import 'package:money_man/models/transaction.dart';

void main() {
  Transaction transaction(
    String id,
    TransactionType type, {
    String title = 'item',
    double amount = 10,
    String? category,
    bool bookmarked = false,
    DateTime? date,
  }) => Transaction(
    id: id,
    title: title,
    amount: amount,
    type: type,
    date: date ?? DateTime(2026, 3, 5),
    category: category,
    accountType: AccountType.cash,
    isBookmarked: bookmarked,
  );

  final data = SearchData(
    transactions: [
      transaction(
        'lunch',
        TransactionType.expense,
        title: 'Lunch',
        amount: 200,
        category: 'Food',
      ),
      transaction(
        'salary',
        TransactionType.income,
        title: 'Salary',
        amount: 12000,
        bookmarked: true,
        date: DateTime(2026, 4, 1),
      ),
      transaction('move', TransactionType.transfer, title: 'To savings'),
    ],
    notes: [
      Note(
        id: 'n',
        title: 'Rent',
        content: 'Pay the landlord',
        createdAt: DateTime(2026, 3, 1),
        updatedAt: DateTime(2026, 3, 1),
      ),
    ],
    todos: [
      Todo(
        id: 't',
        title: 'Buy lunch box',
        scheduledDate: DateTime(2026, 3, 2),
        createdAt: DateTime(2026, 3, 1),
        updatedAt: DateTime(2026, 3, 1),
      ),
    ],
    reminders: [
      Reminder(
        id: 'r',
        type: ReminderType.loan,
        title: 'Car loan',
        loanAmount: 5000,
        createdAt: DateTime(2026, 3, 1),
        dueDate: DateTime(2026, 3, 20),
      ),
    ],
  );

  test('an empty query matches everything, newest transaction first', () {
    final results = GlobalSearch.run(data, '  ');
    expect(results.count(SearchScope.all), 6);
    expect(results.matches.transactions.first.id, 'salary');
  });

  test('one word is found across different kinds of item', () {
    final results = GlobalSearch.run(data, 'LUNCH');
    expect(results.count(SearchScope.all), 2);
    expect(results.count(SearchScope.expenses), 1);
    expect(results.count(SearchScope.todos), 1);
    expect(results.count(SearchScope.notes), 0);
  });

  test('every word has to match', () {
    expect(GlobalSearch.run(data, 'lunch food').count(SearchScope.all), 1);
    expect(GlobalSearch.run(data, 'lunch rent').count(SearchScope.all), 0);
  });

  test('amounts match with or without separators', () {
    for (final query in ['12000', '12,000']) {
      expect(GlobalSearch.run(data, query).count(SearchScope.income), 1);
    }
    expect(GlobalSearch.run(data, '5,000').count(SearchScope.reminders), 1);
  });

  test('items can be found by month', () {
    final results = GlobalSearch.run(data, 'april');
    expect(results.matches.transactions.single.id, 'salary');
  });

  test('transaction chips split by type and bookmark', () {
    final results = GlobalSearch.run(data, '');
    expect(results.transactionsIn(SearchScope.expenses).single.id, 'lunch');
    expect(results.transactionsIn(SearchScope.transfers).single.id, 'move');
    expect(results.transactionsIn(SearchScope.bookmarks).single.id, 'salary');
    expect(results.totalAmount(SearchScope.expenses), 200);
    expect(results.transactionsIn(SearchScope.notes), isEmpty);
  });
}
