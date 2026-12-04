import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../domain/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

/// Amount entry: currency chip, large figure and calculator shortcut.
class AmountSection extends StatelessWidget {
  final TextEditingController controller;
  final Color color;
  final TransactionType type;
  final VoidCallback? onCalculatorTap;
  final String? budgetWarning;
  final VoidCallback? onBudgetWarningTap;

  const AmountSection({
    super.key,
    required this.controller,
    required this.color,
    required this.type,
    this.onCalculatorTap,
    this.budgetWarning,
    this.onBudgetWarningTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
      decoration: appCardDecoration(),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.fill,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                ),
                child: Text(
                  'LKR',
                  style: AppFonts.body(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: controller,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(
                      RegExp(r'^\d+\.?\d{0,2}'),
                    ),
                  ],
                  cursorColor: color,
                  style: AppFonts.money(
                    fontSize: 30,
                    color: color,
                    tabular: false,
                  ),
                  decoration: InputDecoration(
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    hintText: '0.00',
                    hintStyle: AppFonts.money(
                      fontSize: 30,
                      color: AppColors.textMuted.withValues(alpha: 0.6),
                      tabular: false,
                    ),
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Required';
                    }
                    if (double.tryParse(value.trim()) == null ||
                        double.parse(value.trim()) <= 0) {
                      return 'Invalid amount';
                    }
                    return null;
                  },
                ),
              ),
              if (onCalculatorTap != null) ...[
                const SizedBox(width: 8),
                AppIconButton(
                  icon: Icons.calculate_outlined,
                  tooltip: 'Calculator',
                  size: 38,
                  onTap: onCalculatorTap!,
                ),
              ],
            ],
          ),
          if (budgetWarning != null) ...[
            const SizedBox(height: 12),
            Material(
              color: AppColors.expenseContainer,
              borderRadius: BorderRadius.circular(AppRadius.input),
              child: InkWell(
                onTap: onBudgetWarningTap,
                borderRadius: BorderRadius.circular(AppRadius.input),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: AppColors.error,
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          budgetWarning!,
                          style: AppFonts.body(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.error,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
