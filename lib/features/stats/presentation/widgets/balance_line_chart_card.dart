import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../helpers/stats_calculator.dart';
import 'chart_parts.dart';

/// How the monthly nets add up across the period.
class BalanceLineChartCard extends StatelessWidget {
  final List<MonthStat> series;
  final int selected;
  final ValueChanged<int> onSelect;

  const BalanceLineChartCard({
    super.key,
    required this.series,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final scale = ChartScale.of(series.map((m) => m.runningNet));
    final month = series[selected];
    final first = DateFormat('MMM yyyy').format(series.first.month);

    return StatsCard(
      title: 'Running balance',
      subtitle: 'Income minus expenses, added up from $first',
      child: Column(
        children: [
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                minX: -0.3,
                maxX: series.length - 0.7,
                minY: scale.min,
                maxY: scale.max,
                borderData: FlBorderData(show: false),
                gridData: chartGrid(scale),
                titlesData: chartTitles(series, scale, selected),
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: false,
                  touchSpotThreshold: 30,
                  touchCallback: (event, response) {
                    final spots = response?.lineBarSpots;
                    if (event is FlTapUpEvent &&
                        spots != null &&
                        spots.isNotEmpty) {
                      onSelect(spots.first.spotIndex);
                    }
                  },
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (var i = 0; i < series.length; i++)
                        FlSpot(i.toDouble(), series[i].runningNet),
                    ],
                    // Straight segments never dip below a real value.
                    isCurved: false,
                    color: AppColors.primary,
                    barWidth: 2.5,
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (spot, percent, bar, index) =>
                          FlDotCirclePainter(
                            radius: index == selected ? 5.5 : 3,
                            color: AppColors.primary,
                            strokeWidth: 2,
                            strokeColor: AppColors.surface,
                          ),
                    ),
                    belowBarData: BarAreaData(
                      show: true,
                      color: AppColors.primary.withValues(alpha: 0.1),
                      cutOffY: 0,
                      applyCutOffY: true,
                    ),
                    aboveBarData: BarAreaData(
                      show: true,
                      color: AppColors.expense.withValues(alpha: 0.1),
                      cutOffY: 0,
                      applyCutOffY: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SelectedMonthPanel(
            title: 'End of ${DateFormat('MMMM yyyy').format(month.month)}',
            stats: [
              AmountStat(
                label: 'Running balance',
                value: Helpers.formatCurrency(month.runningNet),
                color: netColor(month.runningNet),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
