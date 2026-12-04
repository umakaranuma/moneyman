/// What a bank or wallet message says, as read on the device.
library;

enum MessageDirection { debit, credit }

enum MessageKind {
  purchase,
  atmWithdrawal,
  cashDeposit,
  transfer,
  billPayment,
  cardPayment,
  salary,
  interest,
  fee,
  refund,
  other,
}

enum CardType { credit, debit, unknown }

/// Why a piece of text is not offered as a transaction.
enum SkipReason {
  oneTimeCode,
  declined,
  upcoming,
  promotion,
  balanceOnly,
  noAmount,
  noDirection,
}

extension SkipReasonText on SkipReason {
  String get label {
    switch (this) {
      case SkipReason.oneTimeCode:
        return 'One-time code (OTP) - ignored';
      case SkipReason.declined:
        return 'Declined or failed payment - no money moved';
      case SkipReason.upcoming:
        return 'Reminder or statement - nothing paid yet';
      case SkipReason.promotion:
        return 'Offer or advertisement';
      case SkipReason.balanceOnly:
        return 'Balance update only';
      case SkipReason.noAmount:
        return 'No amount found';
      case SkipReason.noDirection:
        return 'Could not tell if money came in or went out';
    }
  }

  /// Codes are secrets, so their text is neither kept nor shown.
  bool get hidesText => this == SkipReason.oneTimeCode;
}

class ParsedBankMessage {
  final String rawText;
  final double amount;

  /// ISO code. Anything other than LKR needs the rupee amount from the user.
  final String currency;
  final MessageDirection direction;
  final MessageKind kind;

  /// Null when the message carries no usable date.
  final DateTime? date;
  final bool hasTime;

  /// Last digits of the account or card.
  final String? accountTail;

  /// Null when the message does not mention a card.
  final CardType? card;
  final String? merchant;
  final String? bank;
  final double? balance;
  final String? reference;

  /// Set only for a message read from the inbox: who sent it and when it
  /// arrived.
  final String? sender;
  final DateTime? receivedAt;

  const ParsedBankMessage({
    required this.rawText,
    required this.amount,
    required this.currency,
    required this.direction,
    required this.kind,
    this.date,
    this.hasTime = false,
    this.accountTail,
    this.card,
    this.merchant,
    this.bank,
    this.balance,
    this.reference,
    this.sender,
    this.receivedAt,
  });

  bool get isForeignCurrency => currency != 'LKR';

  /// A message that names no bank, account, balance or reference may not be a
  /// bank alert at all.
  bool get looksLikeBankAlert =>
      bank != null ||
      accountTail != null ||
      balance != null ||
      reference != null ||
      card != null ||
      // Read from the inbox, so it came from a sender the user chose.
      receivedAt != null;
}

class ParseOutcome {
  final String rawText;
  final ParsedBankMessage? message;
  final SkipReason? skipReason;

  const ParseOutcome.parsed(this.rawText, ParsedBankMessage this.message)
    : skipReason = null;

  const ParseOutcome.skipped(this.rawText, SkipReason this.skipReason)
    : message = null;
}
