import 'package:intl/intl.dart';
import '../../../services/notification_navigation_handler.dart';
import '../../../services/notification_service.dart';
import '../domain/billing_cycle.dart';
import '../domain/reminder_planner.dart';
import '../domain/subscription.dart';

/// Keeps pending notifications in step with the planned alerts.
class SubscriptionReminderScheduler {
  SubscriptionReminderScheduler._();

  static Future<void> sync(List<Subscription> subscriptions) async {
    final now = DateTime.now();
    final planned = <int, (Subscription, PlannedAlert)>{
      for (final s in subscriptions)
        for (final alert in ReminderPlanner.plan(s, now))
          alert.notificationId: (s, alert),
    };

    // Only pending requests are cancelled here, so alerts the user has not yet
    // read stay in the notification shade.
    final pending = await NotificationService.getPendingNotifications();
    for (final request in pending) {
      if (request.id >= ReminderPlanner.idBase &&
          !planned.containsKey(request.id)) {
        await NotificationService.cancelReminderNotification(request.id);
      }
    }

    for (final (subscription, alert) in planned.values) {
      final (title, body) = message(subscription, alert);
      await NotificationService.scheduleSubscriptionNotification(
        notificationId: alert.notificationId,
        title: title,
        body: body,
        scheduledDate: alert.fireAt,
        payload: NotificationNavigationHandler.subscriptionPayload(
          subscription.id,
          alert.fireAt,
        ),
      );
    }
  }

  /// Removes both pending and already delivered alerts of one subscription.
  static Future<void> cancelAll(Subscription subscription) async {
    final start = ReminderPlanner.blockStart(subscription);
    for (var i = 0; i < ReminderPlanner.blockSize; i++) {
      await NotificationService.cancelReminderNotification(start + i);
    }
  }

  static (String, String) message(Subscription s, PlannedAlert alert) {
    final dates = DateFormat('d MMM yyyy');
    final renewal = dates.format(alert.renewalDate);
    final deadline = DateFormat(
      'd MMM, HH:mm',
    ).format(s.deadlineFor(alert.renewalDate));
    final price = s.formattedAmount == null ? '' : ' (${s.formattedAmount})';
    if (s.isPackage) {
      return (
        '${s.displayName} expires on $renewal',
        'Package$price. Renew or replace it by $deadline if you still need it.',
      );
    }
    // Only the first charge ends the trial; later alerts are ordinary renewals.
    if (s.isTrial &&
        BillingCycle.daysBetween(alert.renewalDate, s.nextRenewalDate) == 0) {
      return (
        '${s.displayName} free trial ends on $renewal',
        'Cancel by $deadline if you do not want to be charged$price.',
      );
    }
    return (
      '${s.displayName} renews on $renewal',
      'Cancel by $deadline if you do not want the next charge$price.',
    );
  }
}
