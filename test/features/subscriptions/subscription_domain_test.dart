import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/subscriptions/data/provider_catalog.dart';
import 'package:money_man/features/subscriptions/domain/billing_cycle.dart';
import 'package:money_man/features/subscriptions/domain/money.dart';
import 'package:money_man/features/subscriptions/domain/package_converter.dart';
import 'package:money_man/features/subscriptions/domain/reminder_planner.dart';
import 'package:money_man/features/subscriptions/domain/subscription.dart';
import 'package:money_man/features/subscriptions/domain/subscription_lifecycle.dart';
import 'package:money_man/features/subscriptions/domain/urgency.dart';
import 'package:money_man/models/account.dart';
import 'package:money_man/models/reminder.dart';
import 'package:money_man/services/notification_navigation_handler.dart';

Subscription sub({
  required DateTime renewal,
  DateTime? anchor,
  BillingCycleType cycle = BillingCycleType.monthly,
  SubscriptionStatus status = SubscriptionStatus.active,
  CurrencyType currency = CurrencyType.usd,
  int? amount = 2000,
  int leadDays = 0,
  int slot = 0,
}) => Subscription(
  id: 'a',
  displayName: 'Claude',
  amountMinorUnits: amount,
  currency: currency,
  purchaseDate: DateTime(2026, 1, 1),
  cycle: cycle,
  anchorDate: anchor ?? renewal,
  nextRenewalDate: renewal,
  deadlineLeadDays: leadDays,
  status: status,
  notificationSlot: slot,
  createdAt: DateTime(2026, 1, 1),
  updatedAt: DateTime(2026, 1, 1),
);

void main() {
  group('BillingCycle', () {
    test('month ends clamp without drifting', () {
      final anchor = DateTime(2027, 1, 31);
      DateTime nth(int n) =>
          BillingCycle.nthRenewal(anchor, BillingCycleType.monthly, n);
      expect(nth(1), DateTime(2027, 2, 28));
      expect(nth(2), DateTime(2027, 3, 31));
      expect(nth(3), DateTime(2027, 4, 30));
      expect(nth(12), DateTime(2028, 1, 31));
      expect(nth(13), DateTime(2028, 2, 29));
    });

    test('yearly renewal from a leap day', () {
      final anchor = DateTime(2028, 2, 29);
      DateTime nth(int n) =>
          BillingCycle.nthRenewal(anchor, BillingCycleType.yearly, n);
      expect(nth(1), DateTime(2029, 2, 28));
      expect(nth(4), DateTime(2032, 2, 29));
    });

    test('weekly and custom cycles', () {
      final anchor = DateTime(2026, 12, 28);
      expect(
        BillingCycle.nthRenewal(anchor, BillingCycleType.weekly, 1),
        DateTime(2027, 1, 4),
      );
      expect(
        BillingCycle.nthRenewal(
          anchor,
          BillingCycleType.custom,
          2,
          customDays: 10,
        ),
        DateTime(2027, 1, 17),
      );
    });

    test('suggestion is the next upcoming renewal after purchase', () {
      expect(
        BillingCycle.suggestNextRenewal(
          DateTime(2026, 12, 3),
          BillingCycleType.monthly,
          DateTime(2026, 12, 3),
        ),
        DateTime(2027, 1, 3),
      );
      expect(
        BillingCycle.suggestNextRenewal(
          DateTime(2026, 8, 31),
          BillingCycleType.monthly,
          DateTime(2026, 12, 3),
        ),
        DateTime(2026, 12, 31),
      );
    });
  });

  group('Money', () {
    test('parses and formats without losing precision', () {
      expect(Money.parse('1,234.5', CurrencyType.usd), 123450);
      expect(Money.parse('0.07', CurrencyType.usd), 7);
      expect(Money.parse('500', CurrencyType.jpy), 500);
      expect(Money.parse('5.5', CurrencyType.jpy), isNull);
      expect(Money.parse('1.234', CurrencyType.usd), isNull);
      expect(Money.parse('-3', CurrencyType.usd), isNull);
      expect(Money.format(123450, CurrencyType.lkr), 'LKR 1,234.50');
    });
  });

  group('ReminderPlanner', () {
    final now = DateTime(2026, 12, 3, 10);

    test('plans four alerts for each of the next two cycles', () {
      final alerts = ReminderPlanner.plan(
        sub(renewal: DateTime(2026, 12, 20)),
        now,
      );
      expect(alerts, hasLength(8));
      expect(alerts.first.fireAt, DateTime(2026, 12, 13, 18));
      expect(alerts[3].fireAt, DateTime(2026, 12, 20, 12));
      expect(alerts.last.renewalDate, DateTime(2027, 1, 20));
      expect(alerts.map((a) => a.notificationId).toSet(), hasLength(8));
    });

    test('counts back from the cancellation deadline', () {
      final alerts = ReminderPlanner.plan(
        sub(renewal: DateTime(2026, 12, 20), leadDays: 3),
        now,
      );
      expect(alerts.first.fireAt, DateTime(2026, 12, 10, 18));
    });

    test('skips times already past and keeps ids inside the block', () {
      final alerts = ReminderPlanner.plan(
        sub(renewal: DateTime(2026, 12, 4), slot: 3),
        now,
      );
      expect(alerts.every((a) => a.fireAt.isAfter(now)), isTrue);
      final start = ReminderPlanner.idBase + 3 * ReminderPlanner.blockSize;
      expect(
        alerts.every(
          (a) =>
              a.notificationId >= start &&
              a.notificationId < start + ReminderPlanner.blockSize,
        ),
        isTrue,
      );
    });

    test('kept cycle gets no alerts', () {
      final s = SubscriptionLifecycle.keepThisCycle(
        sub(renewal: DateTime(2026, 12, 20)),
        now,
      );
      final renewals = ReminderPlanner.plan(
        s,
        now,
      ).map((a) => a.renewalDate).toSet();
      expect(renewals, {DateTime(2027, 1, 20), DateTime(2027, 2, 20)});
    });

    test('package is planned once; cancelled and paused not at all', () {
      expect(
        ReminderPlanner.plan(
          sub(renewal: DateTime(2026, 12, 20), cycle: BillingCycleType.oneTime),
          now,
        ),
        hasLength(4),
      );
      for (final status in [
        SubscriptionStatus.cancelled,
        SubscriptionStatus.paused,
        SubscriptionStatus.expired,
      ]) {
        expect(
          ReminderPlanner.plan(
            sub(renewal: DateTime(2026, 12, 20), status: status),
            now,
          ),
          isEmpty,
        );
      }
    });

    test('snooze adds one alert', () {
      final s = sub(
        renewal: DateTime(2026, 12, 20),
      ).copyWith(snoozedUntil: DateTime(2026, 12, 3, 13));
      expect(ReminderPlanner.plan(s, now), hasLength(9));
    });
  });

  group('Lifecycle', () {
    final now = DateTime(2026, 12, 3, 10);

    test('only packages expire by themselves', () {
      final past = DateTime(2026, 12, 1);
      expect(
        SubscriptionLifecycle.refresh(
          sub(renewal: past, cycle: BillingCycleType.oneTime),
          now,
        ).status,
        SubscriptionStatus.expired,
      );
      final recurring = SubscriptionLifecycle.refresh(sub(renewal: past), now);
      expect(recurring.status, SubscriptionStatus.active);
      expect(recurring.needsReview(now), isTrue);
    });

    test('renewed moves forward from the anchor', () {
      final s = SubscriptionLifecycle.markRenewed(
        sub(renewal: DateTime(2026, 11, 30), anchor: DateTime(2026, 8, 31)),
        now,
      );
      expect(s.nextRenewalDate, DateTime(2026, 12, 31));
    });

    test('cancel then subscribe again', () {
      final cancelled = SubscriptionLifecycle.confirmCancelled(
        sub(renewal: DateTime(2026, 10, 15)),
        now,
        confirmedOn: now,
        evidenceNote: 'email',
      );
      expect(cancelled.status, SubscriptionStatus.cancelled);
      final again = SubscriptionLifecycle.reactivate(cancelled, now);
      expect(again.status, SubscriptionStatus.active);
      expect(again.nextRenewalDate, DateTime(2026, 12, 15));
      expect(again.cancellationConfirmedAt, isNull);
    });
  });

  group('Summary', () {
    final now = DateTime(2026, 12, 3, 10);

    test('keeps currencies apart', () {
      final totals = SubscriptionSummary.upcomingExposure([
        sub(renewal: DateTime(2026, 12, 20)),
        sub(renewal: DateTime(2026, 12, 21), currency: CurrencyType.lkr),
        sub(renewal: DateTime(2027, 3, 1)),
        sub(
          renewal: DateTime(2026, 12, 10),
          status: SubscriptionStatus.cancelled,
        ),
      ], now);
      expect(totals, {CurrencyType.usd: 2000, CurrencyType.lkr: 2000});
    });

    test('weekly plans count every charge in the window', () {
      final totals = SubscriptionSummary.upcomingExposure([
        sub(renewal: DateTime(2026, 12, 4), cycle: BillingCycleType.weekly),
      ], now);
      expect(totals[CurrencyType.usd], 2000 * 5);
    });

    test('countdown names the action', () {
      expect(
        Countdown.of(sub(renewal: DateTime(2026, 12, 20)), now).text,
        '17 days left to cancel',
      );
      expect(
        Countdown.of(sub(renewal: DateTime(2026, 12, 4)), now).urgency,
        Urgency.critical,
      );
    });
  });

  group('Persistence and conversion', () {
    final now = DateTime(2026, 12, 3, 10);

    test('json round trip', () {
      final s = sub(
        renewal: DateTime(2026, 12, 20),
        amount: null,
      ).copyWith(notes: 'n', snoozedUntil: now);
      expect(Subscription.fromJson(s.toJson()).toJson(), s.toJson());
    });

    Reminder package(DateTime expiry) => Reminder(
      id: '42',
      type: ReminderType.package,
      title: 'Data pack',
      label: 'Phone',
      note: '40 GB',
      createdAt: DateTime(2026, 11, 1),
      activationDate: DateTime(2026, 11, 5),
      expiryDate: expiry,
    );

    test('package reminder becomes a one-time subscription', () {
      final s = PackageConverter.convert(
        package(DateTime(2026, 12, 30)),
        currency: CurrencyType.lkr,
        notificationSlot: 1,
        now: now,
      );
      expect(s.id, 'pkg_42');
      expect(s.isPackage, isTrue);
      expect(s.purchaseDate, DateTime(2026, 11, 5));
      expect(s.nextRenewalDate, DateTime(2026, 12, 30));
      expect(s.amountMinorUnits, isNull);
      expect(s.notes, 'Phone\n40 GB');
      expect(s.status, SubscriptionStatus.active);
    });

    test('past package is converted as expired', () {
      final s = PackageConverter.convert(
        package(DateTime(2026, 11, 30)),
        currency: CurrencyType.lkr,
        notificationSlot: 1,
        now: now,
      );
      expect(s.status, SubscriptionStatus.expired);
    });

    test('bundled provider list parses and links are https', () {
      final providers = ProviderCatalog.parse(
        File(ProviderCatalog.assetPath).readAsStringSync(),
      );
      expect(providers, isNotEmpty);
      expect(providers.map((p) => p.id).toSet(), hasLength(providers.length));
      for (final p in providers) {
        if (p.billingUrl != null) expect(p.billingUrl, startsWith('https://'));
      }
    });

    test('subscription taps are not mistaken for reminders', () {
      final payload = NotificationNavigationHandler.subscriptionPayload(
        'pkg_42',
        now,
      );
      expect(
        NotificationNavigationHandler.routeFromNotification(1000001, payload),
        'subscription|pkg_42',
      );
      expect(
        NotificationNavigationHandler.routeFromNotification(10001, null),
        'reminders|10001',
      );
    });
  });
}
