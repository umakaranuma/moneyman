import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../helpers/stats_calculator.dart';
import 'chart_parts.dart';

/// Income and expense bars per month. Tapping a month shows its figures.
class IncomeExpenseBarChartCard extends StatelessWidget {
  final List<MonthStat> series;
  final int selected;
  final ValueChanged<int> onSelect;

  const IncomeExpenseBarChartCard({
    super.key,
    required this.series,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final scale = ChartScale.of([
      for (final m in series) ...[m.income, m.expense],
    ]);
    final month = series[selected];

    BarChartRodData rod(double value, Color color, bool active) =>
        BarChartRodData(
          toY: value,
          color: active ? color : color.withValues(alpha: 0.4),
          width: 11,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          // Invisible full-height backing, so a month with short or no bars can
          // still be tapped.
          backDrawRodData: BackgroundBarChartRodData(
            show: true,
            toY: scale.max,
            color: Colors.transparent,
          ),
        );

    return StatsCard(
      title: 'Income vs expenses',
      subtitle: 'Tap a month to see its figures',
      child: Column(
        children: [
          Row(
            children: [
              LegendDot('Income', AppColors.income),
              const SizedBox(width: 14),
              LegendDot('Expenses', AppColors.expense),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 190,
            child: BarChart(
              BarChartData(
                minY: scale.min,
                maxY: scale.max,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: chartGrid(scale),
                titlesData: chartTitles(series, scale, selected),
                barTouchData: BarTouchData(
                  handleBuiltInTouches: false,
                  allowTouchBarBackDraw: true,
                  touchExtraThreshold: const EdgeInsets.symmetric(
                    horizontal: 8,
                  ),
                  touchCallback: (event, response) {
                    final index = response?.spot?.touchedBarGroupIndex;
                    if (event is FlTapUpEvent && index != null) {
                      onSelect(index);
                    }
                  },
                ),
                barGroups: [
                  for (var i = 0; i < series.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 3,
                      barRods: [
                        rod(series[i].income, AppColors.income, i == selected),
                        rod(
                          series[i].expense,
                          AppColors.expense,
                          i == selected,
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          SelectedMonthPanel(
            title: DateFormat('MMMM yyyy').format(month.month),
            stats: [
              AmountStat(
                label: 'Income',
                value: Helpers.formatCurrency(month.income),
                color: AppColors.income,
              ),
              AmountStat(
                label: 'Expenses',
                value: Helpers.formatCurrency(month.expense),
                color: AppColors.expense,
              ),
              AmountStat(
                label: 'Net',
                value: Helpers.formatCurrency(month.net),
                color: netColor(month.net),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
