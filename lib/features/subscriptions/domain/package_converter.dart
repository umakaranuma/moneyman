import '../../../models/account.dart';
import '../../../models/reminder.dart';
import 'billing_cycle.dart';
import 'subscription.dart';
import 'subscription_lifecycle.dart';

/// Turns an old package reminder into a one-time package subscription.
class PackageConverter {
  PackageConverter._();

  static String idFor(Reminder reminder) => 'pkg_${reminder.id}';

  static bool canConvert(Reminder reminder) =>
      reminder.type == ReminderType.package && reminder.expiryDate != null;

  static Subscription convert(
    Reminder reminder, {
    required CurrencyType currency,
    required int notificationSlot,
    required DateTime now,
    int deadlineHour = 18,
    int deadlineMinute = 0,
    Set<ReminderOffset>? offsets,
  }) {
    final expiry = BillingCycle.dateOnly(reminder.expiryDate!);
    final purchase = BillingCycle.dateOnly(
      reminder.activationDate ?? reminder.createdAt,
    );
    final notes = [
      reminder.label?.trim(),
      reminder.note?.trim(),
    ].whereType<String>().where((t) => t.isNotEmpty).join('\n');

    final subscription = Subscription(
      id: idFor(reminder),
      displayName: reminder.title,
      currency: currency,
      purchaseDate: purchase,
      cycle: BillingCycleType.oneTime,
      anchorDate: expiry,
      nextRenewalDate: expiry,
      deadlineHour: deadlineHour,
      deadlineMinute: deadlineMinute,
      offsets: offsets ?? ReminderOffset.values.toSet(),
      notes: notes.isEmpty ? null : notes,
      notificationSlot: notificationSlot,
      createdAt: reminder.createdAt,
      updatedAt: now,
    );
    return SubscriptionLifecycle.refresh(subscription, now);
  }
}
