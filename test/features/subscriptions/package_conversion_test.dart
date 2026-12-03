import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
// Only needed to register the Android implementation in a host test.
// ignore: depend_on_referenced_packages
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:money_man/features/subscriptions/data/subscription_repository.dart';
import 'package:money_man/features/subscriptions/domain/billing_cycle.dart';
import 'package:money_man/features/subscriptions/domain/subscription.dart';
import 'package:money_man/features/subscriptions/services/subscription_service.dart';
import 'package:money_man/models/reminder.dart';
import 'package:money_man/services/storage_service.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Runs the real conversion and scheduling code against a temporary Hive store
/// and a recorded notification channel.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('dexterous.com/flutter/local_notifications');
  final pending = <int, Map>{};
  final cancelled = <int>[];
  late Directory directory;

  setUp(() async {
    pending.clear();
    cancelled.clear();
    tz_data.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Colombo'));
    FlutterLocalNotificationsPlatform.instance =
        AndroidFlutterLocalNotificationsPlugin();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          final args = call.arguments;
          switch (call.method) {
            case 'zonedSchedule':
              pending[(args as Map)['id'] as int] = args;
            case 'cancel':
              final id = (args is Map ? args['id'] : args) as int;
              cancelled.add(id);
              pending.remove(id);
            case 'pendingNotificationRequests':
              return [
                for (final p in pending.values)
                  {
                    'id': p['id'],
                    'title': p['title'],
                    'body': p['body'],
                    'payload': p['payload'],
                  },
              ];
          }
          return null;
        });
    directory = await Directory.systemTemp.createTemp('finzo_subs');
    Hive.init(directory.path);
    await Hive.openBox('reminders');
    await Hive.openBox(StorageService.settingsBoxName);
    await SubscriptionRepository.init();
  });

  tearDown(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  test('converts packages once and leaves other reminders alone', () async {
    final now = DateTime.now();
    final expiry = DateTime(now.year, now.month, now.day + 20);
    await StorageService.addReminder(
      Reminder(
        id: 'p1',
        type: ReminderType.package,
        title: 'Data pack',
        createdAt: now,
        expiryDate: expiry,
        notificationIdDayBefore: 10000,
      ),
    );
    await StorageService.addReminder(
      Reminder(
        id: 'g1',
        type: ReminderType.general,
        title: 'Pay bill',
        createdAt: now,
        dueDate: expiry,
      ),
    );
    await StorageService.addReminder(
      Reminder(
        id: 'p2',
        type: ReminderType.package,
        title: 'No expiry',
        createdAt: now,
      ),
    );

    await SubscriptionService.convertPackageReminders();
    await SubscriptionService.convertPackageReminders();

    final subscriptions = SubscriptionRepository.getAll();
    expect(subscriptions, hasLength(1));
    expect(subscriptions.single.displayName, 'Data pack');
    expect(subscriptions.single.status, SubscriptionStatus.active);
    expect(
      StorageService.getAllReminders().map((r) => r.id),
      unorderedEquals(['g1', 'p2']),
    );
    expect(cancelled, contains(10000));
    expect(pending, hasLength(4));
    expect(pending.values.first['payload'], startsWith('subscription|pkg_p1|'));
  });

  test('delete and cancel remove the pending alerts', () async {
    final now = DateTime.now();
    final renewal = DateTime(now.year, now.month, now.day + 20);
    final subscription = Subscription(
      id: 's1',
      displayName: 'Claude',
      currency: SubscriptionRepository.defaultCurrency(),
      purchaseDate: now,
      cycle: BillingCycleType.monthly,
      anchorDate: renewal,
      nextRenewalDate: renewal,
      createdAt: now,
      updatedAt: now,
    );

    await SubscriptionService.save(subscription);
    expect(pending, hasLength(8));

    await SubscriptionService.confirmCancelled(subscription, confirmedOn: now);
    expect(pending, isEmpty);

    await SubscriptionService.reactivate(SubscriptionRepository.get('s1')!);
    expect(pending, hasLength(8));

    await SubscriptionService.delete(SubscriptionRepository.get('s1')!);
    expect(pending, isEmpty);
    expect(SubscriptionRepository.getAll(), isEmpty);
  });
}
