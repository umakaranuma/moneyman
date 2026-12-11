import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../features/subscriptions/data/subscription_repository.dart';
import '../features/subscriptions/domain/subscription.dart';
import '../features/subscriptions/domain/urgency.dart';
import '../features/subscriptions/presentation/widgets/subscription_widgets.dart';
import '../models/reminder.dart';
import '../models/todo.dart';
import '../models/transaction.dart';
import '../utils/helpers.dart';
import 'storage_service.dart';

/// The home-screen widgets a person can choose from.
enum WidgetDesign {
  // 4 × 2
  overview(
    id: 'overview',
    name: 'Overview',
    size: '4 × 2',
    blurb: 'Clock, this month\'s spending and what needs you today.',
  ),
  payments(
    id: 'payments',
    name: 'Coming up',
    size: '4 × 2',
    blurb: 'Your next subscription and trial payments, with the clock.',
  ),
  cashflow(
    id: 'cashflow',
    name: 'Money flow',
    size: '4 × 2',
    blurb: 'Balance with income and spending side by side.',
  ),
  clock(
    id: 'clock',
    name: 'Clock',
    size: '4 × 2',
    blurb: 'A large clock with this month\'s spending underneath.',
  ),
  // 2 × 2
  balance(
    id: 'balance',
    name: 'Balance',
    size: '2 × 2',
    blurb: 'A compact card with your balance and what is waiting.',
  ),
  ring(
    id: 'ring',
    name: 'Spending ring',
    size: '2 × 2',
    blurb: 'A ring showing how much of this month\'s income is spent.',
  ),
  next(
    id: 'next',
    name: 'Next payment',
    size: '2 × 2',
    blurb: 'The next payment that is due, with its date and amount.',
  ),
  today(
    id: 'today',
    name: 'Today',
    size: '2 × 2',
    blurb: 'Payments, tasks and reminders waiting for you.',
  ),
  // 4 × 3
  dashboard(
    id: 'dashboard',
    name: 'Dashboard',
    size: '4 × 3',
    blurb: 'Balance, income, spending, counts and your next payments.',
  );

  const WidgetDesign({
    required this.id,
    required this.name,
    required this.size,
    required this.blurb,
  });

  final String id;
  final String name;
  final String size;
  final String blurb;

  /// Whether the widget is a small square.
  bool get isSquare => size == '2 × 2';
}

enum PinResult { requested, unsupported, failed }

/// Keeps the Android home-screen widgets up to date. A widget cannot run Dart,
/// so it is given finished text. The clock and date draw themselves.
class HomeWidgetService {
  HomeWidgetService._();

  static const _channel = MethodChannel('finzo/home_widget');
  static const _payments = 5;
  static Timer? _pending;

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Updates the widgets now and whenever what they show changes.
  static void start() {
    if (!isSupported) return;
    for (final listenable in [
      StorageService.transactionsListenable(),
      SubscriptionRepository.listenable(),
      StorageService.widgetSettingsListenable(),
      StorageService.todosListenable(),
      StorageService.remindersListenable(),
    ]) {
      listenable.addListener(update);
    }
    update();
  }

  /// Waits briefly, so that a run of changes redraws the widgets once.
  static void update() {
    if (!isSupported) return;
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 400), () async {
      try {
        await _channel.invokeMethod('update', currentSnapshot());
      } catch (e) {
        developer.log('Widget update failed: $e', name: 'HomeWidget');
      }
    });
  }

  /// What the widgets show right now, from the stored records.
  static Map<String, String> currentSnapshot() => snapshot(
    transactions: StorageService.getAllTransactions(),
    subscriptions: SubscriptionRepository.getAll(),
    todos: StorageService.getAllTodos(),
    reminders: StorageService.getAllReminders(),
    now: DateTime.now(),
    // The widgets follow the app's own light or dark choice.
    dark: StorageService.getConfigStyle() != 'Light',
    // A locked app must not show amounts on the home screen.
    hideAmounts:
        StorageService.getConfigPasscodeEnabled() ||
        StorageService.getWidgetHideAmounts(),
  );

  /// Asks the launcher to add [design]. The person confirms on the home screen.
  static Future<PinResult> pin(WidgetDesign design) async {
    if (!isSupported) return PinResult.unsupported;
    try {
      // Make sure it opens with data rather than the picker sample.
      await _channel.invokeMethod('update', currentSnapshot());
      return switch (await _channel.invokeMethod<String>('pin', design.id)) {
        'requested' => PinResult.requested,
        'unsupported' => PinResult.unsupported,
        _ => PinResult.failed,
      };
    } catch (e) {
      developer.log('Widget pin failed: $e', name: 'HomeWidget');
      return PinResult.failed;
    }
  }

  /// How many of each design are on a home screen.
  static Future<Map<WidgetDesign, int>> placed() async {
    if (!isSupported) return {};
    try {
      final raw = await _channel.invokeMapMethod<String, int>('placed');
      return {
        for (final design in WidgetDesign.values) design: raw?[design.id] ?? 0,
      };
    } catch (_) {
      return {};
    }
  }

  /// The text shown. Dates are written out because the widgets are only
  /// redrawn while the app is in use, so "in 3 days" would go stale.
  static Map<String, String> snapshot({
    required List<Transaction> transactions,
    required List<Subscription> subscriptions,
    required List<Todo> todos,
    required List<Reminder> reminders,
    required DateTime now,
    required bool hideAmounts,
    bool dark = true,
  }) {
    double total(TransactionType type) => transactions
        .where(
          (t) =>
              t.type == type &&
              t.date.year == now.year &&
              t.date.month == now.month,
        )
        .fold(0.0, (sum, t) => sum + t.amount);

    String money(double amount) =>
        hideAmounts ? '••••' : Helpers.formatCurrency(amount);

    final month = DateFormat('MMMM').format(now);
    final income = total(TransactionType.income);
    final spent = total(TransactionType.expense);

    DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
    final today = day(now);
    final payments = SubscriptionSummary.upcoming(
      subscriptions,
      now,
      days: 7,
    ).length;
    // Overdue tasks still need doing, so they count too.
    final tasks = todos
        .where((t) => !t.isDone && !day(t.scheduledDate).isAfter(today))
        .length;
    final coming = reminders.where((r) {
      final date = r.effectiveDate;
      return date != null && !day(date).isBefore(today);
    }).length;

    // How far the month's income has gone. The ratio shows how a person is
    // doing, so it is hidden with the amounts.
    final ratio = income > 0 ? spent / income : 0.0;
    final pct = hideAmounts ? 0 : (ratio * 100).clamp(0, 100).round();
    final pctLabel = hideAmounts
        ? 'Amounts hidden'
        : income <= 0
        ? (spent > 0 ? 'No income yet this month' : 'No spending yet')
        : '${(ratio * 100).round()}% of income spent';

    // Income and spending as bars, each against the larger of the two.
    final larger = income > spent ? income : spent;
    int bar(double v) =>
        hideAmounts || larger <= 0 ? 0 : (v / larger * 100).clamp(0, 100).round();
    final pctText = hideAmounts
        ? '••'
        : income <= 0
        ? '—'
        : '${(ratio * 100).round()}%';

    final dateFormat = DateFormat('d MMM');
    final due = SubscriptionSummary.upcoming(subscriptions, now);
    final data = <String, String>{
      'month': month,
      'spentLabel': 'Spent in $month',
      'balanceLabel': 'Balance · $month',
      'spent': money(spent),
      'income': money(income),
      'balance': money(income - spent),
      'incomeLine': 'Income ${money(income)}',
      'spentLine': 'Spent ${money(spent)}',
      'payments': '$payments',
      'tasks': '$tasks',
      'reminders': '$coming',
      'attention': '${payments + tasks + coming}',
      'pct': '$pct',
      'pctLabel': pctLabel,
      'pctText': pctText,
      'barIncome': '${bar(income)}',
      'barSpent': '${bar(spent)}',
      'dark': dark ? '1' : '0',
      'upEmpty': subscriptions.isEmpty
          ? 'No subscriptions yet'
          : 'All clear. Nothing due in the next 30 days',
      'updated': DateFormat('d MMM, HH:mm').format(now),
    };
    for (var i = 0; i < _payments; i++) {
      final n = i + 1;
      if (i >= due.length) break;
      final s = due[i];
      final verb = dueVerb(s);
      data['up${n}_date'] = dateFormat.format(s.nextRenewalDate);
      data['up${n}_name'] = verb == 'Renews'
          ? s.displayName
          : '${s.displayName} · ${verb.toLowerCase()}';
      data['up${n}_amount'] = hideAmounts ? '' : (s.formattedAmount ?? '');
    }
    return data;
  }
}
