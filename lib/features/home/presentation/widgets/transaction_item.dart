import 'package:flutter/material.dart';
import '../../../../utils/helpers.dart';
import '../../../../models/transaction.dart';
import '../../../../models/category.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

class TransactionItem extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Replaces the category line under the title.
  final String? subtitle;

  /// Search terms to highlight.
  final List<String> terms;
  final bool showBookmark;

  const TransactionItem({
    super.key,
    required this.transaction,
    this.onTap,
    this.onLongPress,
    this.subtitle,
    this.terms = const [],
    this.showBookmark = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;
    final isExpense = transaction.type == TransactionType.expense;
    final color = isIncome
        ? AppColors.income
        : isExpense
        ? AppColors.expense
        : AppColors.transfer;
    final container = isIncome
        ? AppColors.incomeContainer
        : isExpense
        ? AppColors.expenseContainer
        : AppColors.transfer.withValues(alpha: 0.14);
    final sign = isIncome
        ? '+ '
        : isExpense
        ? '- '
        : '';
    final detail = subtitle ?? transaction.category ?? '';

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        child: Row(
          children: [
            AppIconTile(
              color: container,
              child: _buildIcon(isIncome, isExpense, color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: HighlightedText(
                          transaction.title,
                          terms: terms,
                          style: AppFonts.body(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (showBookmark) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.bookmark_rounded,
                          size: 14,
                          color: AppColors.primary,
                          semanticLabel: 'Bookmarked',
                        ),
                      ],
                    ],
                  ),
                  if (detail.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    HighlightedText(
                      detail,
                      terms: terms,
                      style: AppFonts.body(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '$sign${Helpers.formatCurrency(transaction.amount)}',
              style: AppFonts.money(fontSize: 13, color: color),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIcon(bool isIncome, bool isExpense, Color color) {
    final emoji = DefaultCategories.getCategoryEmoji(
      transaction.category,
      isIncome: isIncome,
    );
    if (emoji.isNotEmpty) {
      return Text(emoji, style: const TextStyle(fontSize: 17));
    }
    return Icon(
      isIncome
          ? Icons.south_west_rounded
          : isExpense
          ? Icons.north_east_rounded
          : Icons.swap_horiz_rounded,
      color: color,
      size: 18,
    );
  }
}
