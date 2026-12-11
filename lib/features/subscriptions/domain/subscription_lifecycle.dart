import 'billing_cycle.dart';
import 'subscription.dart';

/// State changes of a subscription, kept free of storage and notifications.
class SubscriptionLifecycle {
  SubscriptionLifecycle._();

  /// A one-time package expires by itself once its date has passed. Recurring
  /// subscriptions are never changed without the user.
  static Subscription refresh(Subscription s, DateTime now) {
    if (s.isPackage &&
        s.status == SubscriptionStatus.active &&
        BillingCycle.daysBetween(now, s.nextRenewalDate) < 0) {
      return s.copyWith(status: SubscriptionStatus.expired, updatedAt: now);
    }
    return s;
  }

  /// The user confirms the charge happened: move to the next upcoming date.
  static Subscription markRenewed(Subscription s, DateTime now) {
    if (s.isPackage) return s;
    final dayAfter = DateTime(
      s.nextRenewalDate.year,
      s.nextRenewalDate.month,
      s.nextRenewalDate.day + 1,
    );
    final today = BillingCycle.dateOnly(now);
    final next = BillingCycle.renewalOnOrAfter(
      s.anchorDate,
      s.cycle,
      today.isAfter(dayAfter) ? today : dayAfter,
      customDays: s.customIntervalDays,
    );
    return s.copyWith(
      nextRenewalDate: next,
      isTrial: false,
      keptRenewalDate: null,
      snoozedUntil: null,
      updatedAt: now,
    );
  }

  static Subscription keepThisCycle(Subscription s, DateTime now) => s.copyWith(
    keptRenewalDate: s.nextRenewalDate,
    snoozedUntil: null,
    updatedAt: now,
  );

  static Subscription confirmCancelled(
    Subscription s,
    DateTime now, {
    required DateTime confirmedOn,
    String? evidenceNote,
  }) => s.copyWith(
    status: SubscriptionStatus.cancelled,
    cancellationConfirmedAt: confirmedOn,
    cancellationEvidenceNote: evidenceNote,
    keptRenewalDate: null,
    snoozedUntil: null,
    updatedAt: now,
  );

  static Subscription pause(Subscription s, DateTime now) => s.copyWith(
    status: SubscriptionStatus.paused,
    snoozedUntil: null,
    updatedAt: now,
  );

  /// Resumes a paused or cancelled subscription from the next upcoming date.
  static Subscription reactivate(Subscription s, DateTime now) {
    final today = BillingCycle.dateOnly(now);
    final next = BillingCycle.daysBetween(today, s.nextRenewalDate) >= 0
        ? s.nextRenewalDate
        : BillingCycle.renewalOnOrAfter(
            s.anchorDate,
            s.cycle,
            today,
            customDays: s.customIntervalDays,
          );
    return refresh(
      s.copyWith(
        status: SubscriptionStatus.active,
        nextRenewalDate: next,
        // A trial that has run out cannot be started again.
        isTrial:
            s.isTrial &&
            BillingCycle.daysBetween(today, s.nextRenewalDate) >= 0,
        cancellationConfirmedAt: null,
        cancellationEvidenceNote: null,
        updatedAt: now,
      ),
      now,
    );
  }
}
