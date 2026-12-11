import '../../../models/account.dart';
import 'billing_cycle.dart';
import 'subscription.dart';

enum Urgency { calm, soon, critical, good, inactive }

/// What a subscription's countdown says, always naming the date it refers to.
class Countdown {
  final String text;
  final Urgency urgency;
  const Countdown(this.text, this.urgency);

  static Countdown of(Subscription s, DateTime now) {
    switch (s.status) {
      case SubscriptionStatus.cancelled:
        return const Countdown('Cancelled', Urgency.good);
      case SubscriptionStatus.expired:
        return const Countdown('Expired', Urgency.inactive);
      case SubscriptionStatus.paused:
        return const Countdown('Tracking paused', Urgency.inactive);
      case SubscriptionStatus.active:
        break;
    }
    if (s.needsReview(now)) {
      return Countdown(
        s.isTrial ? 'Free trial ended' : 'Renewal date passed',
        Urgency.soon,
      );
    }
    if (s.isKeptThisCycle()) {
      return const Countdown('Keeping this cycle', Urgency.good);
    }

    final deadline = s.cancellationDeadline;
    final action = s.isPackage ? 'to renew' : 'to cancel';
    if (!deadline.isAfter(now)) {
      if (!s.isPackage) {
        return const Countdown('Cancel deadline passed', Urgency.critical);
      }
      final days = BillingCycle.daysBetween(now, s.nextRenewalDate);
      return Countdown(
        days <= 0 ? 'Expires today' : 'Expires in ${_days(days)}',
        Urgency.critical,
      );
    }

    final remaining = deadline.difference(now);
    final urgency = remaining <= const Duration(hours: 48)
        ? Urgency.critical
        : remaining <= const Duration(days: 7)
        ? Urgency.soon
        : Urgency.calm;
    // A trial counts down to the day it ends, which is what the user signed up
    // to; the deadline still decides how urgent it looks.
    if (s.isTrial) {
      final days = BillingCycle.daysBetween(now, s.nextRenewalDate);
      return Countdown(
        days <= 0 ? 'Free trial ends today' : '${_days(days)} left in free trial',
        urgency,
      );
    }
    if (remaining < const Duration(hours: 1)) {
      return Countdown('Under 1 hour $action', urgency);
    }
    if (remaining < const Duration(hours: 48)) {
      return Countdown('${remaining.inHours}h left $action', urgency);
    }
    return Countdown(
      '${_days(BillingCycle.daysBetween(now, deadline))} left $action',
      urgency,
    );
  }

  static String _days(int days) => days == 1 ? '1 day' : '$days days';
}

class SubscriptionSummary {
  SubscriptionSummary._();

  /// How far the current cycle (or package) has run, from 0 to 1.
  static double cycleProgress(Subscription s, DateTime now) {
    final end = s.nextRenewalDate;
    // A trial runs from the day it was started to the first charge.
    final start = s.isTrial ? s.purchaseDate : switch (s.cycle) {
      BillingCycleType.oneTime => s.purchaseDate,
      BillingCycleType.weekly => DateTime(end.year, end.month, end.day - 7),
      BillingCycleType.monthly => BillingCycle.addMonthsClamped(end, -1),
      BillingCycleType.yearly => BillingCycle.addMonthsClamped(end, -12),
      BillingCycleType.custom => DateTime(
        end.year,
        end.month,
        end.day - (s.customIntervalDays ?? 30),
      ),
    };
    final total = BillingCycle.daysBetween(start, end);
    if (total <= 0) return 1;
    return (BillingCycle.daysBetween(start, now) / total).clamp(0.0, 1.0);
  }

  static bool needsAttention(Subscription s, DateTime now) {
    if (s.status != SubscriptionStatus.active) return false;
    if (s.needsReview(now)) return true;
    if (s.isKeptThisCycle()) return false;
    return s.cancellationDeadline.difference(now) <= const Duration(days: 7);
  }

  /// What the active, paid subscriptions cost per month and per year, one entry
  /// per currency. Free trials are not charging yet, and packages do not renew.
  static Map<CurrencyType, ({int monthly, int yearly})> recurringCost(
    List<Subscription> subscriptions,
  ) {
    final yearly = <CurrencyType, double>{};
    for (final s in subscriptions) {
      if (s.status != SubscriptionStatus.active || s.isPackage || s.isTrial) {
        continue;
      }
      final amount = s.amountMinorUnits;
      if (amount == null) continue;
      final perYear = switch (s.cycle) {
        BillingCycleType.weekly => 365 / 7,
        BillingCycleType.monthly => 12,
        BillingCycleType.yearly => 1,
        BillingCycleType.custom => 365 / (s.customIntervalDays ?? 30),
        BillingCycleType.oneTime => 0,
      };
      yearly[s.currency] = (yearly[s.currency] ?? 0) + amount * perYear;
    }
    return {
      for (final entry in yearly.entries)
        entry.key: (
          monthly: (entry.value / 12).round(),
          yearly: entry.value.round(),
        ),
    };
  }

  /// Active subscriptions and packages that fall due within [days] days, and
  /// recurring ones still waiting for an answer, soonest first.
  static List<Subscription> upcoming(
    List<Subscription> subscriptions,
    DateTime now, {
    int days = 30,
  }) => subscriptions.where((s) {
    if (s.status != SubscriptionStatus.active) return false;
    final until = BillingCycle.daysBetween(now, s.nextRenewalDate);
    return until <= days && (until >= 0 || s.needsReview(now));
  }).toList()..sort((a, b) => a.nextRenewalDate.compareTo(b.nextRenewalDate));

  /// Charges expected from recurring subscriptions in the next [days] days,
  /// one total per currency. Different currencies are never added together.
  static Map<CurrencyType, int> upcomingExposure(
    List<Subscription> subscriptions,
    DateTime now, {
    int days = 30,
  }) {
    final totals = <CurrencyType, int>{};
    for (final s in subscriptions) {
      if (s.status != SubscriptionStatus.active || s.isPackage) continue;
      if (s.amountMinorUnits == null) continue;
      final until = BillingCycle.daysBetween(now, s.nextRenewalDate);
      if (until < 0 || until > days) continue;
      // Short cycles can renew more than once inside the window.
      var renewal = s.nextRenewalDate;
      while (BillingCycle.daysBetween(now, renewal) <= days) {
        totals[s.currency] = (totals[s.currency] ?? 0) + s.amountMinorUnits!;
        renewal = BillingCycle.renewalOnOrAfter(
          s.anchorDate,
          s.cycle,
          DateTime(renewal.year, renewal.month, renewal.day + 1),
          customDays: s.customIntervalDays,
        );
      }
    }
    return totals;
  }
}
