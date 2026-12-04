import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../domain/import_month.dart';
import 'import_item_card.dart';

/// The month being looked at, with arrows and a way to jump to any month.
class MonthBar extends StatelessWidget {
  final DateTime month;

  /// Null when there is no month in that direction.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  const MonthBar({
    super.key,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Arrow(Icons.chevron_left_rounded, 'Previous month', onPrevious),
        Expanded(
          child: Center(
            child: TextButton(
              onPressed: onPick,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      DateFormat('MMMM yyyy').format(month),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppFonts.display(
                        fontSize: 17,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.expand_more_rounded,
                    size: 20,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ),
        ),
        _Arrow(Icons.chevron_right_rounded, 'Next month', onNext),
      ],
    );
  }
}

class _Arrow extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;

  const _Arrow(this.icon, this.tooltip, this.onTap);

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onTap,
      tooltip: tooltip,
      icon: Icon(icon),
      color: AppColors.textPrimary,
      style: IconButton.styleFrom(
        side: BorderSide(color: AppColors.outline),
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }
}

/// What a month's bank messages amount to, and how many are still to add.
class MonthOverviewCard extends StatelessWidget {
  final MonthSummary summary;

  /// A line about automatic reading, shown at the bottom.
  final Widget? footer;

  const MonthOverviewCard({super.key, required this.summary, this.footer});

  @override
  Widget build(BuildContext context) {
    final status = switch ((summary.toReview, summary.added)) {
      (0, 0) => 'No bank messages',
      (0, final added) => 'All done · $added added',
      (final waiting, final added) => '$waiting to review · $added added',
    };

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _Total(
                  Icons.south_west_rounded,
                  'Money in',
                  summary.moneyIn,
                  AppColors.income,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Total(
                  Icons.north_east_rounded,
                  'Money out',
                  summary.moneyOut,
                  AppColors.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // The line below says the same in words.
          ExcludeSemantics(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: summary.progress,
                minHeight: 6,
                color: AppColors.primary,
                backgroundColor: AppColors.fill,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            status,
            style: AppFonts.body(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          if (footer != null) ...[
            Divider(height: 22, color: AppColors.outline),
            footer!,
          ],
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  final IconData icon;
  final String label;
  final double amount;
  final Color color;

  const _Total(this.icon, this.label, this.amount, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AppIconTile(
          size: 34,
          color: color.withValues(alpha: 0.13),
          child: Icon(icon, size: 18, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppFonts.body(
                  fontSize: 11.5,
                  color: AppColors.textSecondary,
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  rupees(amount),
                  style: AppFonts.money(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The heading above one day's entries.
class DayHeader extends StatelessWidget {
  final DateTime day;
  final DateTime today;

  const DayHeader({super.key, required this.day, required this.today});

  @override
  Widget build(BuildContext context) {
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final label = day == DateTime(today.year, today.month, today.day)
        ? 'Today'
        : day == yesterday
        ? 'Yesterday'
        : DateFormat('EEEE, d MMMM').format(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 8),
      child: Text(
        label,
        style: AppFonts.body(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}

/// A month in the picker, with what is waiting or already added in it.
typedef MonthChoice = ({DateTime month, int toReview, int added});

/// Lets the user jump to a month. Returns the first day of it, or null.
Future<DateTime?> showMonthPicker(
  BuildContext context, {
  required List<MonthChoice> months,
  required DateTime selected,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppSheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Choose a month',
                style: AppFonts.display(
                  fontSize: 17,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 8),
              children: [
                for (final choice in months)
                  ListTile(
                    selected: choice.month == selected,
                    selectedColor: AppColors.primary,
                    title: Text(DateFormat('MMMM yyyy').format(choice.month)),
                    subtitle: choice.toReview + choice.added == 0
                        ? null
                        : Text(
                            [
                              if (choice.toReview > 0)
                                '${choice.toReview} to review',
                              if (choice.added > 0) '${choice.added} added',
                            ].join(' · '),
                          ),
                    trailing: choice.month == selected
                        ? const Icon(Icons.check_rounded)
                        : null,
                    onTap: () => Navigator.pop(context, choice.month),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
