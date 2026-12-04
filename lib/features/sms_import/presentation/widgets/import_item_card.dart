import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/transaction.dart';
import '../../../../services/category_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../../../../widgets/ui_kit.dart';
import '../../domain/duplicate_detector.dart';
import '../../domain/import_item.dart';

String accountLabel(AccountType type) {
  switch (type) {
    case AccountType.cash:
      return 'Cash';
    case AccountType.card:
      return 'Card';
    case AccountType.bank:
      return 'Bank Account';
    case AccountType.other:
      return 'Other';
  }
}

/// Bank amounts are rupees whatever the app's display currency is.
String rupees(double amount) => Helpers.formatCurrency(amount, symbol: 'Rs.');

class ImportItemCard extends StatelessWidget {
  final ImportItem item;
  final VoidCallback onTap;
  final ValueChanged<bool> onSelected;

  const ImportItemCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final blocked = item.isBlocked;
    final color = switch (item.type) {
      TransactionType.income => AppColors.income,
      TransactionType.expense => AppColors.expense,
      TransactionType.transfer => AppColors.transfer,
    };
    final amount = item.amount != null
        ? rupees(item.amount!)
        : '${item.message.currency} '
              '${Helpers.formatCurrencyCompact(item.message.amount)}';
    final detail = item.type == TransactionType.transfer
        ? '${item.fromAccount.isEmpty ? '?' : item.fromAccount} → '
              '${item.toAccount.isEmpty ? '?' : item.toAccount}'
        : '${item.category == null ? 'No category' : _categoryText()}'
              ' · ${accountLabel(item.accountType)}';

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      onTap: blocked ? null : onTap,
      padding: const EdgeInsets.fromLTRB(4, 10, 14, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: !blocked && item.selected && item.problem == null,
            // An incomplete item opens the editor instead of being ticked.
            onChanged: blocked
                ? null
                : (value) =>
                      item.problem == null ? onSelected(value!) : onTap(),
            semanticLabel: 'Add ${item.title}',
          ),
          Expanded(
            child: Opacity(
              opacity: blocked ? 0.55 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.body(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        amount,
                        style: AppFonts.money(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppFonts.body(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${_typeText()} · '
                    '${DateFormat(item.message.hasTime ? 'd MMM yyyy, h:mm a' : 'd MMM yyyy').format(item.date)}',
                    style: AppFonts.body(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  if (blocked)
                    _Flag(
                      Icons.check_circle_rounded,
                      'Already added',
                      AppColors.income,
                    )
                  else ...[
                    if (item.problem != null)
                      _Flag(
                        Icons.error_outline_rounded,
                        '${item.problem} - tap to fix',
                        AppColors.expense,
                      ),
                    for (final warning in item.warnings)
                      _Flag(
                        item.duplicate.status == DuplicateStatus.none
                            ? Icons.info_outline_rounded
                            : Icons.copy_all_rounded,
                        warning,
                        AppColors.textSecondary,
                        iconColor: AppColors.warning,
                      ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _categoryText() {
    final emoji = CategoryService.getCategoryEmoji(
      item.category,
      isIncome: item.type == TransactionType.income,
    );
    return emoji.isEmpty ? item.category! : '$emoji ${item.category}';
  }

  String _typeText() => switch (item.type) {
    TransactionType.income => 'Income',
    TransactionType.expense => 'Expense',
    TransactionType.transfer => 'Transfer',
  };
}

class _Flag extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;
  final Color? iconColor;

  const _Flag(this.icon, this.text, this.color, {this.iconColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 14, color: iconColor ?? color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppFonts.body(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
