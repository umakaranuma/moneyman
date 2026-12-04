import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../models/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../../../../widgets/ui_kit.dart';
import '../bottom_sheets/day_transactions_sheet.dart';

class CalendarView extends StatelessWidget {
  final DateTime selectedMonth;
  final DateTime selectedDay;
  final List<Transaction> transactions;
  final void Function(Transaction) onTransactionTap;
  final void Function(DateTime) onDaySelected;

  const CalendarView({
    super.key,
    required this.selectedMonth,
    required this.selectedDay,
    required this.transactions,
    required this.onTransactionTap,
    required this.onDaySelected,
  });

  Map<DateTime, List<Transaction>> _getTransactionsByDate() {
    final map = <DateTime, List<Transaction>>{};
    for (var t in transactions) {
      final date = DateTime(t.date.year, t.date.month, t.date.day);
      map.putIfAbsent(date, () => []).add(t);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final firstDay = DateTime(selectedMonth.year, selectedMonth.month, 1);
    final lastDay = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);
    final daysInMonth = lastDay.day;
    final firstWeekday = firstDay.weekday % 7;
    final cellCount = ((firstWeekday + daysInMonth) / 7).ceil() * 7;
    const weekDays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final byDate = _getTransactionsByDate();
    final selectedInMonth =
        selectedDay.year == selectedMonth.year &&
        selectedDay.month == selectedMonth.month;
    final selectedTransactions = selectedInMonth
        ? byDate[DateTime(
                selectedDay.year,
                selectedDay.month,
                selectedDay.day,
              )] ??
              <Transaction>[]
        : <Transaction>[];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
          decoration: appCardDecoration(),
          child: Column(
            children: [
              Row(
                children: weekDays.map((day) {
                  final isWeekend = day == 'Sun' || day == 'Sat';
                  return Expanded(
                    child: Center(
                      child: Text(
                        day,
                        style: AppFonts.body(
                          fontSize: 11,
                          color: isWeekend
                              ? AppColors.expense
                              : AppColors.textMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 10),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 7,
                  mainAxisExtent: 46,
                  crossAxisSpacing: 4,
                  mainAxisSpacing: 4,
                ),
                itemCount: cellCount,
                itemBuilder: (context, index) {
                  // DateTime normalises out-of-range days into adjacent months.
                  final cellDate = DateTime(
                    selectedMonth.year,
                    selectedMonth.month,
                    index - firstWeekday + 1,
                  );
                  final isCurrentMonth = cellDate.month == selectedMonth.month;
                  final dayTransactions = byDate[cellDate] ?? <Transaction>[];

                  return _CalendarDayCell(
                    date: cellDate,
                    isCurrentMonth: isCurrentMonth,
                    isToday: _isSameDay(cellDate, DateTime.now()),
                    isSelected: _isSameDay(cellDate, selectedDay),
                    transactions: isCurrentMonth
                        ? dayTransactions
                        : const <Transaction>[],
                    onTap: () {
                      onDaySelected(cellDate);
                      if (dayTransactions.isNotEmpty) {
                        _openDay(context, cellDate, dayTransactions);
                      }
                    },
                  );
                },
              ),
              const SizedBox(height: 8),
              Divider(height: 1, color: AppColors.outline),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Legend('Income', AppColors.income),
                  const SizedBox(width: 14),
                  _Legend('Expense', AppColors.expense),
                  const SizedBox(width: 14),
                  _Legend('Transfer', AppColors.transfer),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (selectedInMonth)
          _SelectedDayCard(
            date: selectedDay,
            transactions: selectedTransactions,
            onTap: selectedTransactions.isEmpty
                ? null
                : () => _openDay(context, selectedDay, selectedTransactions),
          ),
      ],
    );
  }

  void _openDay(BuildContext context, DateTime date, List<Transaction> items) {
    showDayTransactionsSheet(
      context,
      date: date,
      transactions: items,
      onTransactionTap: onTransactionTap,
    );
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}

double _sumOf(List<Transaction> list, TransactionType type) => list
    .where((t) => t.type == type)
    .fold(0.0, (sum, t) => sum + t.amount);

class _CalendarDayCell extends StatelessWidget {
  final DateTime date;
  final bool isCurrentMonth;
  final bool isToday;
  final bool isSelected;
  final List<Transaction> transactions;
  final VoidCallback onTap;

  const _CalendarDayCell({
    required this.date,
    required this.isCurrentMonth,
    required this.isToday,
    required this.isSelected,
    required this.transactions,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isWeekend =
        date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;
    final dots = <Color>[
      if (_sumOf(transactions, TransactionType.income) > 0) AppColors.income,
      if (_sumOf(transactions, TransactionType.expense) > 0) AppColors.expense,
      if (_sumOf(transactions, TransactionType.transfer) > 0)
        AppColors.transfer,
    ];
    final textColor = !isCurrentMonth
        ? AppColors.textMuted.withValues(alpha: 0.45)
        : isWeekend
        ? AppColors.expense
        : AppColors.textPrimary;
    final radius = BorderRadius.circular(10);

    return Material(
      color: isSelected
          ? AppColors.brandSoft
          : isToday
          ? AppColors.fill
          : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: isSelected
            ? BorderSide(color: AppColors.primary, width: 1.5)
            : isToday
            ? BorderSide(color: AppColors.primary.withValues(alpha: 0.4))
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '${date.day}',
              style: AppFonts.body(
                fontSize: 13,
                fontWeight: isToday || isSelected
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: isSelected ? AppColors.onBrandSoft : textColor,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 5,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [for (final color in dots) _Dot(color)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  final Color color;

  const _Dot(this.color);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 5,
      height: 5,
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _Legend extends StatelessWidget {
  final String label;
  final Color color;

  const _Legend(this.label, this.color);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Dot(color),
        const SizedBox(width: 4),
        Text(
          label,
          style: AppFonts.body(fontSize: 11, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

class _SelectedDayCard extends StatelessWidget {
  final DateTime date;
  final List<Transaction> transactions;
  final VoidCallback? onTap;

  const _SelectedDayCard({
    required this.date,
    required this.transactions,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final income = _sumOf(transactions, TransactionType.income);
    final expense = _sumOf(transactions, TransactionType.expense);
    final transfer = _sumOf(transactions, TransactionType.transfer);
    final count = transactions.length;

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormat('EEE, MMM d, yyyy').format(date),
                  style: AppFonts.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  count == 0
                      ? 'No transactions'
                      : '$count transaction${count == 1 ? '' : 's'}',
                  style: AppFonts.body(
                    fontSize: 11.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (income > 0)
                Text(
                  '+ ${Helpers.formatCurrency(income)}',
                  style: AppFonts.money(fontSize: 12, color: AppColors.income),
                ),
              if (expense > 0)
                Text(
                  '- ${Helpers.formatCurrency(expense)}',
                  style: AppFonts.money(fontSize: 12, color: AppColors.expense),
                ),
              if (transfer > 0)
                Text(
                  Helpers.formatCurrency(transfer),
                  style: AppFonts.money(
                    fontSize: 12,
                    color: AppColors.transfer,
                  ),
                ),
            ],
          ),
          if (onTap != null) ...[
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: AppColors.textMuted,
            ),
          ],
        ],
      ),
    );
  }
}
