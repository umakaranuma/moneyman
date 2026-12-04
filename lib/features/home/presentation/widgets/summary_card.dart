import 'package:flutter/material.dart';
import '../../../../utils/helpers.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

class SummaryCard extends StatelessWidget {
  final double income;
  final double expense;
  final double total;

  const SummaryCard({
    super.key,
    required this.income,
    required this.expense,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: appCardDecoration(),
      child: Row(
        children: [
          _buildStatItem('Income', income, AppColors.income),
          _buildStatItem('Expenses', expense, AppColors.expense),
          _buildStatItem(
            'Balance',
            total,
            total > 0
                ? AppColors.income
                : total < 0
                ? AppColors.expense
                : AppColors.textPrimary,
            isBalance: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    double value,
    Color color, {
    bool isBalance = false,
  }) {
    final formatted = Helpers.formatCurrency(value.abs());
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: AppFonts.body(
                color: AppColors.textMuted,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                isBalance && value < 0 ? '-$formatted' : formatted,
                style: AppFonts.money(color: color, fontSize: 14),
                maxLines: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
