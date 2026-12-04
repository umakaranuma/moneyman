import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../models/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../helpers/stats_calculator.dart';
import '../helpers/stats_data_source.dart';
import 'balance_line_chart_card.dart';
import 'chart_parts.dart';
import 'income_expense_bar_chart_card.dart';
import 'monthly_breakdown_card.dart';
import 'stats_header.dart';

/// Totals for the six months ending with [selectedMonth].
class TotalStatsView extends StatefulWidget {
  final DateTime selectedMonth;
  final int refreshKey;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  const TotalStatsView({
    super.key,
    required this.selectedMonth,
    required this.refreshKey,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  @override
  State<TotalStatsView> createState() => _TotalStatsViewState();
}

class _TotalStatsViewState extends State<TotalStatsView> {
  late Future<List<Transaction>> _transactions;

  /// Month picked on a chart or in the table; null follows the newest one.
  int? _selected;

  @override
  void initState() {
    super.initState();
    _transactions = StatsDataSource.getAllTransactions();
  }

  @override
  void didUpdateWidget(TotalStatsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshKey != widget.refreshKey) {
      _transactions = StatsDataSource.getAllTransactions();
    }
    if (oldWidget.selectedMonth != widget.selectedMonth) _selected = null;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StatsHeader(
          title: 'Total Stats',
          month: widget.selectedMonth,
          onPrevious: widget.onPreviousMonth,
          onNext: widget.onNextMonth,
          showBackButton: true,
        ),
        Expanded(
          child: FutureBuilder<List<Transaction>>(
            future: _transactions,
            builder: (context, snapshot) {
              final transactions = snapshot.data;
              if (transactions == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return _content(
                StatsCalculator.monthlySeries(
                  transactions,
                  end: widget.selectedMonth,
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _content(List<MonthStat> series) {
    final selected = _selected ?? series.length - 1;
    void select(int index) => setState(() => _selected = index);

    final income = series.fold<double>(0, (sum, m) => sum + m.income);
    final expense = series.fold<double>(0, (sum, m) => sum + m.expense);
    final format = DateFormat('MMM yyyy');
    final period =
        '${format.format(series.first.month)} – '
        '${format.format(series.last.month)}';
    final isEmpty = income == 0 && expense == 0;

    return ListView(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).padding.bottom + 12,
      ),
      children: [
        StatsCard(
          title: period,
          subtitle: 'Totals for these ${series.length} months',
          child: Row(
            children: [
              AmountStat(
                label: 'Income',
                value: Helpers.formatCurrency(income),
                color: AppColors.income,
              ),
              AmountStat(
                label: 'Expenses',
                value: Helpers.formatCurrency(expense),
                color: AppColors.expense,
              ),
              AmountStat(
                label: 'Net',
                value: Helpers.formatCurrency(income - expense),
                color: netColor(income - expense),
              ),
            ],
          ),
        ),
        if (isEmpty)
          StatsCard(
            title: 'Nothing recorded',
            subtitle: 'There is no income or expense in this period.',
            child: Icon(
              Icons.bar_chart_rounded,
              size: 40,
              color: AppColors.textMuted,
            ),
          )
        else ...[
          IncomeExpenseBarChartCard(
            series: series,
            selected: selected,
            onSelect: select,
          ),
          BalanceLineChartCard(
            series: series,
            selected: selected,
            onSelect: select,
          ),
          MonthlyBreakdownCard(
            series: series,
            selected: selected,
            onSelect: select,
          ),
        ],
      ],
    );
  }
}
