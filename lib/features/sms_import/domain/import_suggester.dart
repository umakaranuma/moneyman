import '../../../models/transaction.dart';
import 'bank_message.dart';
import 'duplicate_detector.dart';
import 'import_item.dart';
import 'sl_bank_message_parser.dart';

/// The user's categories, as they have them now.
class CategoryCatalog {
  final List<String> income;
  final List<String> expense;

  const CategoryCatalog({required this.income, required this.expense});

  /// The catalog's own spelling of [name], or null if the user has no such one.
  String? find(String? name, {required bool isIncome}) {
    if (name == null) return null;
    for (final existing in isIncome ? income : expense) {
      if (existing.toLowerCase() == name.toLowerCase()) return existing;
    }
    return null;
  }
}

/// What the user chose before.
abstract class LearnedChoices {
  String? categoryFor(String merchant, {required bool isIncome});
  AccountType? accountFor(String accountTail);
}

/// Fills a review item with first guesses. Every one can be changed.
class ImportSuggester {
  final CategoryCatalog categories;
  final LearnedChoices learned;
  final DateTime Function() now;

  const ImportSuggester({
    required this.categories,
    required this.learned,
    this.now = DateTime.now,
  });

  ImportItem suggest(ParsedBankMessage m, DuplicateDetector duplicates) {
    final type = typeFor(m);
    final date = dateFor(m) ?? now();
    final amount = m.isForeignCurrency ? null : m.amount;
    final keys = ImportKeys.of(m);
    final (from, to) = type == TransactionType.transfer
        ? _transferAccounts(m)
        : ('', '');
    final item = ImportItem(
      message: m,
      keys: keys,
      type: type,
      amount: amount,
      title: titleFor(m),
      date: date,
      accountType: accountFor(m),
      fromAccount: from,
      toAccount: to,
      note: m.reference == null ? '' : 'Ref ${m.reference}',
    );
    applyCategory(item);
    item.duplicate = duplicates.check(
      keys,
      amount: amount,
      type: type,
      date: date,
    );
    item.selected =
        item.duplicate.status == DuplicateStatus.none &&
        m.looksLikeBankAlert &&
        item.problem == null;
    return item;
  }

  /// The date in the message, with the time the SMS arrived when the message
  /// gives only that same day, or the arrival time when it gives no date.
  static DateTime? dateFor(ParsedBankMessage m) {
    final written = m.date;
    final received = m.receivedAt;
    if (written == null) return received;
    if (!m.hasTime && received != null && _sameDay(written, received)) {
      return received;
    }
    return written;
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static TransactionType typeFor(ParsedBankMessage m) {
    switch (m.kind) {
      // Money moving between the user's own pockets is not spending.
      case MessageKind.atmWithdrawal:
      case MessageKind.cashDeposit:
      case MessageKind.cardPayment:
        return TransactionType.transfer;
      default:
        return m.direction == MessageDirection.credit
            ? TransactionType.income
            : TransactionType.expense;
    }
  }

  AccountType accountFor(ParsedBankMessage m) {
    if (m.accountTail != null) {
      final remembered = learned.accountFor(m.accountTail!);
      if (remembered != null) return remembered;
    }
    if (m.kind == MessageKind.cardPayment) return AccountType.bank;
    if (m.card != null && m.kind != MessageKind.atmWithdrawal) {
      return AccountType.card;
    }
    if (SlBankMessageParser.walletNames.contains(m.bank)) {
      return AccountType.other;
    }
    return AccountType.bank;
  }

  static String titleFor(ParsedBankMessage m) {
    switch (m.kind) {
      case MessageKind.atmWithdrawal:
        return 'ATM withdrawal';
      case MessageKind.cashDeposit:
        return 'Cash deposit';
      case MessageKind.cardPayment:
        return 'Credit card payment';
      default:
        break;
    }
    if (m.merchant != null) return m.merchant!;
    final bank = m.bank ?? 'Bank';
    switch (m.kind) {
      case MessageKind.salary:
        return 'Salary';
      case MessageKind.interest:
        return '$bank interest';
      case MessageKind.fee:
        return '$bank charge';
      case MessageKind.refund:
        return 'Refund';
      case MessageKind.billPayment:
        return 'Bill payment';
      case MessageKind.purchase:
        return '${m.bank ?? 'Card'} purchase';
      case MessageKind.transfer:
        return m.direction == MessageDirection.credit
            ? '$bank transfer in'
            : '$bank transfer out';
      default:
        return m.direction == MessageDirection.credit
            ? '$bank deposit'
            : '$bank payment';
    }
  }

  static (String, String) _transferAccounts(ParsedBankMessage m) {
    final tail = m.accountTail == null ? '' : ' ••${m.accountTail}';
    final own = '${m.bank ?? 'Bank'}$tail';
    switch (m.kind) {
      case MessageKind.cashDeposit:
        return ('Cash', own);
      case MessageKind.cardPayment:
        return ('Bank Account', 'Credit card$tail');
      default:
        return (own, 'Cash');
    }
  }

  /// Sets the category that fits the item's current type.
  void applyCategory(ImportItem item) {
    if (item.type == TransactionType.transfer) {
      item.category = null;
      item.categorySource = CategorySource.fallback;
      return;
    }
    final isIncome = item.type == TransactionType.income;
    final merchant = item.message.merchant;

    if (merchant != null) {
      final remembered = categories.find(
        learned.categoryFor(merchant, isIncome: isIncome),
        isIncome: isIncome,
      );
      if (remembered != null) {
        item.category = remembered;
        item.categorySource = CategorySource.learned;
        return;
      }
    }
    final guess = categories.find(
      _keywordCategory(item.message, isIncome),
      isIncome: isIncome,
    );
    if (guess != null) {
      item.category = guess;
      item.categorySource = CategorySource.keyword;
      return;
    }
    item.category = categories.find('Other', isIncome: isIncome);
    item.categorySource = CategorySource.fallback;
  }

  static RegExp _words(String alternatives) =>
      RegExp('\\b(?:$alternatives)', caseSensitive: false);

  /// Checked in order, so the more specific names come first.
  static final List<(RegExp, String)> _expenseRules = [
    (_words(r'uber\s?eats|pickme\s?food'), 'Food'),
    (
      _words(
        r'ceypetco|lanka\s?ioc|ioc\b|sinopec|filling\s+station|fuel|petrol|diesel',
      ),
      'Vehicle',
    ),
    (_words(r'uber|pickme|railway|bus\b|taxi|expressway|highway'), 'Transport'),
    (
      _words(
        r'keells|cargills|food\s?city|arpico|glomark|spar\b|supermarket|super\b|restaurant|cafe|coffee|bakery|pizza|kfc|mcdonald|burger|dine\s?more|barista|foods?\b|hotel',
      ),
      'Food',
    ),
    (
      _words(r'dialog|mobitel|hutch|airtel|slt\b|sltmobitel|reload|broadband'),
      'package',
    ),
    (
      _words(
        r'pharmacy|hospital|medical|asiri|nawaloka|durdans|hemas|osu\s?sala|healthguard|channell?ing',
      ),
      'Health',
    ),
    (
      _words(
        r'odel|nolimit|no\s?limit|fashion|cool\s?planet|cloth|textile|bata\b|dsi\b',
      ),
      'Apparel',
    ),
    (
      _words(
        r'netflix|spotify|youtube|google\s?play|apple\.com|cinema|scope\b|book',
      ),
      'Culture',
    ),
    (
      _words(r'school|university|institute|campus|tuition|academy'),
      'Education',
    ),
    (_words(r'salon|saloon|spa\b|cosmetic'), 'Beauty'),
    (
      _words(
        r'abans|singer|damro|softlogic|ceb\b|leco\b|electricity|water\s+board|nwsdb|litro|laugfs\s?gas',
      ),
      'Household',
    ),
    (_words(r'pet\b|vet\b|veterinary'), 'Pets'),
  ];

  static String? _keywordCategory(ParsedBankMessage m, bool isIncome) {
    if (isIncome) {
      if (m.kind == MessageKind.salary) return 'Salary';
      if (m.kind == MessageKind.interest) return 'Investment';
      if (_words('dividend').hasMatch(m.rawText)) return 'Investment';
      return null;
    }
    // The payee says more than the rest of the alert, which names the bank.
    final merchant = m.merchant;
    if (merchant == null) return null;
    for (final (pattern, category) in _expenseRules) {
      if (pattern.hasMatch(merchant)) return category;
    }
    return null;
  }
}
