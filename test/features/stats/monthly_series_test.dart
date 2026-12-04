import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/features/stats/presentation/helpers/stats_calculator.dart';
import 'package:money_man/models/transaction.dart';

void main() {
  Transaction transaction(TransactionType type, double amount, DateTime date) =>
      Transaction(
        id: '$type$amount$date',
        title: 't',
        amount: amount,
        type: type,
        date: date,
        accountType: AccountType.cash,
      );

  final transactions = [
    transaction(TransactionType.income, 900, DateTime(2025, 6, 1)),
    transaction(TransactionType.income, 100, DateTime(2025, 11, 3)),
    transaction(TransactionType.expense, 40, DateTime(2025, 12, 30)),
    transaction(TransactionType.expense, 90, DateTime(2026, 1, 2)),
    transaction(TransactionType.transfer, 500, DateTime(2026, 1, 5)),
  ];

  group('monthlySeries', () {
    final series = StatsCalculator.monthlySeries(
      transactions,
      end: DateTime(2026, 1, 20),
    );

    test('covers the six months ending with the chosen one', () {
      expect(series, hasLength(6));
      expect(series.first.month, DateTime(2025, 8));
      expect(series.last.month, DateTime(2026, 1));
    });

    test('nets add up and ignore transfers and earlier months', () {
      expect(series.map((m) => m.net), [0, 0, 0, 100, -40, -90]);
      expect(series.map((m) => m.runningNet), [0, 0, 0, 100, 60, -30]);
    });

    test('moving the end month moves the window', () {
      final earlier = StatsCalculator.monthlySeries(
        transactions,
        end: DateTime(2025, 6),
      );
      expect(earlier.last.income, 900);
      expect(earlier.first.month, DateTime(2025, 1));
    });
  });

  group('ChartScale', () {
    test('uses round steps above the largest value', () {
      final scale = ChartScale.of([0, 12000, 200]);
      expect([scale.min, scale.step, scale.max], [0, 5000, 15000]);
    });

    test('reaches below zero for negative values', () {
      final scale = ChartScale.of([-30, 100]);
      expect(scale.min, lessThanOrEqualTo(-30));
      expect(scale.max, greaterThanOrEqualTo(100));
      expect(scale.min % scale.step, 0);
    });

    test('still has a height when everything is zero', () {
      final scale = ChartScale.of([0, 0]);
      expect(scale.max, greaterThan(scale.min));
    });
  });
}
