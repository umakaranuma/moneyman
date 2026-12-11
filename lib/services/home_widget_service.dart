import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../features/subscriptions/data/subscription_repository.dart';
import '../features/subscriptions/domain/subscription.dart';
import '../features/subscriptions/domain/urgency.dart';
import '../features/subscriptions/presentation/widgets/subscription_widgets.dart';
import '../models/transaction.dart';
import '../utils/helpers.dart';
import 'storage_service.dart';

/// Keeps the Android home-screen widget showing this month's spending and the
/// next payments. The widget cannot run Dart, so it is given finished text.
class HomeWidgetService {
  HomeWidgetService._();

  static const _channel = MethodChannel('finzo/home_widget');
  static const _lines = 3;
  static Timer? _pending;

  static bool get _isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Updates the widget now and whenever what it shows changes.
  static void start() {
    if (!_isSupported) return;
    for (final listenable in [
      StorageService.transactionsListenable(),
      SubscriptionRepository.listenable(),
      StorageService.widgetSettingsListenable(),
    ]) {
      listenable.addListener(update);
    }
    update();
  }

  /// Waits briefly, so that a run of changes redraws the widget once.
  static void update() {
    if (!_isSupported) return;
    _pending?.cancel();
    _pending = Timer(const Duration(milliseconds: 400), () async {
      try {
        await _channel.invokeMethod(
          'update',
          snapshot(
            transactions: StorageService.getAllTransactions(),
            subscriptions: SubscriptionRepository.getAll(),
            now: DateTime.now(),
            // A locked app must not show amounts on the home screen.
            hideAmounts: StorageService.getConfigPasscodeEnabled(),
          ),
        );
      } catch (e) {
        developer.log('Widget update failed: $e', name: 'HomeWidget');
      }
    });
  }

  /// The text shown. Dates are written out because the widget is only redrawn
  /// while the app is open, so "in 3 days" would go stale.
  static Map<String, String> snapshot({
    required List<Transaction> transactions,
    required List<Subscription> subscriptions,
    required DateTime now,
    required bool hideAmounts,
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

    final date = DateFormat('d MMM');
    final due = SubscriptionSummary.upcoming(subscriptions, now);
    return {
      'title': 'Spent in ${DateFormat('MMMM').format(now)}',
      'spent': money(total(TransactionType.expense)),
      'income': 'Income ${money(total(TransactionType.income))}',
      'upcoming': due.isEmpty
          ? 'Nothing due in the next 30 days'
          : due
                .take(_lines)
                .map((s) {
                  final amount = hideAmounts ? null : s.formattedAmount;
                  return '${date.format(s.nextRenewalDate)} · '
                      '${s.displayName} ${dueVerb(s).toLowerCase()}'
                      '${amount == null ? '' : ' · $amount'}';
                })
                .join('\n'),
    };
  }
}
