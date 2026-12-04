import 'package:flutter/material.dart';
import '../../../../utils/helpers.dart';
import '../../../../models/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

class MonthlyView extends StatelessWidget {
  final DateTime selectedMonth;
  final List<Transaction> transactions;
  final void Function(DateTime weekDate) onWeekSelected;

  const MonthlyView({
    super.key,
    required this.selectedMonth,
    required this.transactions,
    required this.onWeekSelected,
  });

  List<_MonthData> _getYearlyData() {
    final months = <_MonthData>[];
    final now = DateTime.now();

    for (int month = 12; month >= 1; month--) {
      if (selectedMonth.year == now.year && month > now.month) continue;
      if (selectedMonth.year > now.year) continue;

      final monthTransactions = transactions
          .where(
            (t) => t.date.year == selectedMonth.year && t.date.month == month,
          )
          .toList();

      final income = monthTransactions
          .where((t) => t.type == TransactionType.income)
          .fold(0.0, (s, t) => s + t.amount);
      final expense = monthTransactions
          .where((t) => t.type == TransactionType.expense)
          .fold(0.0, (s, t) => s + t.amount);

      final monthName =
          Helpers.formatMonth(DateTime(selectedMonth.year, month));

      months.add(
        _MonthData(
          year: selectedMonth.year,
          month: month,
          monthName: monthName,
          income: income,
          expense: expense,
          total: income - expense,
          transactions: monthTransactions,
        ),
      );
    }
    return months;
  }

  @override
  Widget build(BuildContext context) {
    final yearly = _getYearlyData();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
      children: [
        if (yearly.isNotEmpty)
          AppCard(
            child: Column(
              children: [
                for (var i = 0; i < yearly.length; i++) ...[
                  if (i > 0) Divider(height: 1, color: AppColors.outline),
                  _MonthRow(
                    key: ValueKey('${yearly[i].year}-${yearly[i].month}'),
                    data: yearly[i],
                    onWeekSelected: onWeekSelected,
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _MonthData {
  final int year;
  final int month;
  final String monthName;
  final double income;
  final double expense;
  final double total;
  final List<Transaction> transactions;

  _MonthData({
    required this.year,
    required this.month,
    required this.monthName,
    required this.income,
    required this.expense,
    required this.total,
    required this.transactions,
  });
}

class _MonthRow extends StatefulWidget {
  final _MonthData data;
  final void Function(DateTime weekDate) onWeekSelected;

  const _MonthRow({
    super.key,
    required this.data,
    required this.onWeekSelected,
  });

  @override
  State<_MonthRow> createState() => _MonthRowState();
}

class _MonthRowState extends State<_MonthRow> {
  bool _expanded = false;

  _MonthData get data => widget.data;

  List<_WeekData> _getWeeklyData() {
    if (data.transactions.isEmpty) return [];

    final weeks = <int, _WeekData>{};

    for (final t in data.transactions) {
      final weekIndex = ((t.date.day - 1) ~/ 7) + 1; // 1..5
      final existingWeek = weeks[weekIndex];

      final isIncome = t.type == TransactionType.income;
      final isExpense = t.type == TransactionType.expense;

      final weekStartDay = ((weekIndex - 1) * 7) + 1;
      final weekDate = DateTime(data.year, data.month, weekStartDay);

      if (existingWeek == null) {
        weeks[weekIndex] = _WeekData(
          label: 'Week $weekIndex',
          weekDate: weekDate,
          income: isIncome ? t.amount : 0.0,
          expense: isExpense ? t.amount : 0.0,
        );
      } else {
        weeks[weekIndex] = existingWeek.copyWith(
          income: existingWeek.income + (isIncome ? t.amount : 0.0),
          expense: existingWeek.expense + (isExpense ? t.amount : 0.0),
        );
      }
    }

    final list = weeks.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return list.map((e) => e.value).toList();
  }

  @override
  Widget build(BuildContext context) {
    final weeks = _getWeeklyData();

    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
        onExpansionChanged: (value) => setState(() => _expanded = value),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              data.monthName,
              style: AppFonts.body(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'Bal: ${Helpers.formatCurrency(data.total)}',
              style: AppFonts.body(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Flow(income: data.income, expense: data.expense, fontSize: 12),
            const SizedBox(width: 6),
            AnimatedRotation(
              turns: _expanded ? 0.25 : 0,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
        childrenPadding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        children: weeks.isEmpty
            ? [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'No transactions for this month',
                      style: AppFonts.body(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
              ]
            : weeks
                  .map(
                    (week) => Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Material(
                        color: AppColors.fill,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => widget.onWeekSelected(week.weekDate),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        week.label,
                                        style: AppFonts.body(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      Text(
                                        'Bal: ${Helpers.formatCurrency(week.total)}',
                                        style: AppFonts.body(
                                          fontSize: 11,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                _Flow(
                                  income: week.income,
                                  expense: week.expense,
                                  fontSize: 11.5,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
      ),
    );
  }
}

/// Stacked income and expense figures, right aligned.
class _Flow extends StatelessWidget {
  final double income;
  final double expense;
  final double fontSize;

  const _Flow({
    required this.income,
    required this.expense,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          '+ ${Helpers.formatCurrency(income)}',
          style: AppFonts.money(fontSize: fontSize, color: AppColors.income),
        ),
        Text(
          '- ${Helpers.formatCurrency(expense)}',
          style: AppFonts.money(fontSize: fontSize, color: AppColors.expense),
        ),
      ],
    );
  }
}

class _WeekData {
  final String label;
  final DateTime weekDate;
  final double income;
  final double expense;

  double get total => income - expense;

  const _WeekData({
    required this.label,
    required this.weekDate,
    required this.income,
    required this.expense,
  });

  _WeekData copyWith({
    String? label,
    DateTime? weekDate,
    double? income,
    double? expense,
  }) {
    return _WeekData(
      label: label ?? this.label,
      weekDate: weekDate ?? this.weekDate,
      income: income ?? this.income,
      expense: expense ?? this.expense,
    );
  }
}
