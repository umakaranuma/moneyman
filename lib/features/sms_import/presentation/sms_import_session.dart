import 'package:flutter/foundation.dart';

import '../../../models/transaction.dart';
import '../../../services/category_service.dart';
import '../../../services/storage_service.dart';
import '../data/sms_import_repository.dart';
import '../domain/bank_message.dart';
import '../domain/duplicate_detector.dart';
import '../domain/import_item.dart';
import '../domain/import_month.dart';
import '../domain/import_suggester.dart';
import '../domain/message_splitter.dart';
import '../domain/sl_bank_message_parser.dart';
import '../domain/sms_senders.dart';

class AddSummary {
  final int added;
  final int repeats;
  final int skipped;

  const AddSummary(this.added, this.repeats, this.skipped);

  bool get isNothing => added == 0 && repeats == 0 && skipped == 0;
}

class SavedBatch {
  final Map<String, ImportItem> items;

  const SavedBatch(this.items);

  int get count => items.length;
}

/// The messages being reviewed. Kept in memory only, so leaving the screen to
/// fetch another message loses nothing, and closing the app leaves no copy.
class SmsImportSession extends ChangeNotifier {
  final SlBankMessageParser parser;

  SmsImportSession({this.parser = const SlBankMessageParser()});

  static final instance = SmsImportSession();

  final List<ImportItem> _items = [];
  final List<ParseOutcome> _skipped = [];
  bool _saving = false;

  List<ImportItem> get items => List.unmodifiable(_items);
  List<ParseOutcome> get skipped => List.unmodifiable(_skipped);
  bool get isEmpty => _items.isEmpty && _skipped.isEmpty;
  bool get isSaving => _saving;

  List<ImportItem> get ready =>
      _items.where((item) => item.selected && item.canSave).toList();

  ImportSuggester get suggester => ImportSuggester(
    categories: CategoryCatalog(
      income: CategoryService.getIncomeCategories(),
      expense: CategoryService.getExpenseCategories(),
    ),
    learned: SmsImportRepository.learned,
    now: parser.now,
  );

  DuplicateDetector _detector() => DuplicateDetector(
    existing: StorageService.getAllTransactions(),
    wasImported: SmsImportRepository.wasImported,
  );

  AddSummary addText(String text) {
    var added = 0, repeats = 0, skipped = 0;
    final suggest = suggester;
    final duplicates = _detector();

    for (final outcome in readMessages(text, parser)) {
      final message = outcome.message;
      if (message == null) {
        skipped++;
        // A code is a secret: note that one was left out, keep none of it.
        final raw = outcome.skipReason!.hidesText ? '' : outcome.rawText;
        if (!_skipped.any(
          (o) => o.skipReason == outcome.skipReason && o.rawText == raw,
        )) {
          _skipped.add(ParseOutcome.skipped(raw, outcome.skipReason!));
        }
        continue;
      }
      final item = suggest.suggest(message, duplicates);
      if (_items.any((other) => other.keys.matches(item.keys))) {
        repeats++;
        continue;
      }
      _items.add(item);
      added++;
    }
    _items.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
    return AddSummary(added, repeats, skipped);
  }

  /// Adds alerts read from the inbox and returns how many are new. Messages
  /// already saved or removed, and anything that is not a transaction, are left
  /// out silently.
  int addInbox(List<InboxSms> messages) {
    var added = 0;
    final suggest = suggester;
    final duplicates = _detector();

    for (final sms in messages) {
      final message = parser
          .parse(sms.body, sender: sms.sender, receivedAt: sms.receivedAt)
          .message;
      if (message == null) continue;
      final item = suggest.suggest(message, duplicates);
      if (item.isBlocked ||
          SmsImportRepository.wasDismissed(item.keys.inbox!) ||
          _items.any((other) => other.keys.matches(item.keys))) {
        continue;
      }
      _items.add(item);
      added++;
    }
    if (added > 0) {
      _items.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
    }
    return added;
  }

  /// The alerts among [messages] that the user removed from the list.
  List<ImportItem> removedAmong(List<InboxSms> messages) {
    final suggest = suggester;
    final duplicates = _detector();
    final removed = <ImportItem>[];

    for (final sms in messages) {
      final message = parser
          .parse(sms.body, sender: sms.sender, receivedAt: sms.receivedAt)
          .message;
      if (message == null) continue;
      final item = suggest.suggest(message, duplicates);
      if (!item.isBlocked &&
          SmsImportRepository.wasDismissed(item.keys.inbox!)) {
        removed.add(item);
      }
    }
    return removed;
  }

  /// Puts a removed entry back in the list.
  Future<void> restore(ImportItem item) async {
    if (!_items.any((other) => other.keys.matches(item.keys))) {
      _items.add(item);
      _items.sort((a, b) => b.date.compareTo(a.date));
      notifyListeners();
    }
    final inbox = item.keys.inbox;
    if (inbox != null) await SmsImportRepository.restore(inbox);
  }

  /// Drops everything that was read from the inbox.
  void removeInbox() {
    _items.removeWhere((item) => item.keys.inbox != null);
    notifyListeners();
  }

  void select(ImportItem item, bool selected) {
    if (item.isBlocked) return;
    item.selected = selected;
    notifyListeners();
  }

  /// Ticks every entry that can be saved, or unticks them all. [where] limits
  /// this to some entries.
  void selectAll(bool selected, [bool Function(ImportItem)? where]) {
    for (final item in _items) {
      if (item.canSave && (where?.call(item) ?? true)) item.selected = selected;
    }
    notifyListeners();
  }

  /// Call after the user has edited [item].
  void edited(ImportItem item) {
    if (!item.isBlocked) {
      item.duplicate = _detector().check(
        item.keys,
        amount: item.amount,
        type: item.type,
        date: item.date,
      );
      item.selected = item.problem == null;
    }
    notifyListeners();
  }

  Future<void> remove(ImportItem item) async {
    _items.remove(item);
    notifyListeners();
    final inbox = item.keys.inbox;
    if (inbox != null) await SmsImportRepository.dismiss(inbox);
  }

  void clear() {
    _items.clear();
    _skipped.clear();
    notifyListeners();
  }

  /// Saves the ticked, complete items, or those of them that pass [where].
  /// Nothing is saved any other way.
  Future<SavedBatch> saveSelected([bool Function(ImportItem)? where]) async {
    if (_saving) return const SavedBatch({});
    _saving = true;
    notifyListeners();
    final saved = <String, ImportItem>{};
    try {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      for (final item in ready.where(where ?? (_) => true)) {
        final detail = item.keys.detail;
        if (detail != null && SmsImportRepository.wasImported(detail)) continue;
        final id = '$importIdPrefix${stamp}_${saved.length}';
        await StorageService.addTransaction(item.toTransaction(id));
        await SmsImportRepository.recordImport(item.keys, id);
        await _learnFrom(item);
        saved[id] = item;
      }
    } finally {
      _items.removeWhere(saved.values.contains);
      if (saved.isNotEmpty) _skipped.clear();
      _saving = false;
      notifyListeners();
    }
    return SavedBatch(saved);
  }

  Future<void> undo(SavedBatch batch) async {
    for (final entry in batch.items.entries) {
      await StorageService.deleteTransaction(entry.key);
      await SmsImportRepository.forgetImport(entry.value.keys);
      if (!_items.contains(entry.value)) _items.add(entry.value);
    }
    _items.sort((a, b) => b.date.compareTo(a.date));
    notifyListeners();
  }

  Future<void> _learnFrom(ImportItem item) async {
    final merchant = item.message.merchant;
    if (merchant != null &&
        item.category != null &&
        item.categorySource == CategorySource.user) {
      await SmsImportRepository.rememberCategory(
        merchant,
        item.category!,
        isIncome: item.type == TransactionType.income,
      );
    }
    final tail = item.message.accountTail;
    if (tail != null &&
        item.accountType != suggester.accountFor(item.message)) {
      await SmsImportRepository.rememberAccount(tail, item.accountType);
    }
  }
}
