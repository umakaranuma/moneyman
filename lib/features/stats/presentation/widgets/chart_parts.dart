import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../helpers/stats_calculator.dart';

/// Pieces shared by the cards of the totals view.

class StatsCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const StatsCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: appCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppFonts.display(fontSize: 15, color: AppColors.textPrimary),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: AppFonts.body(fontSize: 11.5, color: AppColors.textMuted),
            ),
          ],
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class LegendDot extends StatelessWidget {
  final String label;
  final Color color;

  const LegendDot(this.label, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppFonts.body(fontSize: 11.5, color: AppColors.textMuted),
        ),
      ],
    );
  }
}

/// A labelled amount. Several sit side by side in a row.
class AmountStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const AmountStat({
    super.key,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Text(
              label,
              style: AppFonts.body(fontSize: 11, color: AppColors.textMuted),
            ),
            const SizedBox(height: 3),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: AppFonts.money(fontSize: 13.5, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The figures of the month picked on a chart, kept below it so nothing is
/// drawn over the bars or lines.
class SelectedMonthPanel extends StatelessWidget {
  final String title;
  final List<Widget> stats;

  const SelectedMonthPanel({
    super.key,
    required this.title,
    required this.stats,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.fill,
        borderRadius: BorderRadius.circular(AppRadius.input),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: AppFonts.body(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Row(children: stats),
        ],
      ),
    );
  }
}

Color netColor(double value) => value > 0
    ? AppColors.income
    : value < 0
    ? AppColors.expense
    : AppColors.textPrimary;

FlGridData chartGrid(ChartScale scale) => FlGridData(
  show: true,
  drawVerticalLine: false,
  horizontalInterval: scale.step,
  getDrawingHorizontalLine: (value) =>
      FlLine(color: AppColors.outline, strokeWidth: 1),
);

/// Short amounts on the left ("5K") and one label per month underneath.
FlTitlesData chartTitles(
  List<MonthStat> series,
  ChartScale scale,
  int selected,
) {
  final compact = NumberFormat.compact(locale: 'en_US');
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 40,
        interval: scale.step,
        getTitlesWidget: (value, meta) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Text(
            compact.format(value),
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.right,
            style: AppFonts.body(fontSize: 10, color: AppColors.textMuted),
          ),
        ),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 24,
        interval: 1,
        getTitlesWidget: (value, meta) {
          final index = value.round();
          if (index != value || index < 0 || index >= series.length) {
            return const SizedBox.shrink();
          }
          final active = index == selected;
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              DateFormat('MMM').format(series[index].month),
              style: AppFonts.body(
                fontSize: 10.5,
                fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? AppColors.primary : AppColors.textMuted,
              ),
            ),
          );
        },
      ),
    ),
  );
}
