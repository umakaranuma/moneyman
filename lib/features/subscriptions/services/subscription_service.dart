import 'dart:developer' as developer;
import '../../../services/reminder_service.dart';
import '../data/provider_catalog.dart';
import '../data/subscription_repository.dart';
import '../domain/package_converter.dart';
import '../domain/subscription.dart';
import '../domain/subscription_lifecycle.dart';
import 'subscription_reminder_scheduler.dart';

/// User actions on subscriptions: storage plus the matching alerts.
class SubscriptionService {
  SubscriptionService._();

  static Future<void> _queue = Future.value();

  static Future<void> init() async {
    await SubscriptionRepository.init();
    await ProviderCatalog.load();
    await convertPackageReminders();
  }

  /// Expires finished packages and rebuilds pending alerts. Calls are queued so
  /// that two runs never work on the notification list at the same time.
  static Future<void> refresh() {
    return _queue = _queue.then((_) async {
      try {
        final now = DateTime.now();
        for (final s in SubscriptionRepository.getAll()) {
          final updated = SubscriptionLifecycle.refresh(s, now);
          if (!identical(updated, s)) await SubscriptionRepository.save(updated);
        }
        await SubscriptionReminderScheduler.sync(
          SubscriptionRepository.getAll(),
        );
      } catch (e) {
        developer.log('Reminder refresh failed: $e', name: 'Subscriptions');
      }
    });
  }

  /// Moves old package reminders into Subscriptions. Safe to run repeatedly.
  static Future<void> convertPackageReminders() async {
    final packages = ReminderService.getAllReminders()
        .where(PackageConverter.canConvert)
        .toList();
    if (packages.isEmpty) return;

    for (final reminder in packages) {
      try {
        if (SubscriptionRepository.get(PackageConverter.idFor(reminder)) ==
            null) {
          await SubscriptionRepository.save(
            PackageConverter.convert(
              reminder,
              currency: SubscriptionRepository.defaultCurrency(),
              notificationSlot: SubscriptionRepository.nextNotificationSlot(),
              now: DateTime.now(),
              deadlineHour: SubscriptionRepository.defaultDeadlineHour(),
              deadlineMinute: SubscriptionRepository.defaultDeadlineMinute(),
              offsets: SubscriptionRepository.defaultOffsets(),
            ),
          );
        }
        // New alerts first, so the old one is only removed afterwards.
        await refresh();
        await ReminderService.deleteReminder(reminder.id);
      } catch (e) {
        developer.log(
          'Could not convert package reminder ${reminder.id}: $e',
          name: 'Subscriptions',
        );
      }
    }
  }

  static Future<void> save(Subscription subscription) async {
    await SubscriptionRepository.save(subscription);
    await refresh();
  }

  static Future<void> delete(Subscription subscription) async {
    await SubscriptionReminderScheduler.cancelAll(subscription);
    await SubscriptionRepository.delete(subscription.id);
    await refresh();
  }

  static Future<void> markRenewed(Subscription s) =>
      _replace(s, SubscriptionLifecycle.markRenewed(s, DateTime.now()));

  static Future<void> keepThisCycle(Subscription s) =>
      _replace(s, SubscriptionLifecycle.keepThisCycle(s, DateTime.now()));

  static Future<void> confirmCancelled(
    Subscription s, {
    required DateTime confirmedOn,
    String? evidenceNote,
  }) => _replace(
    s,
    SubscriptionLifecycle.confirmCancelled(
      s,
      DateTime.now(),
      confirmedOn: confirmedOn,
      evidenceNote: evidenceNote,
    ),
  );

  static Future<void> pause(Subscription s) =>
      _replace(s, SubscriptionLifecycle.pause(s, DateTime.now()));

  static Future<void> reactivate(Subscription s) =>
      _replace(s, SubscriptionLifecycle.reactivate(s, DateTime.now()));

  static Future<void> snooze(Subscription s, DateTime until) => save(
    s.copyWith(snoozedUntil: until, updatedAt: DateTime.now()),
  );

  /// Clears the old alerts of [before], then stores [after] and reschedules.
  static Future<void> _replace(Subscription before, Subscription after) async {
    await SubscriptionReminderScheduler.cancelAll(before);
    await save(after);
  }
}
