import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';

import '../features/backup/data/backup_service.dart';
import '../features/backup/services/backup_documents.dart';
import '../features/subscriptions/services/subscription_service.dart';
import '../services/notification_service.dart';
import '../services/reminder_service.dart';
import '../services/storage_service.dart';
import '../services/theme_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  static final _dateFormat = DateFormat('d MMM yyyy, HH:mm');

  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on BackupException catch (e) {
      _say(e.message);
    } catch (_) {
      _say('That did not work. Your data has not changed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _create() => _run(() async {
    final now = DateTime.now();
    final bytes = await BackupService.create(now: now);
    final name = 'finzo-backup-${DateFormat('yyyy-MM-dd').format(now)}.json';
    if (!await BackupDocuments.save(name, bytes)) return;
    await StorageService.setLastBackupAt(now);
    _say('Backup saved.');
  });

  Future<void> _restore() => _run(() async {
    final bytes = await BackupDocuments.open();
    if (bytes == null) return;
    final backup = BackupService.read(bytes);
    if (!mounted || !await _confirm(backup)) return;

    await BackupService.restore(
      backup,
      documents: await getApplicationDocumentsDirectory(),
    );
    ThemeService().reload();
    await _reschedule();
    _say('Your data has been restored.');
  });

  /// The old notifications belong to the replaced records.
  Future<void> _reschedule() async {
    try {
      await NotificationService.cancelEverything();
      await NotificationService.scheduleDefaultNotifications();
      await ReminderService.rescheduleAll();
      await SubscriptionService.convertPackageReminders();
      await SubscriptionService.refresh();
    } catch (_) {
      // The records are back; alerts are rebuilt the next time the app opens.
    }
  }

  Future<bool> _confirm(Backup backup) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: const Text('Replace the data on this phone?'),
        content: Text(
          'Backup from ${_dateFormat.format(backup.createdAt)}:\n\n'
          '• ${backup.count('transactions')} transactions\n'
          '• ${backup.count('subscriptions')} subscriptions\n'
          '• ${backup.count('notes')} notes\n'
          '• ${backup.count('todos')} todos\n'
          '• ${backup.count('reminders')} reminders\n\n'
          'Everything recorded in Finzo now will be replaced. This cannot be '
          'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final last = StorageService.getLastBackupAt();
    final body = AppFonts.body(
      fontSize: 13,
      color: AppColors.textSecondary,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Backup & restore')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  last == null
                      ? 'No backup yet'
                      : 'Last backup: ${_dateFormat.format(last)}',
                  style: AppFonts.body(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your records are kept on this phone. A backup is one file '
                  'you save wherever you like, such as your own cloud drive, '
                  'and restore on this or another phone.',
                  style: body,
                ),
                const SizedBox(height: 8),
                Text(
                  'The file is not encrypted, so keep it somewhere private. '
                  'Your app passcode and bank SMS permission are not included.',
                  style: body,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (!BackupDocuments.isSupported)
            Text('Backup is available on Android.', style: body)
          else ...[
            FilledButton.icon(
              onPressed: _busy ? null : _create,
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('Create backup'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : _restore,
              icon: const Icon(Icons.restore_rounded),
              label: const Text('Restore from a file'),
            ),
          ],
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }
}
