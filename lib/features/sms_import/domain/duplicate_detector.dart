import '../../../models/transaction.dart';
import 'bank_message.dart';

enum DuplicateStatus {
  none,

  /// The same message was saved before and that transaction still exists.
  imported,

  /// Same wording as a saved message, but the message is too bare to be sure.
  possiblyImported,

  /// A transaction with the same amount and type exists on that day.
  similar,
}

class DuplicateMatch {
  final DuplicateStatus status;
  final String? existingTitle;

  const DuplicateMatch(this.status, [this.existingTitle]);
  const DuplicateMatch.none()
    : status = DuplicateStatus.none,
      existingTitle = null;
}

/// Fingerprints of a message. Only these are remembered, never the text.
class ImportKeys {
  /// The wording, ignoring case, spacing and punctuation.
  final String text;

  /// The facts (reference, or time or balance), so the same alert is caught
  /// when copied with a different prefix. Null when the message is too bare.
  final String? detail;

  /// Identifies one received SMS. Null for pasted and shared text.
  final String? inbox;

  const ImportKeys(this.text, this.detail, [this.inbox]);

  List<String> get all => [text, ?detail, ?inbox];

  bool matches(ImportKeys other) {
    if (detail != null && detail == other.detail) return true;
    // Two received messages are the same only if they are the same SMS, even
    // when their wording is identical.
    if (inbox != null && other.inbox != null) return inbox == other.inbox;
    return text == other.text;
  }

  factory ImportKeys.of(ParsedBankMessage m) {
    final cents = (m.amount * 100).round();
    String? detail;
    if (m.reference != null) {
      detail = 'r|${m.direction.name}|$cents|${m.reference}';
    } else if (m.balance != null || (m.date != null && m.hasTime)) {
      detail = [
        'd',
        m.direction.name,
        cents,
        m.currency,
        m.accountTail ?? '',
        m.date?.toIso8601String() ?? '',
        m.balance == null ? '' : (m.balance! * 100).round(),
      ].join('|');
    }
    final received = m.receivedAt;
    return ImportKeys(
      textKey(m.rawText),
      detail == null ? null : 'd:${_hash(detail)}',
      received == null
          ? null
          : 'i:${_hash('${m.sender}|${received.millisecondsSinceEpoch}|${m.rawText}')}',
    );
  }

  static String textKey(String raw) =>
      't:${_hash(raw.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), ''))}';

  /// Two FNV-1a passes, one from each end.
  static String _hash(String value) {
    var a = 0x811c9dc5;
    var b = 0x01000193;
    final units = value.codeUnits;
    for (var i = 0; i < units.length; i++) {
      a = ((a ^ units[i]) * 0x01000193) & 0xffffffff;
      b = ((b ^ units[units.length - 1 - i]) * 0x01000193) & 0xffffffff;
    }
    return '${a.toRadixString(16)}-${b.toRadixString(16)}-${units.length}';
  }
}

/// Earlier versions of Finzo kept the whole message in the note.
const _legacyNotePrefix = 'Imported from SMS: ';

class DuplicateDetector {
  final List<Transaction> existing;

  /// True when this fingerprint belongs to a transaction that still exists.
  final bool Function(String key) wasImported;

  late final Set<String> _legacyKeys = {
    for (final t in existing)
      if (t.note != null && t.note!.startsWith(_legacyNotePrefix))
        ImportKeys.textKey(t.note!.substring(_legacyNotePrefix.length)),
  };

  DuplicateDetector({required this.existing, required this.wasImported});

  DuplicateMatch check(
    ImportKeys keys, {
    required double? amount,
    required TransactionType type,
    required DateTime date,
  }) {
    if ((keys.inbox != null && wasImported(keys.inbox!)) ||
        (keys.detail != null && wasImported(keys.detail!))) {
      return const DuplicateMatch(DuplicateStatus.imported);
    }
    if (_legacyKeys.contains(keys.text)) {
      return const DuplicateMatch(DuplicateStatus.imported);
    }
    if (wasImported(keys.text)) {
      return DuplicateMatch(
        keys.detail != null
            ? DuplicateStatus.imported
            : DuplicateStatus.possiblyImported,
      );
    }
    if (amount != null) {
      for (final t in existing) {
        if (t.type == type &&
            (t.amount - amount).abs() < 0.005 &&
            t.date.year == date.year &&
            t.date.month == date.month &&
            t.date.day == date.day) {
          return DuplicateMatch(DuplicateStatus.similar, t.title);
        }
      }
    }
    return const DuplicateMatch.none();
  }
}
