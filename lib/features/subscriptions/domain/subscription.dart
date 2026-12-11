import '../../../models/account.dart';
import 'billing_cycle.dart';
import 'money.dart';

enum SubscriptionStatus { active, paused, cancelled, expired }

/// Reminder lead times, measured back from the cancellation deadline.
enum ReminderOffset { sevenDays, fortyEightHours, twentyFourHours, sixHours }

extension ReminderOffsetInfo on ReminderOffset {
  String get label {
    switch (this) {
      case ReminderOffset.sevenDays:
        return '7 days before';
      case ReminderOffset.fortyEightHours:
        return '48 hours before';
      case ReminderOffset.twentyFourHours:
        return '24 hours before';
      case ReminderOffset.sixHours:
        return '6 hours before';
    }
  }

  /// Day offsets keep the same clock time across DST changes.
  DateTime before(DateTime deadline) {
    var day = deadline.day;
    var hour = deadline.hour;
    switch (this) {
      case ReminderOffset.sevenDays:
        day -= 7;
      case ReminderOffset.fortyEightHours:
        day -= 2;
      case ReminderOffset.twentyFourHours:
        day -= 1;
      case ReminderOffset.sixHours:
        hour -= 6;
    }
    return DateTime(deadline.year, deadline.month, day, hour, deadline.minute);
  }
}

const Object _unset = Object();

class Subscription {
  final String id;

  /// Catalog provider id, or `custom`.
  final String providerId;
  final String displayName;

  /// Null when the price is unknown (for example a converted package reminder).
  final int? amountMinorUnits;
  final CurrencyType currency;
  final DateTime purchaseDate;
  final BillingCycleType cycle;
  final int? customIntervalDays;

  /// True until the first charge of a free trial. [nextRenewalDate] is then the
  /// day the trial ends, and the amount is what is charged from that day.
  final bool isTrial;

  /// Date all later renewals are calculated from.
  final DateTime anchorDate;

  /// Next renewal date, or the expiry date of a one-time package.
  final DateTime nextRenewalDate;

  /// How many days before renewal the user has to cancel.
  final int deadlineLeadDays;
  final int deadlineHour;
  final int deadlineMinute;
  final SubscriptionStatus status;
  final bool remindersEnabled;
  final Set<ReminderOffset> offsets;
  final String? billingUrl;
  final String? notes;

  /// Renewal date the user chose to keep; no reminders for that cycle.
  final DateTime? keptRenewalDate;
  final DateTime? snoozedUntil;
  final DateTime? cancellationConfirmedAt;
  final String? cancellationEvidenceNote;

  /// Gives each subscription its own block of notification ids.
  final int notificationSlot;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Subscription({
    required this.id,
    this.providerId = 'custom',
    required this.displayName,
    this.amountMinorUnits,
    required this.currency,
    required this.purchaseDate,
    required this.cycle,
    this.customIntervalDays,
    this.isTrial = false,
    required this.anchorDate,
    required this.nextRenewalDate,
    this.deadlineLeadDays = 0,
    this.deadlineHour = 18,
    this.deadlineMinute = 0,
    this.status = SubscriptionStatus.active,
    this.remindersEnabled = true,
    this.offsets = const {
      ReminderOffset.sevenDays,
      ReminderOffset.fortyEightHours,
      ReminderOffset.twentyFourHours,
      ReminderOffset.sixHours,
    },
    this.billingUrl,
    this.notes,
    this.keptRenewalDate,
    this.snoozedUntil,
    this.cancellationConfirmedAt,
    this.cancellationEvidenceNote,
    this.notificationSlot = 0,
    required this.createdAt,
    required this.updatedAt,
  });

  bool get isPackage => cycle == BillingCycleType.oneTime;

  String? get formattedAmount => amountMinorUnits == null
      ? null
      : Money.format(amountMinorUnits!, currency);

  /// Cancellation deadline belonging to a given renewal date.
  DateTime deadlineFor(DateTime renewal) => DateTime(
    renewal.year,
    renewal.month,
    renewal.day - deadlineLeadDays,
    deadlineHour,
    deadlineMinute,
  );

  DateTime get cancellationDeadline => deadlineFor(nextRenewalDate);

  /// A recurring subscription whose renewal date passed without the user
  /// saying what happened.
  bool needsReview(DateTime now) =>
      status == SubscriptionStatus.active &&
      !isPackage &&
      BillingCycle.daysBetween(now, nextRenewalDate) < 0;

  bool isKeptThisCycle() =>
      keptRenewalDate != null &&
      BillingCycle.daysBetween(keptRenewalDate!, nextRenewalDate) == 0;

  Subscription copyWith({
    String? providerId,
    String? displayName,
    Object? amountMinorUnits = _unset,
    CurrencyType? currency,
    DateTime? purchaseDate,
    BillingCycleType? cycle,
    Object? customIntervalDays = _unset,
    bool? isTrial,
    DateTime? anchorDate,
    DateTime? nextRenewalDate,
    int? deadlineLeadDays,
    int? deadlineHour,
    int? deadlineMinute,
    SubscriptionStatus? status,
    bool? remindersEnabled,
    Set<ReminderOffset>? offsets,
    Object? billingUrl = _unset,
    Object? notes = _unset,
    Object? keptRenewalDate = _unset,
    Object? snoozedUntil = _unset,
    Object? cancellationConfirmedAt = _unset,
    Object? cancellationEvidenceNote = _unset,
    int? notificationSlot,
    DateTime? updatedAt,
  }) {
    T pick<T>(Object? value, T current) =>
        identical(value, _unset) ? current : value as T;

    return Subscription(
      id: id,
      providerId: providerId ?? this.providerId,
      displayName: displayName ?? this.displayName,
      amountMinorUnits: pick<int?>(amountMinorUnits, this.amountMinorUnits),
      currency: currency ?? this.currency,
      purchaseDate: purchaseDate ?? this.purchaseDate,
      cycle: cycle ?? this.cycle,
      customIntervalDays: pick<int?>(
        customIntervalDays,
        this.customIntervalDays,
      ),
      isTrial: isTrial ?? this.isTrial,
      anchorDate: anchorDate ?? this.anchorDate,
      nextRenewalDate: nextRenewalDate ?? this.nextRenewalDate,
      deadlineLeadDays: deadlineLeadDays ?? this.deadlineLeadDays,
      deadlineHour: deadlineHour ?? this.deadlineHour,
      deadlineMinute: deadlineMinute ?? this.deadlineMinute,
      status: status ?? this.status,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      offsets: offsets ?? this.offsets,
      billingUrl: pick<String?>(billingUrl, this.billingUrl),
      notes: pick<String?>(notes, this.notes),
      keptRenewalDate: pick<DateTime?>(keptRenewalDate, this.keptRenewalDate),
      snoozedUntil: pick<DateTime?>(snoozedUntil, this.snoozedUntil),
      cancellationConfirmedAt: pick<DateTime?>(
        cancellationConfirmedAt,
        this.cancellationConfirmedAt,
      ),
      cancellationEvidenceNote: pick<String?>(
        cancellationEvidenceNote,
        this.cancellationEvidenceNote,
      ),
      notificationSlot: notificationSlot ?? this.notificationSlot,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'providerId': providerId,
    'displayName': displayName,
    'amountMinorUnits': amountMinorUnits,
    'currency': currency.name,
    'purchaseDate': purchaseDate.toIso8601String(),
    'cycle': cycle.name,
    'customIntervalDays': customIntervalDays,
    'isTrial': isTrial,
    'anchorDate': anchorDate.toIso8601String(),
    'nextRenewalDate': nextRenewalDate.toIso8601String(),
    'deadlineLeadDays': deadlineLeadDays,
    'deadlineHour': deadlineHour,
    'deadlineMinute': deadlineMinute,
    'status': status.name,
    'remindersEnabled': remindersEnabled,
    'offsets': offsets.map((o) => o.name).toList(),
    'billingUrl': billingUrl,
    'notes': notes,
    'keptRenewalDate': keptRenewalDate?.toIso8601String(),
    'snoozedUntil': snoozedUntil?.toIso8601String(),
    'cancellationConfirmedAt': cancellationConfirmedAt?.toIso8601String(),
    'cancellationEvidenceNote': cancellationEvidenceNote,
    'notificationSlot': notificationSlot,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory Subscription.fromJson(Map<String, dynamic> json) {
    DateTime date(String key) => DateTime.parse(json[key] as String);
    DateTime? maybeDate(String key) =>
        json[key] == null ? null : DateTime.parse(json[key] as String);
    final offsetNames = (json['offsets'] as List?)?.cast<String>() ?? const [];

    return Subscription(
      id: json['id'] as String,
      providerId: json['providerId'] as String? ?? 'custom',
      displayName: json['displayName'] as String,
      amountMinorUnits: json['amountMinorUnits'] as int?,
      currency: Money.currencyFromCode(json['currency'] as String?),
      purchaseDate: date('purchaseDate'),
      cycle: BillingCycleType.values.firstWhere(
        (c) => c.name == json['cycle'],
        orElse: () => BillingCycleType.monthly,
      ),
      customIntervalDays: json['customIntervalDays'] as int?,
      isTrial: json['isTrial'] as bool? ?? false,
      anchorDate: date('anchorDate'),
      nextRenewalDate: date('nextRenewalDate'),
      deadlineLeadDays: json['deadlineLeadDays'] as int? ?? 0,
      deadlineHour: json['deadlineHour'] as int? ?? 18,
      deadlineMinute: json['deadlineMinute'] as int? ?? 0,
      status: SubscriptionStatus.values.firstWhere(
        (s) => s.name == json['status'],
        orElse: () => SubscriptionStatus.active,
      ),
      remindersEnabled: json['remindersEnabled'] as bool? ?? true,
      offsets: ReminderOffset.values
          .where((o) => offsetNames.contains(o.name))
          .toSet(),
      billingUrl: json['billingUrl'] as String?,
      notes: json['notes'] as String?,
      keptRenewalDate: maybeDate('keptRenewalDate'),
      snoozedUntil: maybeDate('snoozedUntil'),
      cancellationConfirmedAt: maybeDate('cancellationConfirmedAt'),
      cancellationEvidenceNote: json['cancellationEvidenceNote'] as String?,
      notificationSlot: json['notificationSlot'] as int? ?? 0,
      createdAt: date('createdAt'),
      updatedAt: date('updatedAt'),
    );
  }
}
