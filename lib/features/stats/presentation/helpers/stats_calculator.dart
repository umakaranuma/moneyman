import 'dart:math' as math;
import 'package:intl/intl.dart';
import '../../../../models/transaction.dart';

/// Pure calculation logic for stats. No UI, no I/O.
class StatsCalculator {
  /// Returns total income and expense from [transactions].
  static Map<String, double> calculateIncomeExpense(List<Transaction> transactions) {
    double income = 0;
    double expense = 0;
    for (final t in transactions) {
      if (t.type == TransactionType.income) {
        income += t.amount;
      } else if (t.type == TransactionType.expense) {
        expense += t.amount;
      }
    }
    return {'income': income, 'expense': expense};
  }

  /// Returns category name -> total amount for expenses (or income if [isIncome]).
  static Map<String, double> categoryBreakdown(
    List<Transaction> transactions, {
    required bool isIncome,
  }) {
    final map = <String, double>{};
    for (final t in transactions) {
      if (t.category == null) continue;
      if (isIncome && t.type == TransactionType.income) {
        map[t.category!] = (map[t.category!] ?? 0) + t.amount;
      } else if (!isIncome && t.type == TransactionType.expense) {
        map[t.category!] = (map[t.category!] ?? 0) + t.amount;
      }
    }
    return map;
  }

  /// The [count] months ending with the month of [end], oldest first.
  /// [allTransactions] should be all transactions (not filtered by month).
  static List<MonthStat> monthlySeries(
    List<Transaction> allTransactions, {
    required DateTime end,
    int count = 6,
  }) {
    final result = <MonthStat>[];
    double runningNet = 0;

    for (int i = count - 1; i >= 0; i--) {
      final month = DateTime(end.year, end.month - i, 1);
      final totals = calculateIncomeExpense(
        allTransactions
            .where(
              (t) => t.date.year == month.year && t.date.month == month.month,
            )
            .toList(),
      );
      final income = totals['income']!;
      final expense = totals['expense']!;
      runningNet += income - expense;

      result.add(
        MonthStat(
          month: month,
          income: income,
          expense: expense,
          runningNet: runningNet,
        ),
      );
    }
    return result;
  }

  static String formatCurrency(double amount) {
    return NumberFormat('#,##0.00', 'en_US').format(amount);
  }
}

/// One month of the totals view.
class MonthStat {
  final DateTime month;
  final double income;
  final double expense;

  /// Monthly nets added up from the first month of the series to this one.
  final double runningNet;

  const MonthStat({
    required this.month,
    required this.income,
    required this.expense,
    required this.runningNet,
  });

  double get net => income - expense;
}

/// A chart axis with round steps that always includes zero.
class ChartScale {
  final double min;
  final double max;
  final double step;

  const ChartScale(this.min, this.max, this.step);

  factory ChartScale.of(Iterable<double> values, {int steps = 4}) {
    final low = values.fold<double>(0, math.min);
    var high = values.fold<double>(0, math.max);
    if (high == low) high = low + 100;

    final raw = (high - low) / steps;
    final magnitude = math
        .pow(10, (math.log(raw) / math.ln10).floor())
        .toDouble();
    final ratio = raw / magnitude;
    final step =
        magnitude *
        (ratio <= 1
            ? 1
            : ratio <= 2
            ? 2
            : ratio <= 2.5
            ? 2.5
            : ratio <= 5
            ? 5
            : 10);

    return ChartScale(
      (low / step).floor() * step,
      (high / step).ceil() * step,
      step,
    );
  }
}
