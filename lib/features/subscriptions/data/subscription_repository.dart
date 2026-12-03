import 'dart:developer' as developer;
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../../../models/account.dart';
import '../../../services/storage_service.dart';
import '../domain/money.dart';
import '../domain/subscription.dart';

/// Local persistence for subscriptions and their reminder defaults.
class SubscriptionRepository {
  SubscriptionRepository._();

  static const String boxName = StorageService.subscriptionsBoxName;
  static const String _keyDefaultOffsets = 'subscription_default_offsets';
  static const String _keyDeadlineHour = 'subscription_deadline_hour';
  static const String _keyDeadlineMinute = 'subscription_deadline_minute';

  static Future<void> init() async {
    await Hive.openBox(boxName);
  }

  static Box get _box => Hive.box(boxName);
  static Box get _settings => Hive.box(StorageService.settingsBoxName);

  static ValueListenable<Box> listenable() => _box.listenable();

  static List<Subscription> getAll() {
    final result = <Subscription>[];
    for (final json in _box.values) {
      try {
        result.add(Subscription.fromJson(Map<String, dynamic>.from(json)));
      } catch (e) {
        developer.log(
          'Skipping unreadable subscription: $e',
          name: 'SubscriptionRepository',
        );
      }
    }
    result.sort((a, b) => a.nextRenewalDate.compareTo(b.nextRenewalDate));
    return result;
  }

  static Subscription? get(String id) {
    final json = _box.get(id);
    if (json == null) return null;
    return Subscription.fromJson(Map<String, dynamic>.from(json));
  }

  static Future<void> save(Subscription subscription) async {
    await _box.put(subscription.id, subscription.toJson());
  }

  static Future<void> delete(String id) async {
    await _box.delete(id);
  }

  static int nextNotificationSlot() {
    var max = -1;
    for (final s in getAll()) {
      if (s.notificationSlot > max) max = s.notificationSlot;
    }
    return max + 1;
  }

  static CurrencyType defaultCurrency() =>
      Money.currencyFromCode(StorageService.getDefaultCurrencyCode());

  static Set<ReminderOffset> defaultOffsets() {
    final stored = (_settings.get(_keyDefaultOffsets) as List?)?.cast<String>();
    if (stored == null) return ReminderOffset.values.toSet();
    return ReminderOffset.values.where((o) => stored.contains(o.name)).toSet();
  }

  static Future<void> setDefaultOffsets(Set<ReminderOffset> offsets) async {
    await _settings.put(
      _keyDefaultOffsets,
      offsets.map((o) => o.name).toList(),
    );
  }

  static int defaultDeadlineHour() =>
      _settings.get(_keyDeadlineHour) as int? ?? 18;

  static int defaultDeadlineMinute() =>
      _settings.get(_keyDeadlineMinute) as int? ?? 0;

  static Future<void> setDefaultDeadlineTime(int hour, int minute) async {
    await _settings.put(_keyDeadlineHour, hour);
    await _settings.put(_keyDeadlineMinute, minute);
  }
}
