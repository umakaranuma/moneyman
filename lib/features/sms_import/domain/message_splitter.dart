import 'bank_message.dart';
import 'sl_bank_message_parser.dart';

/// Turns pasted or shared text, which may hold several alerts, into one outcome
/// per alert.
List<ParseOutcome> readMessages(
  String text,
  SlBankMessageParser parser, {
  int maxLength = 50000,
}) {
  if (text.length > maxLength) text = text.substring(0, maxLength);
  final outcomes = <ParseOutcome>[];

  for (final block in text.split(RegExp(r'\r?\n[ \t]*\r?\n'))) {
    final lines = block
        .split(RegExp(r'\r?\n'))
        .map(_withoutChatStamp)
        .where((line) => line.isNotEmpty)
        .toList();
    if (lines.isEmpty) continue;

    // One alert per line, copied without blank lines between them. A single
    // alert can also span lines, so split only when two lines stand alone.
    final perLine = lines.map(parser.parse).toList();
    final standalone = perLine.where(_isWholeAlert).length;
    if (standalone > 1) {
      outcomes.addAll(perLine.where((o) => _isWorthShowing(o.rawText)));
      continue;
    }

    final whole = lines.join('\n');
    if (_isWorthShowing(whole)) outcomes.add(parser.parse(whole));
  }
  return outcomes;
}

bool _isWholeAlert(ParseOutcome outcome) {
  final message = outcome.message;
  return message != null &&
      outcome.rawText.length >= 40 &&
      (message.accountTail != null || message.balance != null);
}

/// Greetings and sign-offs on their own are noise, not failed messages.
bool _isWorthShowing(String text) =>
    text.length >= 15 && RegExp(r'\d').hasMatch(text);

/// Strips "[12/2, 3:45 PM]" that some apps put in front of copied messages.
String _withoutChatStamp(String line) =>
    line.replaceFirst(RegExp(r'^\s*\[\d[^\]]{3,30}\]\s*'), '').trim();
