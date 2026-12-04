import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../../utils/helpers.dart';
import '../../../../theme/app_theme.dart';

/// Donut chart card with the total in the centre.
class PieChartCard extends StatelessWidget {
  final double total;
  final List<PieChartSectionData> sections;
  final bool isIncome;

  const PieChartCard({
    super.key,
    required this.total,
    required this.sections,
    required this.isIncome,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.outline),),
      child: Column(
        children: [
          SizedBox(
            height: 220,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    sectionsSpace: 3,
                    centerSpaceRadius: 66,
                    sections: sections,
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Shrinks long totals so they stay inside the ring.
                    SizedBox(
                      width: 112,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Helpers.formatCurrency(total),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isIncome ? 'Total Income' : 'Total Expense',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Build [PieChartSectionData] list from category entries and total.
List<PieChartSectionData> buildPieSections(
  List<MapEntry<String, double>> entries,
  double total,
) {
  return entries.asMap().entries.map((mapEntry) {
    final index = mapEntry.key;
    final entry = mapEntry.value;
    final color =
        AppColors.categoryColors[index % AppColors.categoryColors.length];
    return PieChartSectionData(
      value: entry.value,
      title: '',
      color: color,
      radius: 40,
      badgeWidget: null,
    );
  }).toList();
}
