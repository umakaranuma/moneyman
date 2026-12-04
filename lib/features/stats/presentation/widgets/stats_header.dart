import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

/// Clean stats header: back (optional), title, month nav. No heavy borders.
class StatsHeader extends StatelessWidget {
  final String title;
  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final bool showBackButton;

  const StatsHeader({
    super.key,
    required this.title,
    required this.month,
    required this.onPrevious,
    required this.onNext,
    this.showBackButton = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      margin: const EdgeInsets.only(bottom: 12),
      padding: EdgeInsets.only(left: showBackButton ? 4 : 16, right: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Row(
        children: [
          if (showBackButton)
            IconButton(
              onPressed: () => Navigator.pop(context),
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
              color: AppColors.textPrimary,
            ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppFonts.display(
                color: AppColors.textPrimary,
                fontSize: 18,
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Previous month',
            size: 30,
            onTap: onPrevious,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              DateFormat('MMM yyyy').format(month),
              style: AppFonts.body(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
          AppIconButton(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Next month',
            size: 30,
            onTap: onNext,
          ),
        ],
      ),
    );
  }
}
