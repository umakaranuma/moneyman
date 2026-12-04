import '../../../../models/transaction.dart';
import '../../../../services/storage_service.dart';

/// Fetches transactions for stats. No UI.
class StatsDataSource {
  static Future<List<Transaction>> getAllTransactions() async =>
      StorageService.getAllTransactions();

  static Future<List<Transaction>> getFilteredTransactions(
    DateTime month,
  ) async {
    final all = await getAllTransactions();
    return all
        .where((t) => t.date.year == month.year && t.date.month == month.month)
        .toList();
  }
}
