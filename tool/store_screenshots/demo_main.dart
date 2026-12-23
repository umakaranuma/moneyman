// Starts Finzo filled with invented data, for taking store screenshots.
// It erases everything the app has stored, so run it on an emulator only:
//
//   flutter run -d emulator-5554 -t tool/store_screenshots/demo_main.dart \
//     --dart-define=FINZO_SMS=false
//
// Add --dart-define=DEMO_THEME=Light for the light screens.

import 'package:flutter/widgets.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:money_man/features/subscriptions/data/subscription_repository.dart';
import 'package:money_man/features/subscriptions/domain/billing_cycle.dart';
import 'package:money_man/features/subscriptions/domain/subscription.dart';
import 'package:money_man/main.dart' as app;
import 'package:money_man/models/account.dart';
import 'package:money_man/models/note.dart';
import 'package:money_man/models/reminder.dart';
import 'package:money_man/models/todo.dart';
import 'package:money_man/models/transaction.dart';
import 'package:money_man/services/account_service.dart';
import 'package:money_man/services/storage_service.dart';

const _theme = String.fromEnvironment('DEMO_THEME', defaultValue: 'Dark');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await StorageService.init();
  await AccountService.init();
  await SubscriptionRepository.init();
  await _seed();
  app.main();
}

var _nextId = 0;
String _id() => 'demo_${_nextId++}';

Future<void> _seed() async {
  for (final name in [
    'transactions',
    'notes',
    'todos',
    'reminders',
    'accounts',
    SubscriptionRepository.boxName,
  ]) {
    await Hive.box(name).clear();
  }

  // DEMO_CURRENCY=lkr shows the bank message import, offered in Sri Lanka only.
  await StorageService.setDefaultCurrencyCode(
    const String.fromEnvironment('DEMO_CURRENCY', defaultValue: 'usd'),
  );
  await StorageService.setConfigCarryOverEnabled(false);
  await StorageService.setConfigStyle(_theme);
  // The same ad-free period a user earns by watching a video.
  if (StorageService.adFreeUntil() == null) {
    await StorageService.extendAdFreePeriod(const Duration(days: 30));
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  await _seedTransactions(today);
  await _seedAccounts();
  await _seedSubscriptions(today);
  await _seedNotesTodosReminders(today);
}

Future<void> _add(
  DateTime date,
  String title,
  double amount,
  String category,
  AccountType account, {
  TransactionType type = TransactionType.expense,
}) => StorageService.addTransaction(
  Transaction(
    id: _id(),
    title: title,
    amount: amount,
    type: type,
    date: date,
    category: category,
    accountType: account,
  ),
);

Future<void> _seedTransactions(DateTime today) async {
  const cash = AccountType.cash;
  const card = AccountType.card;
  const bank = AccountType.bank;
  const income = TransactionType.income;

  // This month: 3,200 in, 750 out. Days are counted back from today, and kept
  // inside the month.
  DateTime thisMonth(int day, [int hour = 12]) => DateTime(
    today.year,
    today.month,
    day > today.day ? today.day : day,
    hour,
  );

  await _add(thisMonth(1, 9), 'Monthly salary', 2800, 'Salary', bank,
      type: income);
  await _add(thisMonth(8, 15), 'Freelance project', 400, 'Business', bank,
      type: income);
  await _add(thisMonth(2), 'Electricity bill', 118, 'Household', bank);
  await _add(thisMonth(3), 'Weekly groceries', 92.40, 'Food', card);
  await _add(thisMonth(4), 'Fuel', 55, 'Transport', card);
  await _add(thisMonth(5), 'Running shoes', 89, 'Apparel', card);
  await _add(thisMonth(5, 18), 'Birthday gift', 60, 'Gift', cash);
  await _add(thisMonth(6, 20), 'Dinner with friends', 48, 'Food', cash);
  await _add(thisMonth(7), 'Pharmacy', 34, 'Health', cash);
  await _add(thisMonth(8), 'Airport taxi', 32, 'Transport', cash);
  await _add(thisMonth(9), 'Home supplies', 46.50, 'Household', card);
  await _add(thisMonth(9, 19), 'Gym membership', 40, 'Health', card);
  await _add(thisMonth(10), 'Groceries', 74.60, 'Food', card);
  await _add(thisMonth(10, 20), 'Movie tickets', 24, 'Culture', card);
  await _add(thisMonth(11, 8), 'Books', 30, 'Culture', cash);
  await _add(thisMonth(11, 10), 'Coffee with Sam', 6.50, 'Food', cash);

  // The five months before: salary, some freelance work and normal spending.
  const history = [
    // months back, freelance, rent, groceries, transport, household,
    // health, culture
    (5, 150.0, 900.0, 392.0, 164.0, 210.0, 96.0, 118.0),
    (4, 320.0, 900.0, 358.0, 142.0, 168.0, 60.0, 187.0),
    (3, 0.0, 900.0, 421.0, 189.0, 143.0, 132.0, 92.0),
    (2, 480.0, 900.0, 367.0, 151.0, 236.0, 74.0, 141.0),
    (1, 260.0, 900.0, 344.0, 127.0, 159.0, 88.0, 105.0),
  ];
  for (final (back, freelance, rent, food, travel, home, health, fun)
      in history) {
    DateTime day(int d) => DateTime(today.year, today.month - back, d, 12);
    await _add(day(1), 'Monthly salary', 2800, 'Salary', bank, type: income);
    if (freelance > 0) {
      await _add(day(14), 'Freelance project', freelance, 'Business', cash,
          type: income);
    }
    await _add(day(2), 'Rent', rent, 'Household', bank);
    await _add(day(5), 'Groceries', food, 'Food', bank);
    await _add(day(9), 'Fuel and rides', travel, 'Transport', bank);
    await _add(day(15), 'Utilities', home, 'Household', bank);
    await _add(day(19), 'Health', health, 'Health', bank);
    await _add(day(23), 'Entertainment', fun, 'Culture', bank);
  }
}

/// Stored balances that add up to the net worth worked out from the
/// transactions above.
Future<void> _seedAccounts() async {
  var cash = 0.0, bank = 0.0, card = 0.0;
  for (final t in StorageService.getAllTransactions()) {
    final amount = t.type == TransactionType.income ? t.amount : -t.amount;
    switch (t.accountType) {
      case AccountType.cash:
        cash += amount;
      case AccountType.card:
        card += amount;
      case AccountType.bank:
      case AccountType.other:
        bank += amount;
    }
  }

  final accounts = [
    Account(
      id: 'cash_usd',
      name: 'Cash',
      category: AccountCategory.cash,
      currency: CurrencyType.usd,
      balance: cash,
    ),
    Account(
      id: 'accounts_usd',
      name: 'Everyday Bank',
      category: AccountCategory.bank,
      currency: CurrencyType.usd,
      balance: bank,
    ),
    Account(
      id: 'card_usd',
      name: 'Credit Card',
      category: AccountCategory.card,
      currency: CurrencyType.usd,
      balancePayable: 0,
      outstandingBalance: -card,
    ),
  ];
  for (final account in accounts) {
    await AccountService.addAccount(account);
  }
}

Future<void> _seedSubscriptions(DateTime today) async {
  var slot = 0;
  Future<void> add(
    String name,
    int cents,
    int days, {
    int leadDays = 0,
    BillingCycleType cycle = BillingCycleType.monthly,
    String? notes,
  }) async {
    final renewal = DateTime(today.year, today.month, today.day + days);
    final bought = BillingCycle.addMonthsClamped(renewal, -1);
    await SubscriptionRepository.save(
      Subscription(
        id: _id(),
        displayName: name,
        amountMinorUnits: cents,
        currency: CurrencyType.usd,
        purchaseDate: bought,
        cycle: cycle,
        anchorDate: bought,
        nextRenewalDate: renewal,
        deadlineLeadDays: leadDays,
        notes: notes,
        notificationSlot: slot++,
        createdAt: bought,
        updatedAt: bought,
      ),
    );
  }

  await add('Design App (free trial)', 1200, 3, leadDays: 1,
      notes: 'Free trial. Cancel before the first charge.');
  await add('Language App (free trial)', 699, 6, leadDays: 1,
      notes: 'Free trial. Cancel before the first charge.');
  await add('AI Assistant', 2000, 9);
  await add('Music Streaming', 1099, 11);
  await add('Cloud Storage', 299, 14);
  await add('Video Streaming', 1599, 18);
}

Future<void> _seedNotesTodosReminders(DateTime today) async {
  Future<void> note(String title, String content, String color, int daysAgo) {
    final at = today.subtract(Duration(days: daysAgo));
    return StorageService.addNote(
      Note(
        id: _id(),
        title: title,
        content: content,
        color: color,
        createdAt: at,
        updatedAt: at,
      ),
    );
  }

  await note('December budget',
      'Groceries 350\nTransport 150\nGifts 120\nSave at least 800', '#FF9800', 0);
  await note('Holiday gift ideas',
      'Mum: scarf\nDad: coffee beans\nSam: board game', '#4CAF50', 1);
  await note('Trip to the coast',
      'Book the train early. Compare two hotels before paying.', '#2196F3', 3);
  await note('Cancel before renewal',
      'Check both free trials this week.', '#9C27B0', 4);
  await note('Warranty details',
      'Washing machine: 2 years from March.', '#F44336', 8);

  Future<void> todo(String title, {bool done = false, String? description}) =>
      StorageService.addTodo(
        Todo(
          id: _id(),
          title: title,
          description: description,
          scheduledDate: today,
          isDone: done,
          createdAt: today,
          updatedAt: today,
        ),
      );

  await todo('Pay electricity bill', done: true);
  await todo('Add this week\'s receipts', done: true);
  await todo('Cancel the design app trial',
      description: 'Before it charges USD 12.00');
  await todo('Transfer 200 to savings');
  await todo('Buy a birthday card');
  await todo('Review December budget');

  Future<void> reminder(String title, int days, int hour, {double? amount}) {
    final due = DateTime(today.year, today.month, today.day + days);
    return StorageService.addReminder(
      Reminder(
        id: _id(),
        type: amount == null ? ReminderType.general : ReminderType.loan,
        title: title,
        createdAt: today,
        dueDate: due,
        dueTimeHour: hour,
        dueTimeMinute: 0,
        loanAmount: amount,
        recurrence: ReminderRecurrence.monthly,
      ),
    );
  }

  await reminder('Pay rent', 21, 9);
  await reminder('Car loan instalment', 4, 10, amount: 240);
  await reminder('Check monthly budget', 1, 18);
}
