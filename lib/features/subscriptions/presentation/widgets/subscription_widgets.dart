import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../domain/billing_cycle.dart';
import '../../domain/subscription.dart';
import '../../domain/urgency.dart';

final subscriptionDateFormat = DateFormat('d MMM yyyy');

const double kCardRadius = 20;
const double kControlRadius = 16;

String formatClock(int hour, int minute) =>
    '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// Short billing period shown next to a price.
String cycleSuffix(Subscription s) {
  final period = _period(s);
  return s.isTrial ? '$period after trial' : period;
}

/// The word for what happens on the next date.
String dueVerb(Subscription s) =>
    s.isPackage ? 'Expires' : (s.isTrial ? 'Trial ends' : 'Renews');

String _period(Subscription s) {
  switch (s.cycle) {
    case BillingCycleType.weekly:
      return 'per week';
    case BillingCycleType.monthly:
      return 'per month';
    case BillingCycleType.yearly:
      return 'per year';
    case BillingCycleType.custom:
      return 'every ${s.customIntervalDays} days';
    case BillingCycleType.oneTime:
      return 'one-time';
  }
}

TextStyle subscriptionText(
  double size, {
  FontWeight weight = FontWeight.w400,
  Color? color,
}) => GoogleFonts.inter(
  fontSize: size,
  fontWeight: weight,
  color: color ?? AppColors.textPrimary,
);

Color urgencyColor(Urgency urgency) {
  switch (urgency) {
    case Urgency.critical:
      return AppColors.expense;
    case Urgency.soon:
      return AppColors.warning;
    case Urgency.good:
      return AppColors.income;
    case Urgency.calm:
      return AppColors.textSecondary;
    case Urgency.inactive:
      return AppColors.textMuted;
  }
}

IconData _urgencyIcon(Urgency urgency) {
  switch (urgency) {
    case Urgency.critical:
      return Icons.error_rounded;
    case Urgency.soon:
      return Icons.warning_amber_rounded;
    case Urgency.good:
      return Icons.check_circle_rounded;
    case Urgency.calm:
      return Icons.schedule_rounded;
    case Urgency.inactive:
      return Icons.pause_circle_outline_rounded;
  }
}

PreferredSizeWidget subscriptionAppBar(
  String title, {
  List<Widget>? actions,
}) {
  return AppBar(
    backgroundColor: AppColors.background,
    surfaceTintColor: Colors.transparent,
    scrolledUnderElevation: 0,
    iconTheme: IconThemeData(color: AppColors.textPrimary),
    title: Text(title, style: subscriptionText(20, weight: FontWeight.w700)),
    actions: actions,
  );
}

InputDecoration subscriptionInput({
  required String hint,
  IconData? icon,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(kControlRadius),
        borderSide: BorderSide(color: color, width: width),
      );
  return InputDecoration(
    hintText: hint,
    hintStyle: subscriptionText(14, color: AppColors.textMuted),
    prefixIcon: icon == null
        ? null
        : Icon(icon, color: AppColors.textMuted, size: 20),
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
    border: border(AppColors.surfaceVariant),
    enabledBorder: border(AppColors.surfaceVariant),
    focusedBorder: border(AppColors.primary, 1.5),
    errorBorder: border(AppColors.expense),
    focusedErrorBorder: border(AppColors.expense, 1.5),
  );
}

class SubscriptionPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const SubscriptionPanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(kCardRadius),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  final String text;

  const SectionLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 10),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(text, style: subscriptionText(15, weight: FontWeight.w600)),
      ),
    );
  }
}

/// Equal-width segmented control.
class SegmentedPills<T> extends StatelessWidget {
  final List<(T, String, IconData?)> options;
  final T selected;
  final ValueChanged<T> onChanged;

  const SegmentedPills({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(kControlRadius), border: Border.all(color: AppColors.outline),),
      child: Row(
        children: [
          for (final (value, label, icon) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == selected,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onChanged(value),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(
                      color: value == selected
                          ? AppColors.primary
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (icon != null) ...[
                          Icon(
                            icon,
                            size: 18,
                            color: value == selected
                                ? AppColors.onPrimary
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Flexible(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subscriptionText(
                              13,
                              weight: FontWeight.w600,
                              color: value == selected
                                  ? AppColors.onPrimary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class PillChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const PillChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? AppColors.primary.withValues(alpha: 0.16)
            : Colors.transparent,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? AppColors.primary : AppColors.surfaceVariant,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected || icon != null) ...[
                  Icon(
                    icon ?? Icons.check_rounded,
                    size: 16,
                    color: selected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: subscriptionText(
                    13,
                    weight: FontWeight.w600,
                    color: selected
                        ? AppColors.primary
                        : AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  const PrimaryButton({
    super.key,
    required this.label,
    this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kControlRadius),
        ),
        textStyle: GoogleFonts.inter(fontSize: 15, fontWeight: FontWeight.w600),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
          Flexible(child: Text(label, textAlign: TextAlign.center)),
        ],
      ),
    );
  }
}

/// Initial-letter tile; no provider logos are bundled.
class ProviderAvatar extends StatelessWidget {
  final String name;
  final bool isPackage;
  final double size;

  const ProviderAvatar({
    super.key,
    required this.name,
    this.isPackage = false,
    this.size = 48,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = name.trim();
    final color = AppColors.categoryColors[
        trimmed.hashCode.abs() % AppColors.categoryColors.length];
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [color, Color.lerp(color, Colors.black, 0.25)!],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: isPackage
          ? Icon(
              Icons.inventory_2_rounded,
              color: Colors.white,
              size: size * 0.48,
            )
          : Text(
              trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase(),
              style: subscriptionText(
                size * 0.42,
                weight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
    );
  }
}

/// Icon plus text, so status never depends on colour alone.
class CountdownBadge extends StatelessWidget {
  final Countdown countdown;

  const CountdownBadge({super.key, required this.countdown});

  @override
  Widget build(BuildContext context) {
    final color = urgencyColor(countdown.urgency);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.14),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_urgencyIcon(countdown.urgency), size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              countdown.text,
              style: subscriptionText(12, weight: FontWeight.w600, color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class CycleProgressBar extends StatelessWidget {
  final Subscription subscription;

  const CycleProgressBar({super.key, required this.subscription});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final urgency = Countdown.of(subscription, now).urgency;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: SubscriptionSummary.cycleProgress(subscription, now),
        minHeight: 5,
        backgroundColor: AppColors.surfaceVariant,
        color: urgency == Urgency.calm
            ? AppColors.primary
            : urgencyColor(urgency),
      ),
    );
  }
}

class SubscriptionCard extends StatelessWidget {
  final Subscription subscription;
  final VoidCallback onTap;

  const SubscriptionCard({
    super.key,
    required this.subscription,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = subscription;
    final verb = dueVerb(s);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(kCardRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(kCardRadius),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    ProviderAvatar(name: s.displayName, isPackage: s.isPackage),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.displayName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: subscriptionText(16, weight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '$verb ${subscriptionDateFormat.format(s.nextRenewalDate)}',
                            style: subscriptionText(
                              12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          s.formattedAmount ?? 'No price',
                          style: subscriptionText(14, weight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          cycleSuffix(s),
                          style: subscriptionText(
                            11,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                if (s.status == SubscriptionStatus.active) ...[
                  CycleProgressBar(subscription: s),
                  const SizedBox(height: 10),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: CountdownBadge(
                    countdown: Countdown.of(s, DateTime.now()),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
