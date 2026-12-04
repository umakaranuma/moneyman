import 'package:flutter/material.dart';

import '../../../../utils/helpers.dart';
import '../../../../theme/app_theme.dart';

/// Segmented control: Income | Expenses. Premium, no gradients.
class IncomeExpenseSegment extends StatelessWidget {
  final TabController controller;
  final double income;
  final double expense;

  const IncomeExpenseSegment({
    super.key,
    required this.controller,
    required this.income,
    required this.expense,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          _Segment(
            label: 'Income',
            amount: income,
            isSelected: controller.index == 0,
            accentColor: AppColors.income,
            onTap: () => controller.animateTo(0),
          ),
          _Segment(
            label: 'Expenses',
            amount: expense,
            isSelected: controller.index == 1,
            accentColor: AppColors.expense,
            onTap: () => controller.animateTo(1),
          ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  final String label;
  final double amount;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  const _Segment({
    required this.label,
    required this.amount,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.input),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: AppFonts.body(
                  color: isSelected ? AppColors.primary : AppColors.textMuted,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  Helpers.formatCurrency(amount),
                  style: AppFonts.money(color: accentColor, fontSize: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
