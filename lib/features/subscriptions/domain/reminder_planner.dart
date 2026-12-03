import 'billing_cycle.dart';
import 'subscription.dart';

/// One notification that should be pending.
class PlannedAlert {
  final int notificationId;
  final DateTime fireAt;
  final DateTime renewalDate;

  /// Null for a snoozed alert.
  final ReminderOffset? offset;

  const PlannedAlert({
    required this.notificationId,
    required this.fireAt,
    required this.renewalDate,
    this.offset,
  });
}

/// Works out which alerts a subscription needs. Alerts are one-shot and cover
/// the next [cyclesAhead] cycles; the plan is topped up whenever the app opens.
class ReminderPlanner {
  ReminderPlanner._();

  /// Subscription notification ids start here, far above reminder ids.
  static const int idBase = 1000000;
  static const int blockSize = 10;
  static const int cyclesAhead = 2;
  static const int _snoozeIndex = 8;

  static int blockStart(Subscription s) =>
      idBase + s.notificationSlot * blockSize;

  static List<PlannedAlert> plan(Subscription s, DateTime now) {
    if (s.status != SubscriptionStatus.active || !s.remindersEnabled) {
      return const [];
    }
    final alerts = <PlannedAlert>[];
    final today = BillingCycle.dateOnly(now);
    var renewal = BillingCycle.daysBetween(today, s.nextRenewalDate) >= 0
        ? BillingCycle.dateOnly(s.nextRenewalDate)
        : BillingCycle.renewalOnOrAfter(
            s.anchorDate,
            s.cycle,
            today,
            customDays: s.customIntervalDays,
          );

    var planned = 0;
    for (var step = 0; step < 6 && planned < cyclesAhead; step++) {
      final kept =
          s.keptRenewalDate != null &&
          BillingCycle.daysBetween(s.keptRenewalDate!, renewal) == 0;
      if (!kept) {
        final deadline = s.deadlineFor(renewal);
        final cycleAlerts = [
          for (final offset in ReminderOffset.values)
            if (s.offsets.contains(offset) && offset.before(deadline).isAfter(now))
              PlannedAlert(
                notificationId:
                    blockStart(s) +
                    planned * ReminderOffset.values.length +
                    offset.index,
                fireAt: offset.before(deadline),
                renewalDate: renewal,
                offset: offset,
              ),
        ];
        if (cycleAlerts.isNotEmpty) {
          alerts.addAll(cycleAlerts);
          planned++;
        }
      }
      if (s.isPackage) break;
      renewal = BillingCycle.renewalOnOrAfter(
        s.anchorDate,
        s.cycle,
        DateTime(renewal.year, renewal.month, renewal.day + 1),
        customDays: s.customIntervalDays,
      );
    }

    if (s.snoozedUntil != null && s.snoozedUntil!.isAfter(now)) {
      alerts.add(
        PlannedAlert(
          notificationId: blockStart(s) + _snoozeIndex,
          fireAt: s.snoozedUntil!,
          renewalDate: s.nextRenewalDate,
        ),
      );
    }
    return alerts;
  }
}
