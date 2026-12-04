import '../../../models/transaction.dart';
import 'bank_message.dart';
import 'duplicate_detector.dart';

enum CategorySource { learned, keyword, fallback, user }

/// One message as the user reviews it. Nothing here is saved until they say so.
class ImportItem {
  final ParsedBankMessage message;
  final ImportKeys keys;

  TransactionType type;

  /// Null until the user supplies it (foreign-currency messages).
  double? amount;
  String title;
  DateTime date;
  String? category;
  CategorySource categorySource;
  AccountType accountType;
  String fromAccount;
  String toAccount;
  String note;
  bool keepOriginal;
  bool selected;
  DuplicateMatch duplicate;

  ImportItem({
    required this.message,
    required this.keys,
    required this.type,
    required this.amount,
    required this.title,
    required this.date,
    required this.accountType,
    this.category,
    this.categorySource = CategorySource.fallback,
    this.fromAccount = '',
    this.toAccount = '',
    this.note = '',
    this.keepOriginal = false,
    this.selected = true,
    this.duplicate = const DuplicateMatch.none(),
  });

  /// A working copy for the editor, so cancelling changes nothing.
  ImportItem copy() => ImportItem(
    message: message,
    keys: keys,
    type: type,
    amount: amount,
    title: title,
    date: date,
    category: category,
    categorySource: categorySource,
    accountType: accountType,
    fromAccount: fromAccount,
    toAccount: toAccount,
    note: note,
    keepOriginal: keepOriginal,
    selected: selected,
    duplicate: duplicate,
  );

  void copyFrom(ImportItem other) {
    type = other.type;
    amount = other.amount;
    title = other.title;
    date = other.date;
    category = other.category;
    categorySource = other.categorySource;
    accountType = other.accountType;
    fromAccount = other.fromAccount;
    toAccount = other.toAccount;
    note = other.note;
    keepOriginal = other.keepOriginal;
  }

  bool get isBlocked => duplicate.status == DuplicateStatus.imported;

  /// What stops this item from being saved, or null if nothing does.
  String? get problem {
    final value = amount;
    if (value == null || value <= 0) {
      return message.isForeignCurrency
          ? 'Enter the amount in rupees'
          : 'Enter an amount';
    }
    if (title.trim().isEmpty) return 'Enter a title';
    if (type == TransactionType.transfer) {
      if (fromAccount.trim().isEmpty || toAccount.trim().isEmpty) {
        return 'Enter both accounts';
      }
    } else if (category == null || category!.trim().isEmpty) {
      return 'Choose a category';
    }
    return null;
  }

  bool get canSave => !isBlocked && problem == null;

  /// Things worth a second look that do not stop saving.
  List<String> get warnings => [
    if (duplicate.status == DuplicateStatus.possiblyImported)
      'You may have added this message before',
    if (duplicate.status == DuplicateStatus.similar)
      'Looks like "${duplicate.existingTitle}", already in your records',
    if (message.date == null && message.receivedAt == null)
      'No date in the message, so today is used',
    if (!message.looksLikeBankAlert) 'This may not be a bank message',
  ];

  Transaction toTransaction(String id) {
    final isTransfer = type == TransactionType.transfer;
    final parts = [
      if (note.trim().isNotEmpty) note.trim(),
      if (keepOriginal) 'Bank message: ${message.rawText}',
    ];
    return Transaction(
      id: id,
      title: title.trim(),
      amount: amount!,
      type: type,
      date: date,
      category: isTransfer ? null : category,
      note: parts.isEmpty ? null : parts.join('\n'),
      accountType: accountType,
      fromAccount: isTransfer ? fromAccount.trim() : null,
      toAccount: isTransfer ? toAccount.trim() : null,
    );
  }
}
