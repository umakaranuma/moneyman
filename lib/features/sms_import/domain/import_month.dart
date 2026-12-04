// Looking at bank message import one month at a time.
import '../../../models/transaction.dart';
import 'import_item.dart';

/// Every transaction saved by bank message import has an id that starts so.
const importIdPrefix = 'imp_';

bool isImported(Transaction transaction) =>
    transaction.id.startsWith(importIdPrefix);

DateTime monthOf(DateTime date) => DateTime(date.year, date.month);

bool isInMonth(DateTime date, DateTime month) =>
    date.year == month.year && date.month == month.month;

/// [month] moved by [by] months.
DateTime shiftMonth(DateTime month, int by) =>
    DateTime(month.year, month.month + by);

/// What the bank messages of one month amount to.
class MonthSummary {
  final int toReview;
  final int added;
  final double moneyIn;
  final double moneyOut;

  const MonthSummary({
    required this.toReview,
    required this.added,
    required this.moneyIn,
    required this.moneyOut,
  });

  /// [pending] and [added] must already be limited to the month. Transfers move
  /// the user's own money, so they count in neither total.
  factory MonthSummary.of(List<ImportItem> pending, List<Transaction> added) {
    var moneyIn = 0.0, moneyOut = 0.0, toReview = 0;
    void count(TransactionType type, double amount) {
      if (type == TransactionType.income) moneyIn += amount;
      if (type == TransactionType.expense) moneyOut += amount;
    }

    for (final t in added) {
      count(t.type, t.amount);
    }
    for (final item in pending) {
      // A message already saved is counted through its transaction.
      if (item.isBlocked) continue;
      toReview++;
      if (item.amount != null) count(item.type, item.amount!);
    }
    return MonthSummary(
      toReview: toReview,
      added: added.length,
      moneyIn: moneyIn,
      moneyOut: moneyOut,
    );
  }

  /// How much of the month has been added, from 0 to 1.
  double get progress {
    final total = toReview + added;
    return total == 0 ? 0 : added / total;
  }
}

/// [entries] in days, newest day and newest entry first.
List<({DateTime day, List<T> entries})> groupByDay<T>(
  Iterable<T> entries,
  DateTime Function(T) dateOf,
) {
  final sorted = [...entries]..sort((a, b) => dateOf(b).compareTo(dateOf(a)));
  final days = <({DateTime day, List<T> entries})>[];
  for (final entry in sorted) {
    final date = dateOf(entry);
    final day = DateTime(date.year, date.month, date.day);
    if (days.isEmpty || days.last.day != day) {
      days.add((day: day, entries: <T>[]));
    }
    days.last.entries.add(entry);
  }
  return days;
}
