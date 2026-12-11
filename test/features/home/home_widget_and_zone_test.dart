import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/services/home_widget_service.dart';
import 'package:money_man/services/notification_service.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

void main() {
  setUpAll(tz_data.initializeTimeZones);

  test('uses the phone zone, or one with the same offset', () {
    const india = Duration(hours: 5, minutes: 30);
    expect(
      NotificationService.resolveLocation('Europe/London', Duration.zero).name,
      'Europe/London',
    );
    expect(
      NotificationService.resolveLocation(null, india).name,
      'Asia/Colombo',
    );
    final other = NotificationService.resolveLocation(
      'Not/AZone',
      const Duration(hours: 9),
    );
    expect(
      other.currentTimeZone.offset,
      const Duration(hours: 9).inMilliseconds,
    );
  });

  test('the widget says so when nothing is due', () {
    final text = HomeWidgetService.snapshot(
      transactions: const [],
      subscriptions: const [],
      now: DateTime(2026, 3, 10),
      hideAmounts: true,
    );
    expect(text['title'], 'Spent in March');
    expect(text['spent'], '••••');
    expect(text['upcoming'], 'Nothing due in the next 30 days');
  });
}
