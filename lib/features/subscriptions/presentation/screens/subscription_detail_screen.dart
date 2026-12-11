import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/router/app_router.dart';
import '../../../../theme/app_theme.dart';
import '../../data/provider_catalog.dart';
import '../../data/subscription_repository.dart';
import '../../domain/billing_cycle.dart';
import '../../domain/subscription.dart';
import '../../domain/urgency.dart';
import '../../services/subscription_service.dart';
import '../bottom_sheets/cancel_confirmation_sheet.dart';
import '../widgets/subscription_widgets.dart';

class SubscriptionDetailScreen extends StatelessWidget {
  final String subscriptionId;

  const SubscriptionDetailScreen({super.key, required this.subscriptionId});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Box>(
      valueListenable: SubscriptionRepository.listenable(),
      builder: (context, _, _) {
        final s = SubscriptionRepository.get(subscriptionId);
        if (s == null) {
          return Scaffold(
            backgroundColor: AppColors.background,
            appBar: subscriptionAppBar('Not found'),
            body: Center(
              child: Text(
                'This entry was removed.',
                style: subscriptionText(14, color: AppColors.textMuted),
              ),
            ),
          );
        }
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: subscriptionAppBar(
            s.isPackage ? 'Package' : 'Subscription',
            actions: [
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_rounded),
                onPressed: () => context.goToSubscriptionForm(id: s.id),
              ),
              IconButton(
                tooltip: 'Delete',
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => _delete(context, s),
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              children: [
                _hero(s),
                if (s.needsReview(DateTime.now())) _reviewPrompt(context, s),
                ..._actions(context, s),
                const SectionLabel('Details'),
                _facts(s),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _hero(Subscription s) {
    return SubscriptionPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          ProviderAvatar(name: s.displayName, isPackage: s.isPackage, size: 68),
          const SizedBox(height: 12),
          Text(
            s.displayName,
            textAlign: TextAlign.center,
            style: subscriptionText(20, weight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            s.formattedAmount ?? 'No price added',
            textAlign: TextAlign.center,
            style: subscriptionText(
              s.formattedAmount == null ? 15 : 28,
              weight: FontWeight.w800,
              color: s.formattedAmount == null
                  ? AppColors.textMuted
                  : AppColors.textPrimary,
            ),
          ),
          Text(
            cycleSuffix(s),
            style: subscriptionText(12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 12),
          CountdownBadge(countdown: Countdown.of(s, DateTime.now())),
          if (s.status == SubscriptionStatus.active) ...[
            const SizedBox(height: 18),
            CycleProgressBar(subscription: s),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  s.isPackage
                      ? 'Package used'
                      : (s.isTrial ? 'Free trial used' : 'Current cycle'),
                  style: subscriptionText(11, color: AppColors.textMuted),
                ),
                Text(
                  '${dueVerb(s)} '
                  '${subscriptionDateFormat.format(s.nextRenewalDate)}',
                  style: subscriptionText(11, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _reviewPrompt(BuildContext context, Subscription s) =>
      SubscriptionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              s.isTrial
                  ? 'The free trial has ended. What happened?'
                  : 'The renewal date has passed. What happened?',
              style: subscriptionText(14, weight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            PrimaryButton(
              label: s.isTrial ? 'I am paying for it now' : 'It renewed',
              icon: Icons.autorenew_rounded,
              onPressed: () => SubscriptionService.markRenewed(s),
            ),
          ],
        ),
      );

  List<Widget> _actions(BuildContext context, Subscription s) {
    Widget primary(String label, IconData icon, VoidCallback onPressed) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PrimaryButton(label: label, icon: icon, onPressed: onPressed),
        );

    switch (s.status) {
      case SubscriptionStatus.cancelled:
        return [
          primary(
            'Subscribed again',
            Icons.restart_alt_rounded,
            () => SubscriptionService.reactivate(s),
          ),
          if (s.billingUrl != null) _billingPanel(context, s),
        ];
      case SubscriptionStatus.paused:
        return [
          primary(
            'Resume tracking',
            Icons.play_arrow_rounded,
            () => SubscriptionService.reactivate(s),
          ),
        ];
      case SubscriptionStatus.expired:
        return [
          primary(
            'Renew package',
            Icons.restart_alt_rounded,
            () => context.goToSubscriptionForm(id: s.id),
          ),
        ];
      case SubscriptionStatus.active:
        final canKeep =
            !s.isPackage &&
            !s.needsReview(DateTime.now()) &&
            !s.isKeptThisCycle();
        return [
          if (s.isPackage)
            primary(
              'Renewed: set new date',
              Icons.event_repeat_rounded,
              () => context.goToSubscriptionForm(id: s.id),
            ),
          if (!s.isPackage || s.billingUrl != null) _billingPanel(context, s),
          if (!s.isPackage)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppSizes.button),
                  foregroundColor: AppColors.expense,
                  side: BorderSide(color: AppColors.expense),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.button),
                  ),
                ),
                onPressed: () => _confirmCancelled(context, s),
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('I have cancelled auto-renewal'),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                if (canKeep)
                  _quickAction(Icons.check_rounded, 'Keep cycle', () async {
                    await SubscriptionService.keepThisCycle(s);
                    if (context.mounted) {
                      _message(context, 'No more reminders until next cycle');
                    }
                  }),
                if (s.remindersEnabled)
                  _quickAction(
                    Icons.snooze_rounded,
                    'Snooze',
                    () => _snooze(context, s),
                  ),
                _quickAction(
                  Icons.pause_rounded,
                  'Pause',
                  () => SubscriptionService.pause(s),
                ),
              ],
            ),
          ),
        ];
    }
  }

  Widget _quickAction(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(kControlRadius),
          child: InkWell(
            borderRadius: BorderRadius.circular(kControlRadius),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              child: Column(
                children: [
                  Icon(icon, color: AppColors.primary),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: subscriptionText(12, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _billingPanel(BuildContext context, Subscription s) {
    final provider = ProviderCatalog.byId(s.providerId);
    return SubscriptionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Manage this plan',
            style: subscriptionText(14, weight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            provider?.guidance ??
                'Sign in to your provider and open the billing or plan page.',
            style: subscriptionText(12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          if (s.billingUrl == null)
            TextButton.icon(
              onPressed: () => context.goToSubscriptionForm(id: s.id),
              icon: const Icon(Icons.add_link_rounded),
              label: const Text('Add a billing page link'),
            )
          else
            PrimaryButton(
              label: 'Open billing page',
              icon: Icons.open_in_new_rounded,
              onPressed: () => _openBilling(context, s.billingUrl!),
            ),
        ],
      ),
    );
  }

  Widget _facts(Subscription s) {
    final deadline = s.cancellationDeadline;
    final reminders = !s.remindersEnabled || s.offsets.isEmpty
        ? 'Off'
        : ReminderOffset.values
              .where(s.offsets.contains)
              .map((o) => o.label.replaceAll(' before', ''))
              .join(', ');
    return SubscriptionPanel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        children: [
          _fact(
            Icons.play_circle_outline_rounded,
            s.isPackage ? 'Activated' : 'Started',
            subscriptionDateFormat.format(s.purchaseDate),
          ),
          _fact(
            Icons.event_rounded,
            s.isPackage
                ? 'Expires'
                : (s.isTrial ? 'Trial ends' : 'Next renewal'),
            subscriptionDateFormat.format(s.nextRenewalDate),
          ),
          _fact(
            Icons.flag_rounded,
            s.isPackage ? 'Act by' : 'Cancel by',
            '${subscriptionDateFormat.format(deadline)}, '
            '${formatClock(deadline.hour, deadline.minute)}',
          ),
          _fact(Icons.notifications_rounded, 'Reminders', reminders),
          if (s.snoozedUntil?.isAfter(DateTime.now()) ?? false)
            _fact(
              Icons.snooze_rounded,
              'Snoozed until',
              '${subscriptionDateFormat.format(s.snoozedUntil!)}, '
              '${formatClock(s.snoozedUntil!.hour, s.snoozedUntil!.minute)}',
            ),
          if (s.cancellationConfirmedAt != null)
            _fact(
              Icons.check_circle_rounded,
              'Cancelled on',
              subscriptionDateFormat.format(s.cancellationConfirmedAt!),
            ),
          if (s.cancellationEvidenceNote != null)
            _fact(
              Icons.receipt_long_rounded,
              'Evidence',
              s.cancellationEvidenceNote!,
            ),
          if (s.notes != null) _fact(Icons.notes_rounded, 'Notes', s.notes!),
        ],
      ),
    );
  }

  Widget _fact(IconData icon, String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: AppColors.textMuted),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: Text(
            label,
            style: subscriptionText(13, color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 3,
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: subscriptionText(13, weight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  void _message(BuildContext context, String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Opening the page never changes the status; only the user's confirmation.
  Future<void> _openBilling(BuildContext context, String url) async {
    var opened = false;
    final uri = Uri.tryParse(url);
    if (uri != null && uri.scheme == 'https') {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        opened = false;
      }
    }
    if (!opened && context.mounted) {
      _message(context, 'Could not open the link. Edit it or visit the site.');
    }
  }

  Future<void> _confirmCancelled(BuildContext context, Subscription s) async {
    final result = await showCancelConfirmationSheet(context, s.displayName);
    if (result == null) return;
    await SubscriptionService.confirmCancelled(
      s,
      confirmedOn: result.confirmedOn,
      evidenceNote: result.evidenceNote,
    );
  }

  Future<void> _snooze(BuildContext context, Subscription s) async {
    final now = DateTime.now();
    final today = BillingCycle.dateOnly(now);
    final until = await showModalBottomSheet<DateTime>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (label, time) in [
              ('In 1 hour', now.add(const Duration(hours: 1))),
              ('In 3 hours', now.add(const Duration(hours: 3))),
              (
                'Tomorrow at 09:00',
                DateTime(today.year, today.month, today.day + 1, 9),
              ),
            ])
              ListTile(
                leading: const Icon(Icons.snooze_rounded),
                title: Text(label, style: subscriptionText(15)),
                onTap: () => Navigator.pop(ctx, time),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (until == null) return;
    await SubscriptionService.snooze(s, until);
    if (context.mounted) _message(context, 'Reminder snoozed');
  }

  Future<void> _delete(BuildContext context, Subscription s) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text('Delete ${s.displayName}?'),
        content: const Text(
          'This removes it and its reminders from Finzo. It does not cancel '
          'anything with the provider.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    GoRouter.of(context).pop();
    await SubscriptionService.delete(s);
  }
}
