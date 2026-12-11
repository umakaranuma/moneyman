import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../../../core/router/app_router.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../../subscriptions/data/subscription_repository.dart';
import '../../../subscriptions/domain/billing_cycle.dart';
import '../../../subscriptions/domain/subscription.dart';
import '../../../subscriptions/domain/urgency.dart';
import '../../../subscriptions/presentation/widgets/subscription_widgets.dart';

/// The home screen's way into Subscriptions: the next two things falling due,
/// or an invitation to add the first one.
class UpcomingPaymentsCard extends StatelessWidget {
  const UpcomingPaymentsCard({super.key});

  static const _shown = 2;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Box>(
      valueListenable: SubscriptionRepository.listenable(),
      builder: (context, _, _) {
        final all = SubscriptionRepository.getAll();
        final now = DateTime.now();
        final due = SubscriptionSummary.upcoming(all, now);
        final more = due.length - _shown;

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: AppCard(
            radius: 14,
            onTap: () => context.goToSubscriptions(),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.autorenew_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        due.isEmpty
                            ? 'Subscriptions & free trials'
                            : 'Upcoming payments',
                        style: AppFonts.body(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (more > 0)
                      Text(
                        '+$more more',
                        style: AppFonts.body(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
                if (due.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 26),
                    child: Text(
                      all.isEmpty
                          ? 'Add one to be reminded before it charges.'
                          : 'Nothing due in the next 30 days.',
                      style: AppFonts.body(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  )
                else
                  for (final s in due.take(_shown)) _row(s, now),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _row(Subscription s, DateTime now) {
    final days = BillingCycle.daysBetween(now, s.nextRenewalDate);
    final when = days < 0
        ? 'date passed'
        : days == 0
        ? 'today'
        : days == 1
        ? 'tomorrow'
        : 'in $days days';
    return Padding(
      padding: const EdgeInsets.only(left: 26, top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${s.displayName} · ${dueVerb(s).toLowerCase()} $when',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.body(
                fontSize: 12,
                color: urgencyColor(Countdown.of(s, now).urgency),
              ),
            ),
          ),
          if (s.formattedAmount != null) ...[
            const SizedBox(width: 8),
            Text(
              s.formattedAmount!,
              style: AppFonts.money(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
