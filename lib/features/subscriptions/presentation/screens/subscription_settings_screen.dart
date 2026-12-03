import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../services/notification_service.dart';
import '../../../../theme/app_theme.dart';
import '../../data/subscription_repository.dart';
import '../../domain/subscription.dart';
import '../../services/subscription_service.dart';
import '../widgets/subscription_widgets.dart';

class SubscriptionSettingsScreen extends StatefulWidget {
  const SubscriptionSettingsScreen({super.key});

  @override
  State<SubscriptionSettingsScreen> createState() =>
      _SubscriptionSettingsScreenState();
}

class _SubscriptionSettingsScreenState extends State<SubscriptionSettingsScreen>
    with WidgetsBindingObserver {
  bool? _notifications;
  bool? _exactAlarms;
  late Set<ReminderOffset> _offsets;
  late TimeOfDay _time;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _offsets = SubscriptionRepository.defaultOffsets();
    _time = TimeOfDay(
      hour: SubscriptionRepository.defaultDeadlineHour(),
      minute: SubscriptionRepository.defaultDeadlineMinute(),
    );
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    final notifications = await NotificationService.hasNotificationPermission();
    final exact = await NotificationService.hasExactAlarmPermission();
    if (!mounted) return;
    setState(() {
      _notifications = notifications;
      _exactAlarms = exact;
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null) return;
    setState(() => _time = picked);
    await SubscriptionRepository.setDefaultDeadlineTime(
      picked.hour,
      picked.minute,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: subscriptionAppBar('Reminder settings'),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            const SectionLabel('Defaults for new entries'),
            SubscriptionPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final offset in ReminderOffset.values)
                        PillChip(
                          label: offset.label,
                          selected: _offsets.contains(offset),
                          onTap: () {
                            setState(() {
                              _offsets.contains(offset)
                                  ? _offsets.remove(offset)
                                  : _offsets.add(offset);
                            });
                            SubscriptionRepository.setDefaultOffsets(_offsets);
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  InkWell(
                    onTap: _pickTime,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.access_time_rounded,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Deadline time',
                              style: subscriptionText(14),
                            ),
                          ),
                          Text(
                            formatClock(_time.hour, _time.minute),
                            style: subscriptionText(
                              14,
                              weight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SectionLabel('Delivery'),
            SubscriptionPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _permission('Notifications', _notifications, () async {
                    final granted =
                        await NotificationService.requestNotificationPermission();
                    if (!granted) await openAppSettings();
                  }),
                  _permission('Exact alarms', _exactAlarms, () async {
                    await NotificationService.requestExactAlarmPermission();
                  }),
                  const SizedBox(height: 8),
                  PrimaryButton(
                    label: 'Send a test notification',
                    icon: Icons.notifications_active_rounded,
                    onPressed:
                        NotificationService.showSubscriptionTestNotification,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                'Reminders are best effort. Battery saving, phone maker '
                'restrictions, force-stopping the app or denied permissions can '
                'delay or block them. Without exact alarms they may arrive late.',
                style: subscriptionText(12, color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _permission(
    String label,
    bool? allowed,
    Future<void> Function() request,
  ) {
    final color = allowed == true
        ? const Color(0xFF22C55E)
        : AppColors.warning;
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(
        children: [
          Icon(
            allowed == true
                ? Icons.check_circle_rounded
                : Icons.error_outline_rounded,
            color: allowed == null ? AppColors.textMuted : color,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: subscriptionText(14)),
                Text(
                  allowed == null
                      ? 'Checking…'
                      : (allowed ? 'Allowed' : 'Not allowed'),
                  style: subscriptionText(12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          if (allowed == false)
            TextButton(
              onPressed: () async {
                await request();
                await _checkPermissions();
                await SubscriptionService.refresh();
              },
              child: const Text('Allow'),
            ),
        ],
      ),
    );
  }
}
