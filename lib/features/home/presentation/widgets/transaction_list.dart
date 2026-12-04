import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../utils/helpers.dart';
import '../../../../models/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import 'transaction_item.dart';
import 'empty_state.dart';

class DailyTransactionsView extends StatelessWidget {
  final List<Transaction> transactions;
  final Map<DateTime, List<Transaction>> groupedByDate;
  final List<DateTime> sortedDates;
  final Future<void> Function() onRefresh;
  final void Function(Transaction) onTransactionTap;
  final void Function(Transaction)? onTransactionLongPress;

  const DailyTransactionsView({
    super.key,
    required this.transactions,
    required this.groupedByDate,
    required this.sortedDates,
    required this.onRefresh,
    required this.onTransactionTap,
    this.onTransactionLongPress,
  });

  @override
  Widget build(BuildContext context) {
    if (transactions.isEmpty) {
      return const HomeEmptyState();
    }

    return ListView.builder(
      padding: const EdgeInsets.only(top: 12, bottom: 88),
      itemCount: sortedDates.length,
      itemBuilder: (context, index) {
        final date = sortedDates[index];
        final dayTransactions = List<Transaction>.from(groupedByDate[date] ?? [])
          ..sort((a, b) => b.date.compareTo(a.date));
        return _DateGroup(
          date: date,
          transactions: dayTransactions,
          onTransactionTap: onTransactionTap,
          onTransactionLongPress: onTransactionLongPress,
        );
      },
    );
  }
}

class _DateGroup extends StatelessWidget {
  final DateTime date;
  final List<Transaction> transactions;
  final void Function(Transaction) onTransactionTap;
  final void Function(Transaction)? onTransactionLongPress;

  const _DateGroup({
    required this.date,
    required this.transactions,
    required this.onTransactionTap,
    this.onTransactionLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final dayIncome = transactions
        .where((t) => t.type == TransactionType.income)
        .fold(0.0, (sum, t) => sum + t.amount);
    final dayExpense = transactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0.0, (sum, t) => sum + t.amount);
    final dayName = DateFormat('E').format(date);
    final dateStr = DateFormat('MM.yyyy').format(date);

    return AppCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            child: Row(
              children: [
                Text(
                  '${date.day}',
                  style: AppFonts.money(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    tabular: false,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.fill,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '$dayName $dateStr',
                    style: AppFonts.body(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Row(
                      children: [
                        _DayTotal(
                          prefix: '+',
                          amount: dayIncome,
                          color: AppColors.income,
                        ),
                        const SizedBox(width: 10),
                        _DayTotal(
                          prefix: '-',
                          amount: dayExpense,
                          color: AppColors.expense,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.outline),
          const SizedBox(height: 4),
          ...transactions.map(
            (t) => TransactionItem(
              transaction: t,
              onTap: () => onTransactionTap(t),
              onLongPress: onTransactionLongPress != null
                  ? () => onTransactionLongPress!(t)
                  : null,
            ),
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
  }
}

class _DayTotal extends StatelessWidget {
  final String prefix;
  final double amount;
  final Color color;

  const _DayTotal({
    required this.prefix,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final isZero = amount == 0;
    return Text(
      isZero
          ? Helpers.formatCurrency(0)
          : '$prefix ${Helpers.formatCurrency(amount)}',
      style: AppFonts.money(
        fontSize: 11.5,
        color: isZero ? AppColors.textMuted : color,
      ),
    );
  }
}
