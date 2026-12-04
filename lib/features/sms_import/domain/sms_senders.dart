/// An SMS read from the inbox. Only messages from senders the user chose are
/// ever read.
class InboxSms {
  final String sender;
  final String body;
  final DateTime receivedAt;

  const InboxSms({
    required this.sender,
    required this.body,
    required this.receivedAt,
  });
}

/// A company sender name found in the inbox, without any message text.
class SmsSender {
  final String address;
  final int count;

  const SmsSender(this.address, this.count);

  /// The bank or wallet this looks like, or null if Finzo does not know it.
  String? get bank => bankForSender(address);
}

/// How sender names of Sri Lankan banks and wallets are expected to begin, with
/// spaces and punctuation removed. These are guesses from the institutions'
/// names, not a verified list, so the user can tick any other sender too.
const _senderPrefixes = {
  'BOC': 'Bank of Ceylon',
  'PEOPLESB': "People's Bank",
  'PEOPLESBANK': "People's Bank",
  'COMBANK': 'Commercial Bank',
  'COMMERCIAL': 'Commercial Bank',
  'HNB': 'HNB',
  'SAMPATH': 'Sampath Bank',
  'SEYLAN': 'Seylan Bank',
  'NDB': 'NDB Bank',
  'DFCC': 'DFCC Bank',
  'NSB': 'NSB',
  'NTB': 'Nations Trust Bank',
  'NATIONS': 'Nations Trust Bank',
  'AMEX': 'Nations Trust Bank',
  'PANASIA': 'Pan Asia Bank',
  'PABC': 'Pan Asia Bank',
  'UNIONBANK': 'Union Bank',
  'UNIONB': 'Union Bank',
  'AMANA': 'Amana Bank',
  'CARGILLSB': 'Cargills Bank',
  'SDB': 'SDB Bank',
  'HDFC': 'HDFC Bank',
  'HSBC': 'HSBC',
  'STANCHART': 'Standard Chartered',
  'EZCASH': 'eZ Cash',
  'MCASH': 'mCash',
  'FRIMI': 'FriMi',
  'GENIE': 'Genie',
  'IPAY': 'iPay',
  'UPAY': 'upay',
};

String? bankForSender(String address) {
  final plain = address.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
  for (final entry in _senderPrefixes.entries) {
    if (plain.startsWith(entry.key)) return entry.value;
  }
  return null;
}
