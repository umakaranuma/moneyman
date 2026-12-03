/// How often a subscription renews. [oneTime] is a package that simply expires.
enum BillingCycleType { weekly, monthly, yearly, custom, oneTime }

extension BillingCycleTypeLabel on BillingCycleType {
  String get label {
    switch (this) {
      case BillingCycleType.weekly:
        return 'Weekly';
      case BillingCycleType.monthly:
        return 'Monthly';
      case BillingCycleType.yearly:
        return 'Yearly';
      case BillingCycleType.custom:
        return 'Custom';
      case BillingCycleType.oneTime:
        return 'One-time package';
    }
  }
}

/// Pure calendar maths for renewals. Works on local calendar dates.
class BillingCycle {
  BillingCycle._();

  static DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  /// Whole calendar days from [from] to [to], unaffected by DST changes.
  static int daysBetween(DateTime from, DateTime to) {
    return DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;
  }

  /// Adds months and clamps to the last day of the target month.
  static DateTime addMonthsClamped(DateTime date, int months) {
    final firstOfTarget = DateTime(date.year, date.month + months, 1);
    final lastDay =
        DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
    return DateTime(
      firstOfTarget.year,
      firstOfTarget.month,
      date.day > lastDay ? lastDay : date.day,
    );
  }

  /// The [n]th renewal after [anchor]. Always calculated from the anchor, so a
  /// 31st stays the 31st in months that have one.
  static DateTime nthRenewal(
    DateTime anchor,
    BillingCycleType type,
    int n, {
    int? customDays,
  }) {
    switch (type) {
      case BillingCycleType.weekly:
        return DateTime(anchor.year, anchor.month, anchor.day + 7 * n);
      case BillingCycleType.monthly:
        return addMonthsClamped(anchor, n);
      case BillingCycleType.yearly:
        return addMonthsClamped(anchor, 12 * n);
      case BillingCycleType.custom:
        final days = (customDays == null || customDays < 1) ? 30 : customDays;
        return DateTime(anchor.year, anchor.month, anchor.day + days * n);
      case BillingCycleType.oneTime:
        return dateOnly(anchor);
    }
  }

  /// First renewal date, counted from [anchor], that falls on or after [from].
  static DateTime renewalOnOrAfter(
    DateTime anchor,
    BillingCycleType type,
    DateTime from, {
    int? customDays,
  }) {
    if (type == BillingCycleType.oneTime) return dateOnly(anchor);
    final target = dateOnly(from);
    var n = 0;
    var date = dateOnly(anchor);
    while (date.isBefore(target)) {
      n++;
      date = nthRenewal(anchor, type, n, customDays: customDays);
    }
    return date;
  }

  /// Suggested next renewal for something bought on [purchaseDate]. For a
  /// one-time package this is only a starting value for the expiry date.
  static DateTime suggestNextRenewal(
    DateTime purchaseDate,
    BillingCycleType type,
    DateTime today, {
    int? customDays,
  }) {
    final purchase = dateOnly(purchaseDate);
    if (type == BillingCycleType.oneTime) {
      return DateTime(purchase.year, purchase.month, purchase.day + 30);
    }
    final dayAfterPurchase = DateTime(
      purchase.year,
      purchase.month,
      purchase.day + 1,
    );
    final now = dateOnly(today);
    return renewalOnOrAfter(
      purchase,
      type,
      now.isAfter(dayAfterPurchase) ? now : dayAfterPurchase,
      customDays: customDays,
    );
  }
}
