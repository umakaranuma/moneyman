import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/subscriptions/domain/billing_cycle.dart';
import 'package:money_man/features/subscriptions/domain/reminder_planner.dart';
import 'package:money_man/features/subscriptions/domain/subscription.dart';
import 'package:money_man/features/subscriptions/domain/subscription_lifecycle.dart';
import 'package:money_man/features/subscriptions/domain/urgency.dart';
import 'package:money_man/features/subscriptions/services/subscription_reminder_scheduler.dart';
import 'package:money_man/models/account.dart';

final now = DateTime(2026, 3, 10, 9);

Subscription sub({
  String id = 's',
  int amount = 1200,
  BillingCycleType cycle = BillingCycleType.monthly,
  int? customDays,
  bool isTrial = false,
  DateTime? next,
  SubscriptionStatus status = SubscriptionStatus.active,
  CurrencyType currency = CurrencyType.lkr,
}) {
  final renewal = next ?? DateTime(2026, 3, 15);
  return Subscription(
    id: id,
    displayName: id,
    amountMinorUnits: amount,
    currency: currency,
    purchaseDate: DateTime(2026, 3, 8),
    cycle: cycle,
    customIntervalDays: customDays,
    isTrial: isTrial,
    anchorDate: renewal,
    nextRenewalDate: renewal,
    status: status,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  group('Free trial', () {
    test('counts down the days to the first charge', () {
      expect(
        Countdown.of(sub(isTrial: true), now).text,
        '5 days left in free trial',
      );
      expect(
        Countdown.of(
          sub(isTrial: true, next: DateTime(2026, 3, 11)),
          now,
        ).text,
        '1 day left in free trial',
      );
      expect(
        Countdown.of(sub(isTrial: true, next: DateTime(2026, 3, 9)), now).text,
        'Free trial ended',
      );
    });

    test('becomes an ordinary subscription once paid', () {
      final paid = SubscriptionLifecycle.markRenewed(sub(isTrial: true), now);
      expect(paid.isTrial, isFalse);
      expect(paid.nextRenewalDate, DateTime(2026, 4, 15));
    });

    test('survives a save, and older records have none', () {
      expect(Subscription.fromJson(sub(isTrial: true).toJson()).isTrial, isTrue);
      final old = sub().toJson()..remove('isTrial');
      expect(Subscription.fromJson(old).isTrial, isFalse);
    });

    test('only its first alert speaks of the trial', () {
      final trial = sub(isTrial: true);
      final alerts = ReminderPlanner.plan(trial, now);
      final titles = [
        for (final alert in alerts)
          SubscriptionReminderScheduler.message(trial, alert).$1,
      ];
      expect(titles.first, contains('free trial ends'));
      expect(titles.last, contains('renews on'));
    });
  });

  group('Recurring cost', () {
    test('adds every cycle up by month and year', () {
      final costs = SubscriptionSummary.recurringCost([
        sub(id: 'monthly', amount: 1000),
        sub(id: 'yearly', amount: 12000, cycle: BillingCycleType.yearly),
        sub(id: 'weekly', amount: 700, cycle: BillingCycleType.weekly),
      ]);
      // 12 000 + 12 000 + 700 * 365 / 7 a year.
      expect(costs[CurrencyType.lkr]!.yearly, 60500);
      expect(costs[CurrencyType.lkr]!.monthly, 5042);
    });

    test('leaves out trials, packages and cancelled ones', () {
      final costs = SubscriptionSummary.recurringCost([
        sub(id: 'trial', isTrial: true),
        sub(id: 'package', cycle: BillingCycleType.oneTime),
        sub(id: 'gone', status: SubscriptionStatus.cancelled),
        sub(id: 'usd', amount: 500, currency: CurrencyType.usd),
      ]);
      expect(costs.keys, [CurrencyType.usd]);
    });
  });

  test('upcoming lists active ones due soon, soonest first', () {
    final due = SubscriptionSummary.upcoming([
      sub(id: 'later', next: DateTime(2026, 3, 30)),
      sub(id: 'far', next: DateTime(2026, 6, 1)),
      sub(id: 'overdue', next: DateTime(2026, 3, 1)),
      sub(id: 'paused', status: SubscriptionStatus.paused),
      sub(id: 'soon'),
    ], now);
    expect(due.map((s) => s.id), ['overdue', 'soon', 'later']);
  });
}
