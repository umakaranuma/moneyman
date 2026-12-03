import 'package:intl/intl.dart';
import '../../../models/account.dart';

/// Amounts are kept as integer minor units so no precision is lost.
class Money {
  Money._();

  static int decimalsFor(CurrencyType currency) =>
      currency == CurrencyType.jpy ? 0 : 2;

  static int _factor(CurrencyType currency) =>
      decimalsFor(currency) == 0 ? 1 : 100;

  /// Parses user input such as "1,500.5". Returns null when it is not a valid
  /// amount for [currency].
  static int? parse(String input, CurrencyType currency) {
    final text = input.trim().replaceAll(',', '');
    final decimals = decimalsFor(currency);
    final pattern = decimals == 0
        ? RegExp(r'^\d{1,12}$')
        : RegExp(r'^\d{1,12}(\.\d{0,2})?$');
    if (!pattern.hasMatch(text)) return null;
    final parts = text.split('.');
    final whole = int.parse(parts[0]);
    if (decimals == 0) return whole;
    final fraction = parts.length > 1 ? parts[1].padRight(2, '0') : '00';
    return whole * 100 + int.parse(fraction);
  }

  /// Plain editable text for an amount, without grouping.
  static String toInput(int minorUnits, CurrencyType currency) {
    return (minorUnits / _factor(currency)).toStringAsFixed(
      decimalsFor(currency),
    );
  }

  /// Shows the ISO code, because LKR and INR share the same symbol.
  static String format(int minorUnits, CurrencyType currency) {
    final pattern = decimalsFor(currency) == 0 ? '#,##0' : '#,##0.00';
    final number = NumberFormat(
      pattern,
      'en_US',
    ).format(minorUnits / _factor(currency));
    return '${currency.name.toUpperCase()} $number';
  }

  static CurrencyType currencyFromCode(String? code) {
    return CurrencyType.values.firstWhere(
      (c) => c.name == code?.toLowerCase(),
      orElse: () => CurrencyType.lkr,
    );
  }
}
