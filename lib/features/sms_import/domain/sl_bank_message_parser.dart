import 'bank_message.dart';
import 'sms_senders.dart';

/// Reads one Sri Lankan bank or wallet alert (English text).
///
/// It looks for the parts of an alert (amount, direction, account, date) rather
/// than matching one template per bank, because banks reword their alerts.
/// Pure Dart: nothing is stored, sent or logged here.
class SlBankMessageParser {
  final DateTime Function() now;

  const SlBankMessageParser({this.now = DateTime.now});

  /// [sender] and [receivedAt] are known for messages read from the inbox.
  ParseOutcome parse(String raw, {String? sender, DateTime? receivedAt}) {
    final original = raw.trim();
    final flat = original
        .replaceAll(RegExp('[   ​]'), ' ')
        .replaceAll(RegExp(r'\s*[\r\n]+\s*'), ' ; ')
        .replaceAll(RegExp(r'[ \t]+'), ' ');
    // "Never share your OTP" is a footer on real alerts, not a sign of a code.
    final text = flat.replaceAll(_secrecyWarning, ' ');

    ParseOutcome skip(SkipReason reason) =>
        ParseOutcome.skipped(original, reason);

    final completed = _completed.hasMatch(text);
    if (_otpWord.hasMatch(text) &&
        (!completed || _otpWithCode.hasMatch(text))) {
      return skip(SkipReason.oneTimeCode);
    }
    final isReversal = _reversal.hasMatch(text);
    if (!isReversal && _declined.hasMatch(text)) {
      return skip(SkipReason.declined);
    }
    if (_statement.hasMatch(text) || (!completed && _upcoming.hasMatch(text))) {
      return skip(SkipReason.upcoming);
    }

    final amounts = _findAmounts(text);
    final balance = _findBalance(text, amounts);
    final tail = _findAccountTail(text);
    final reference = _findReference(text);

    if (_promotion.hasMatch(text) &&
        !(_pastMoneyVerb.hasMatch(text) &&
            (tail != null || balance != null || reference != null))) {
      return skip(SkipReason.promotion);
    }

    final primary = amounts
        .where((a) => a.role == _Role.primary && a.value > 0)
        .toList();
    final fees = amounts
        .where((a) => a.role == _Role.fee && a.value > 0)
        .toList();
    final isFeeOnly = primary.isEmpty && fees.isNotEmpty;
    if (primary.isEmpty && fees.isEmpty) {
      return skip(
        balance != null ? SkipReason.balanceOnly : SkipReason.noAmount,
      );
    }
    final amount = isFeeOnly
        ? fees.first
        : primary.firstWhere(
            (a) => a.currency == 'LKR',
            orElse: () => primary.first,
          );

    final reading = _readDirection(text);
    if (reading == null) return skip(SkipReason.noDirection);

    final card = _findCard(text);
    final kind =
        reading.kind ?? _kindOf(text, reading.direction, card, isFeeOnly);
    final when = _findDate(text);

    return ParseOutcome.parsed(
      original,
      ParsedBankMessage(
        rawText: original,
        amount: amount.value,
        currency: amount.currency,
        direction: reading.direction,
        kind: kind,
        date: when?.date,
        hasTime: when?.hasTime ?? false,
        accountTail: tail,
        card: card,
        merchant: _findMerchant(text, reading.direction),
        bank:
            _findBank(text) ?? (sender == null ? null : bankForSender(sender)),
        balance: balance,
        reference: reference,
        sender: sender,
        receivedAt: receivedAt,
      ),
    );
  }

  // ---------------------------------------------------------------- filters

  static RegExp _re(String pattern) => RegExp(pattern, caseSensitive: false);

  static final _secrecyWarning = _re(
    r"(?:please |pls )?(?:never|do not|don't|dont)\s+(?:share|disclose|reveal)[^.;!]*",
  );

  static const _otpWords =
      r'\b(?:otp|one[\s-]?time\s+(?:password|passcode|pin|code)|verification\s+code|security\s+code|authentication\s+code)\b';
  static final _otpWord = _re(_otpWords);
  static final _otpWithCode = _re(
    '(?:$_otpWords[^0-9;]{0,25}\\b\\d{4,8}\\b(?![.,]\\d))|(?:\\b\\d{4,8}\\b[^0-9;]{0,25}$_otpWords)',
  );

  static final _completed = _re(
    r'(?<!will be |to be |shall be |would be )\b(?:debited|credited|withdrawn|withdrew|deposited|received|paid|charged|deducted|spent|reversed|refunded|transferred|approved|successful|successfully)\b',
  );

  static final _pastMoneyVerb = _re(
    r'(?<!will be |to be )\b(?:debited|credited|withdrawn|deposited|charged|deducted)\b',
  );

  static final _reversal = _re(r'\b(?:refund(?:ed)?|reversal|reversed)\b');

  static final _declined = _re(
    r'\b(?:declined|unsuccessful|failed|rejected|insufficient\s+(?:funds|balance|credit)|(?:could|can)\s*not\s+be\s+(?:processed|completed)|not\s+(?:been\s+)?(?:successful|processed|completed|approved))\b',
  );

  static final _statement = _re(
    r'\b(?:e-?statement|statement\s+(?:balance|is|of|for|dated|date)|min(?:imum|\.)?\s+(?:payment|amount|due)|payment\s+due\s+date|total\s+(?:amount\s+)?due)\b',
  );

  static final _upcoming = _re(
    r'\b(?:will\s+be\s+(?:debited|credited|deducted|charged|paid)|to\s+be\s+(?:debited|deducted|paid)|(?:is|are|falls?)\s+due|due\s+(?:on|date|amount|by)|payment\s+due|pay\s+(?:before|by)|overdue|reminder|has\s+requested)\b',
  );

  static final _promotion = _re(
    r'\b\d+(?:\.\d+)?\s?%|\b(?:discounts?|offers?|promo(?:tion)?|win|apply\s+(?:now|today|online)|conditions?\s+apply|up\s?to|pre-?approved|enjoy|hurry|register\s+now)\b|\bt\s?&\s?c|\bget\s+(?:a|an|up|instant)\b',
  );

  // ---------------------------------------------------------------- amounts

  static final _currency = _re(
    r'(?<![A-Za-z])(?:LKR|SLR|Rs|US\$|USD|EUR|GBP|AUD|CAD|SGD|AED|INR|JPY|CHF|CNY|SAR|QAR|KWD)(?![A-Za-z])|\$',
  );
  static const _number =
      r'(\d{1,3}(?:,\d{2,3})+(?:\.\d{1,2})?|\d+(?:\.\d{1,2})?)(?!\d|[/:\-]\d)';
  static final _numberAfter = RegExp('[\\s.:\\-]{0,3}$_number');
  // Not the tail of a time ("12:04 LKR"), but fine after a label ("Bal:9.00 LKR").
  static final _numberBefore = RegExp(
    '(?<![\\d.,/\\-])(?<!\\d:)$_number\\s?(?:/=)?\\s?\$',
  );

  static const _filler =
      r'(?:\s*(?:bal(?:ance)?\.?|avl\.?|avail(?:able)?\.?|amount|amt\.?|is|now|credit|funds|\(approx\.?\)|[:\-=]))*\s*$';
  static final _limitBefore = _re(r'\blimit\b\.?' + _filler);
  static final _outstandingBefore = _re(
    r'(?:\boutstanding\b|\bo/s\b)\.?' + _filler,
  );
  static final _balanceBefore = _re(
    r'(?:\bbal(?:ance)?|\bavail(?:able)?|\bavl|\bav)\b\.?' + _filler,
  );
  static final _feeBefore = _re(
    r'\b(?:fees?|charges?|commission|stamp\s+duty|vat)\b(?:\s*(?:of|is|amount|[:\-=]))*\s*$',
  );

  static _Role _roleOf(String before) {
    final context = before.length > 60
        ? before.substring(before.length - 60)
        : before;
    if (_limitBefore.hasMatch(context)) return _Role.limit;
    if (_outstandingBefore.hasMatch(context)) return _Role.limit;
    if (_balanceBefore.hasMatch(context)) return _Role.balance;
    if (_feeBefore.hasMatch(context)) return _Role.fee;
    return _Role.primary;
  }

  static double _toDouble(String digits) =>
      double.parse(digits.replaceAll(',', ''));

  static List<_Amount> _findAmounts(String text) {
    final found = <_Amount>[];
    for (final match in _currency.allMatches(text)) {
      final code = _isoCode(match.group(0)!);
      final after = _numberAfter.matchAsPrefix(text, match.end);
      if (after != null) {
        found.add(
          _Amount(
            _toDouble(after.group(1)!),
            code,
            _roleOf(text.substring(0, match.start)),
          ),
        );
        continue;
      }
      // "4,550.00 LKR"
      final head = text.substring(0, match.start);
      final before = _numberBefore.firstMatch(head);
      if (before != null) {
        found.add(
          _Amount(
            _toDouble(before.group(1)!),
            code,
            _roleOf(head.substring(0, before.start)),
          ),
        );
      }
    }
    if (found.every((a) => a.role != _Role.primary)) {
      // "Amount: 1,500.00" with no currency written.
      final labelled = _re(
        r'\b(?:amount|amt)\b[^0-9;]{0,20}?(\d{1,3}(?:,\d{3})*\.\d{2}|\d+\.\d{2})(?!\d)',
      ).firstMatch(text);
      if (labelled != null) {
        found.add(_Amount(_toDouble(labelled.group(1)!), 'LKR', _Role.primary));
      }
    }
    return found;
  }

  static String _isoCode(String written) {
    final upper = written.toUpperCase();
    if (upper == 'RS' || upper == 'SLR') return 'LKR';
    if (upper == r'$' || upper == r'US$') return 'USD';
    return upper;
  }

  static double? _findBalance(String text, List<_Amount> amounts) {
    for (final a in amounts) {
      if (a.role == _Role.balance) return a.value;
    }
    final bare = _re(
      r'(?:\bbal(?:ance)?|\bavl|\bav\.?\s?bal)\b\.?(?:\s*(?:bal(?:ance)?\.?|avl\.?|available|is|[:\-=]))*\s*(\d{1,3}(?:,\d{3})*\.\d{2}|\d+\.\d{2})(?!\d)',
    ).firstMatch(text);
    return bare == null ? null : _toDouble(bare.group(1)!);
  }

  // -------------------------------------------------------------- direction

  static final _incomingPayment = _re(
    r'\byou(?:\s+have)?\s+received\b|\breceived\s+(?:from|in(?:to)?\s+your|to\s+your)\b|\bcredited\b',
  );
  static final _paymentAccepted = _re(
    r'\breceived\s+your\s+(?:[\w.]+\s+){0,3}payment\b|\bpayment\b[^;]{0,70}?\breceived\b|\bthank\s?you\s+for\s+(?:your\s+|the\s+)?payment\b',
  );
  static final _debitedOrCredited = _re(r'\b(debited|credited)\b');
  static final _strongDebit = _re(
    r"\b(?:transferred\b[^;.]{0,30}?\bfrom\s+your|withdrawn|withdrew|withdrawal|spent|purchased?|charged|deducted|paid|sent\s+to|you(?:'ve|\s+have)?\s+sent|used\s+(?:at|for)|pos|reload(?:ed)?|payment\s+(?:of|to|for)|bill\s+payment)\b",
  );
  static final _strongCredit = _re(
    r'\b(?:deposited|deposit|received|cash\s?back|salary|added\s+to\s+your|transferred\s+to\s+your)\b',
  );
  static final _weakDebit = _re(r'\b(?:debit|dr|transfer(?:red)?\s+to)\b');
  static final _weakCredit = _re(r'\b(?:credit|cr)\b');

  static _Reading? _readDirection(String text) {
    // "Credit card" and "debit card" name a card, not a direction.
    final cleaned = text
        .replaceAll(_re(r'\b(?:credit|debit)\s*cards?\b'), 'card')
        .replaceAll(_re(r'\bcredit\s+(?:limit|facility)\b'), 'limit');

    if (_reversal.hasMatch(cleaned)) {
      return const _Reading(MessageDirection.credit, MessageKind.refund);
    }
    if (_paymentAccepted.hasMatch(cleaned) &&
        !_incomingPayment.hasMatch(cleaned)) {
      // A biller or card issuer confirming what the user paid.
      return _Reading(
        MessageDirection.debit,
        _re(r'\bcard\b').hasMatch(text)
            ? MessageKind.cardPayment
            : MessageKind.billPayment,
      );
    }

    // In "debited from A and credited to B" the first one is the user's side.
    final named = _debitedOrCredited.firstMatch(cleaned);
    if (named != null) {
      return _Reading(
        named.group(1)!.toLowerCase() == 'debited'
            ? MessageDirection.debit
            : MessageDirection.credit,
      );
    }
    return _earliest(cleaned, _strongDebit, _strongCredit) ??
        _earliest(cleaned, _weakDebit, _weakCredit);
  }

  static _Reading? _earliest(String text, RegExp debit, RegExp credit) {
    final d = debit.firstMatch(text)?.start;
    final c = credit.firstMatch(text)?.start;
    if (d == null && c == null) return null;
    if (c == null || (d != null && d < c)) {
      return const _Reading(MessageDirection.debit);
    }
    return const _Reading(MessageDirection.credit);
  }

  static MessageKind _kindOf(
    String text,
    MessageDirection direction,
    CardType? card,
    bool isFeeOnly,
  ) {
    bool has(String pattern) => _re(pattern).hasMatch(text);
    const transferWords =
        r'\b(?:transfer(?:red)?|cefts?|slips|fund\s?tr|justpay|ft)\b';

    if (isFeeOnly) return MessageKind.fee;
    if (direction == MessageDirection.debit) {
      if (has(r'\b(?:pos|purchased?)\b')) return MessageKind.purchase;
      if (has(r'\b(?:atm|cwd)\b|\bcash\s+withdraw')) {
        return MessageKind.atmWithdrawal;
      }
      if (has(r'\bbill\s+pay')) return MessageKind.billPayment;
      if (card != null) return MessageKind.purchase;
      if (has(transferWords)) return MessageKind.transfer;
      if (has(
        r'\b(?:annual\s+fee|service\s+charge|bank\s+charges?|stamp\s+duty)\b',
      )) {
        return MessageKind.fee;
      }
      return MessageKind.other;
    }
    if (has(r'\bcash\s+dep|\bcdm\b')) return MessageKind.cashDeposit;
    if (has(r'\bsalary\b')) return MessageKind.salary;
    if (has(r'\binterest\b')) return MessageKind.interest;
    if (has(transferWords)) return MessageKind.transfer;
    return MessageKind.other;
  }

  // ------------------------------------------------------- account and card

  static CardType? _findCard(String text) {
    if (_re(r'\bcredit\s*card').hasMatch(text)) return CardType.credit;
    if (_re(r'\bdebit\s*card').hasMatch(text)) return CardType.debit;
    if (_re(
      r'\bcard\b\s*(?:no\b|number|ending|#|:)|\bcard\s+[x*#\d]|\byour\s+card\b',
    ).hasMatch(text)) {
      return CardType.unknown;
    }
    return null;
  }

  static final _labelledAccount = _re(
    r'(?:\ba/c|\bacct?|\baccount|\bcard)(?![a-z])\.?\s*(?:no|number|num|ending(?:\s+(?:with|in))?)?(?![a-z])\.?\s*[:\-#]?\s*([0-9x*#][0-9x*#\-]{1,24})',
  );

  static String? _findAccountTail(String text) {
    String? first;
    for (final match in _labelledAccount.allMatches(text)) {
      final tail = _tailOf(match.group(1)!);
      if (tail == null) continue;
      final before = text.substring(0, match.start).toLowerCase().trimRight();
      // "your a/c" is the user's own; the other may be the payee's.
      if (before.endsWith('your')) return tail;
      first ??= tail;
    }
    if (first != null) return first;
    final other = _re(
      r'\bending\s*(?:with|in)?\s*[:#]?\s*(\d{3,6})\b|[x*]{2,}[\- ]?(\d{3,6})\b',
    ).firstMatch(text);
    final digits = other?.group(1) ?? other?.group(2);
    return digits == null ? null : _lastFour(digits);
  }

  static String? _tailOf(String token) {
    final digits = RegExp(r'(\d+)\D*$').firstMatch(token)?.group(1);
    if (digits == null) return null;
    final masked = _re(r'[x*#]').hasMatch(token);
    if (digits.length < (masked ? 2 : 3)) return null;
    return _lastFour(digits);
  }

  static String _lastFour(String digits) =>
      digits.length > 4 ? digits.substring(digits.length - 4) : digits;

  // ------------------------------------------------------------------- date

  static const _months = [
    'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
    'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
  ];
  static const _monthWord =
      r'(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*';

  static final _numericDate = RegExp(
    r'(?<![\d.,])(\d{1,2})([/\-.])(\d{1,2})\2(\d{4}|\d{2})(?!\d)',
  );
  static final _isoDate = RegExp(
    r'(?<!\d)(\d{4})([\-/.])(\d{1,2})\2(\d{1,2})(?!\d)',
  );
  static final _dayMonthDate = _re(
    r'(?<![\d.,])(\d{1,2})(?:st|nd|rd|th)?[\s\-/]?' +
        _monthWord +
        r'\b\.?(?:[\s\-/,]{0,2}(\d{4}|\d{2})(?![\d:]))?',
  );
  static final _monthDayDate = _re(
    r'\b' + _monthWord + r'\.?\s*(\d{1,2})(?:st|nd|rd|th)?,?\s*(\d{4})(?!\d)',
  );
  static final _time = _re(
    r'(?<!\d)(?<!\d:)([01]?\d|2[0-3]):([0-5]\d)(?::[0-5]\d)?(?:\s*([ap])\.?m\b\.?)?(?![\d:])',
  );

  _When? _findDate(String text) {
    final today = now();
    final candidates = <(int, DateTime)>[];

    void add(int at, int year, int month, int day) {
      if (year < 100) year += 2000;
      final date = DateTime(year, month, day);
      final real = date.month == month && date.day == day;
      if (real &&
          year >= 2000 &&
          !date.isAfter(today.add(const Duration(days: 1)))) {
        candidates.add((at, date));
      }
    }

    for (final m in _numericDate.allMatches(text)) {
      var day = int.parse(m.group(1)!);
      var month = int.parse(m.group(3)!);
      // Sri Lankan alerts write the day first; only swap when that cannot be.
      if (month > 12 && day <= 12) (day, month) = (month, day);
      add(m.start, int.parse(m.group(4)!), month, day);
    }
    for (final m in _isoDate.allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(1)!),
        int.parse(m.group(3)!),
        int.parse(m.group(4)!),
      );
    }
    for (final m in _dayMonthDate.allMatches(text)) {
      final month = _months.indexOf(m.group(2)!.toLowerCase()) + 1;
      final day = int.parse(m.group(1)!);
      if (m.group(3) != null) {
        add(m.start, int.parse(m.group(3)!), month, day);
      } else if (_re(
        r'\b(?:on|date)\W*$',
      ).hasMatch(text.substring(0, m.start))) {
        // No year written: the most recent such day.
        final thisYear = DateTime(today.year, month, day);
        final year = thisYear.isAfter(today) ? today.year - 1 : today.year;
        add(m.start, year, month, day);
      }
    }
    for (final m in _monthDayDate.allMatches(text)) {
      add(
        m.start,
        int.parse(m.group(3)!),
        _months.indexOf(m.group(1)!.toLowerCase()) + 1,
        int.parse(m.group(2)!),
      );
    }
    if (candidates.isEmpty) return null;
    candidates.sort((a, b) => a.$1.compareTo(b.$1));
    final date = candidates.first.$2;

    final t = _time.firstMatch(text);
    if (t == null) {
      return _When(DateTime(date.year, date.month, date.day, 12), false);
    }
    var hour = int.parse(t.group(1)!);
    final half = t.group(3)?.toLowerCase();
    if (half == 'p' && hour < 12) hour += 12;
    if (half == 'a' && hour == 12) hour = 0;
    return _When(
      DateTime(date.year, date.month, date.day, hour, int.parse(t.group(2)!)),
      true,
    );
  }

  // --------------------------------------------------- merchant, ref, bank

  static const _merchantEnd =
      r'(?=\s+(?:on|using|with|via|from|for|is|was|has|dated|your)\b|\s*[,;()]|\.(?:\s|$)|\s+(?:av\.|avl\b|avail|bal\b|balance|ref\b|txn\b|card\b|a/c)|\s+\d{1,2}[/\-.]\d{1,2}[/\-.]|\s+\d{1,2}[\- ](?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)|\s+(?:LKR|Rs)\b|\s*$)';

  static String? _findMerchant(String text, MessageDirection direction) {
    final patterns = [
      _re(r'\b(?:location|merchant)\s*[:\-]\s*([^,;]+?)' + _merchantEnd),
      _re(
        r'\b(?:description|desc|narration|remarks?|reason)\s*[:\-]\s*([^,;]+?)' +
            _merchantEnd,
      ),
      _re(r'\bat\s+(.+?)' + _merchantEnd),
      direction == MessageDirection.debit
          ? _re(r'\bto\s+(.+?)' + _merchantEnd)
          : _re(r'\bfrom\s+(.+?)' + _merchantEnd),
    ];
    for (final pattern in patterns) {
      var from = 0;
      while (from < text.length) {
        final match = pattern.allMatches(text, from).firstOrNull;
        if (match == null) break;
        final name = _cleanMerchant(match.group(1)!);
        if (name != null) return name;
        from = match.start + 1;
      }
    }
    return null;
  }

  static final _notAMerchant = _re(
    r'^(?:your|a/c|ac\b|acc\b|acct|account|card|the|this|any|our|us\b|you\b|be\b|rs\b|lkr\b|a\s|an\s|\d{1,2}[:.]\d|[x*#]{2,}|\d+$|avoid|know|view|check|complete|confirm|get\b|call\b)',
  );

  static String? _cleanMerchant(String candidate) {
    var name = candidate.trim().replaceAll(
      RegExp(r'^[\-:.\s]+|[\-:.\s]+$'),
      '',
    );
    if (name.length < 2 || !RegExp('[A-Za-z]').hasMatch(name)) return null;
    if (_notAMerchant.hasMatch(name)) return null;
    // A phone or account number, possibly masked.
    if (_re(r'^[\dx*+\- ]+$').hasMatch(name)) return null;
    if (name.length > 40) name = name.substring(0, 40).trimRight();
    if (name == name.toUpperCase()) {
      name = name
          .split(' ')
          .map(
            (word) => word.length <= 3
                ? word
                : word[0] + word.substring(1).toLowerCase(),
          )
          .join(' ');
    }
    return name;
  }

  static final _reference = _re(
    r'\b(?:ref(?:erence)?|txn|trx|trn|transaction)(?![a-z])(?:\s*(?:no|number|id|code)(?![a-z]))?\.?\s*[:#\-]?\s*([a-z0-9][a-z0-9\-]{4,24})',
  );

  static String? _findReference(String text) {
    for (final match in _reference.allMatches(text)) {
      final token = match.group(1)!;
      if (RegExp(r'\d').allMatches(token).length >= 4) {
        return token.toUpperCase();
      }
    }
    return null;
  }

  static final Map<String, RegExp> _banks = {
    'Bank of Ceylon': _re(r'\bboc\b|bank of ceylon'),
    "People's Bank": _re(r"\bpeople'?s\s?bank\b"),
    'Commercial Bank': _re(r'\bcom\s?bank\b|commercial bank'),
    'HNB': _re(r'\bhnb\b|hatton national'),
    'Sampath Bank': _re(r'\bsampath\b'),
    'Seylan Bank': _re(r'\bseylan\b'),
    'NDB Bank': _re(r'\bndb\b'),
    'DFCC Bank': _re(r'\bdfcc\b'),
    'NSB': _re(r'\bnsb\b|national savings bank'),
    'Nations Trust Bank': _re(r'\bntb\b|nations\s?trust'),
    'Pan Asia Bank': _re(r'\bpan\s?asia\b|\bpabc\b'),
    'Union Bank': _re(r'\bunion bank\b'),
    'Amana Bank': _re(r'\bamana\b'),
    'Cargills Bank': _re(r'\bcargills bank\b'),
    'SDB Bank': _re(r'\bsdb\b|sanasa development'),
    'HDFC Bank': _re(r'\bhdfc\b'),
    'HSBC': _re(r'\bhsbc\b'),
    'Standard Chartered': _re(r'\bstandard chartered\b|\bstanchart\b'),
    'eZ Cash': _re(r'\bez\s?cash\b'),
    'mCash': _re(r'\bmcash\b'),
    'FriMi': _re(r'\bfrimi\b'),
    'Genie': _re(r'\bgenie\b'),
    'iPay': _re(r'\bipay\b'),
    'upay': _re(r'\bupay\b'),
  };

  static const walletNames = {'eZ Cash', 'mCash', 'Genie', 'iPay', 'upay'};

  static String? _findBank(String text) {
    String? found;
    var at = text.length;
    for (final entry in _banks.entries) {
      final start = entry.value.firstMatch(text)?.start;
      if (start != null && start < at) {
        at = start;
        found = entry.key;
      }
    }
    return found;
  }
}

enum _Role { primary, balance, limit, fee }

class _Amount {
  final double value;
  final String currency;
  final _Role role;

  const _Amount(this.value, this.currency, this.role);
}

class _Reading {
  final MessageDirection direction;
  final MessageKind? kind;

  const _Reading(this.direction, [this.kind]);
}

class _When {
  final DateTime date;
  final bool hasTime;

  const _When(this.date, this.hasTime);
}
