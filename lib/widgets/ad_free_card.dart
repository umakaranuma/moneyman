import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../services/ad_service.dart';
import '../theme/app_theme.dart';
import 'ui_kit.dart';

/// Offers a day without ads for watching one video, or says how long the
/// ad-free time lasts. Shown only when a video could be asked for.
class AdFreeCard extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const AdFreeCard({super.key, this.margin = EdgeInsets.zero});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdService.instance,
      builder: (context, _) {
        final until = AdService.instance.adFreeUntil;
        if (until == null && !AdService.instance.isReady) {
          return const SizedBox.shrink();
        }
        final active = until != null;
        final color = active ? AppColors.income : AppColors.primary;
        return AppCard(
          margin: margin,
          onTap: active ? null : () => _offer(context),
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              AppIconTile(
                color: color.withValues(alpha: 0.14),
                child: Icon(
                  active
                      ? Icons.check_circle_outline_rounded
                      : Icons.smart_display_outlined,
                  size: 21,
                  color: color,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      active ? 'Ads are off' : 'Remove ads for 24 hours',
                      style: AppFonts.body(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      active
                          ? 'Until ${DateFormat('EEE, h:mm a').format(until)}'
                          : 'Watch one short video. It is free.',
                      style: AppFonts.body(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (!active)
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
            ],
          ),
        );
      },
    );
  }

  /// The video plays only after the user has said yes, knowing what it earns.
  Future<void> _offer(BuildContext context) async {
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Watch a video?'),
        content: const Text(
          'Watch one short video to the end and Finzo shows no ads for 24 '
          'hours. You can close the video at any time, but then ads stay on.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Not now'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Watch video'),
          ),
        ],
      ),
    );
    if (agreed != true || !context.mounted) return;

    final navigator = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );
    var outcome = RewardOutcome.unavailable;
    try {
      outcome = await AdService.instance.watchForAdFreeDay();
    } finally {
      // With a passcode set, the app locks while the video covers it, which
      // closes this spinner along with the navigator.
      if (navigator.mounted) navigator.pop();
    }
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (outcome) {
          RewardOutcome.earned => 'Thank you. Ads are off for 24 hours.',
          RewardOutcome.closedEarly =>
            'The video was closed early, so ads stay on.',
          RewardOutcome.unavailable =>
            'No video is available right now. Try again later.',
        }),
      ),
    );
  }
}
