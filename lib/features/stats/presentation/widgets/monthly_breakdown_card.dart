import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../../models/account.dart';
import '../../../../services/storage_service.dart';
import '../../../../theme/app_theme.dart';
import '../helpers/stats_calculator.dart';
import 'chart_parts.dart';

/// Every figure of the period in one table, newest month first.
class MonthlyBreakdownCard extends StatelessWidget {
  final List<MonthStat> series;
  final int selected;
  final ValueChanged<int> onSelect;

  const MonthlyBreakdownCard({
    super.key,
    required this.series,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final symbol = CurrencyTypeExtension.getSymbolByCode(
      StorageService.getDefaultCurrencyCode(),
    );
    final income = series.fold<double>(0, (sum, m) => sum + m.income);
    final expense = series.fold<double>(0, (sum, m) => sum + m.expense);

    return StatsCard(
      title: 'Monthly breakdown',
      subtitle: 'Amounts in $symbol  •  Net = income − expenses',
      child: Column(
        children: [
          _row(
            label: _heading('Month'),
            cells: [_heading('Income'), _heading('Expenses'), _heading('Net')],
          ),
          Divider(height: 1, color: AppColors.outline),
          for (var i = series.length - 1; i >= 0; i--)
            _row(
              highlighted: i == selected,
              onTap: () => onSelect(i),
              label: _label(DateFormat('MMM yyyy').format(series[i].month)),
              cells: [
                _amount(series[i].income, AppColors.income),
                _amount(series[i].expense, AppColors.expense),
                _amount(series[i].net, netColor(series[i].net)),
              ],
            ),
          Divider(height: 1, color: AppColors.outline),
          _row(
            label: _label('Total', bold: true),
            cells: [
              _amount(income, AppColors.income, bold: true),
              _amount(expense, AppColors.expense, bold: true),
              _amount(income - expense, netColor(income - expense), bold: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _row({
    required Widget label,
    required List<Widget> cells,
    bool highlighted = false,
    VoidCallback? onTap,
  }) {
    return Material(
      color: highlighted ? AppColors.brandSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          child: Row(
            children: [
              Expanded(flex: 4, child: label),
              for (final cell in cells)
                Expanded(
                  flex: 5,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(fit: BoxFit.scaleDown, child: cell),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text) => Text(
    text,
    style: AppFonts.body(
      fontSize: 11,
      fontWeight: FontWeight.w600,
      color: AppColors.textMuted,
    ),
  );

  Widget _label(String text, {bool bold = false}) => Text(
    text,
    style: AppFonts.body(
      fontSize: 12,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      color: AppColors.textPrimary,
    ),
  );

  /// A dash for zero keeps quiet months from filling the table with noise.
  Widget _amount(double value, Color color, {bool bold = false}) => Text(
    value == 0 ? '–' : StatsCalculator.formatCurrency(value),
    style: AppFonts.money(
      fontSize: 12,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
      color: value == 0 ? AppColors.textMuted : color,
      tabular: true,
    ),
  );
}
