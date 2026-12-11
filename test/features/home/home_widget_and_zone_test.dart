import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/models/reminder.dart';
import 'package:money_man/models/todo.dart';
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
      todos: const [],
      reminders: const [],
      now: DateTime(2026, 3, 10),
      hideAmounts: true,
    );
    expect(text['spentLabel'], 'Spent in March');
    expect(text['spent'], '••••');
    expect(text['balance'], '••••');
    expect(text['upEmpty'], 'No subscriptions yet');
    expect(text['pctLabel'], 'Amounts hidden');
    expect(text['pct'], '0');
    expect(text['attention'], '0');
    expect(text.containsKey('up1_name'), isFalse);
  });

  test('the counts cover tasks still to do and reminders to come', () {
    final now = DateTime(2026, 3, 10, 9);
    Todo task(String id, DateTime on, {bool done = false}) => Todo(
      id: id,
      title: id,
      scheduledDate: on,
      isDone: done,
      createdAt: now,
      updatedAt: now,
    );
    Reminder reminder(String id, DateTime on) => Reminder(
      id: id,
      type: ReminderType.general,
      title: id,
      createdAt: now,
      dueDate: on,
    );

    final text = HomeWidgetService.snapshot(
      transactions: const [],
      subscriptions: const [],
      todos: [
        task('today', DateTime(2026, 3, 10)),
        task('overdue', DateTime(2026, 3, 8)),
        task('done', DateTime(2026, 3, 10), done: true),
        task('tomorrow', DateTime(2026, 3, 11)),
      ],
      reminders: [
        reminder('later today', DateTime(2026, 3, 10, 18)),
        reminder('next week', DateTime(2026, 3, 17)),
        reminder('long gone', DateTime(2026, 2, 1)),
      ],
      now: now,
      hideAmounts: true,
    );
    expect(text['tasks'], '2');
    expect(text['reminders'], '2');
    expect(text['attention'], '4');
  });

  test('the widgets are told which theme to wear', () {
    Map<String, String> snap({bool? dark}) => HomeWidgetService.snapshot(
      transactions: const [],
      subscriptions: const [],
      todos: const [],
      reminders: const [],
      now: DateTime(2026, 3, 10),
      hideAmounts: true,
      dark: dark ?? true,
    );
    expect(snap(dark: false)['dark'], '0');
    expect(snap(dark: true)['dark'], '1');
    // Hidden amounts show no ratio, in the ring or the bars.
    final hidden = snap();
    expect(hidden['pctText'], '••');
    expect(hidden['barIncome'], '0');
    expect(hidden['barSpent'], '0');
  });
}
