import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../models/account.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../../data/provider_catalog.dart';
import '../../data/subscription_repository.dart';
import '../../domain/billing_cycle.dart';
import '../../domain/money.dart';
import '../../domain/subscription.dart';
import '../../services/subscription_service.dart';
import '../widgets/subscription_widgets.dart';

class SubscriptionFormScreen extends StatefulWidget {
  /// Null when adding.
  final String? subscriptionId;

  const SubscriptionFormScreen({super.key, this.subscriptionId});

  @override
  State<SubscriptionFormScreen> createState() => _SubscriptionFormScreenState();
}

class _SubscriptionFormScreenState extends State<SubscriptionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController();
  final _customDays = TextEditingController(text: '30');
  final _url = TextEditingController();
  final _notes = TextEditingController();

  Subscription? _existing;
  String _providerId = ProviderCatalog.customId;
  late CurrencyType _currency;
  late BillingCycleType _cycle;
  late DateTime _purchaseDate;
  late DateTime _renewalDate;
  late DateTime _deadlineDate;

  /// A free trial: the renewal date is the day the trial ends.
  bool _isTrial = false;

  /// False while the renewal date is still our suggestion.
  bool _renewalChosen = false;
  late TimeOfDay _deadlineTime;
  late bool _remindersEnabled;
  late Set<ReminderOffset> _offsets;
  bool _saving = false;
  bool _showMore = false;

  /// Cycle to return to when switching back from package to subscription.
  BillingCycleType _recurringCycle = BillingCycleType.monthly;

  bool get _isPackage => _cycle == BillingCycleType.oneTime;

  int? get _days => int.tryParse(_customDays.text.trim());

  @override
  void initState() {
    super.initState();
    final id = widget.subscriptionId;
    final s = id == null ? null : SubscriptionRepository.get(id);
    _existing = s;
    final today = BillingCycle.dateOnly(DateTime.now());
    _currency = s?.currency ?? SubscriptionRepository.defaultCurrency();
    _cycle = s?.cycle ?? BillingCycleType.monthly;
    _purchaseDate = s?.purchaseDate ?? today;
    _renewalDate = s?.nextRenewalDate ?? _suggestion();
    _renewalChosen = s != null;
    _deadlineDate = s == null
        ? _renewalDate
        : BillingCycle.dateOnly(s.cancellationDeadline);
    _deadlineTime = TimeOfDay(
      hour: s?.deadlineHour ?? SubscriptionRepository.defaultDeadlineHour(),
      minute:
          s?.deadlineMinute ?? SubscriptionRepository.defaultDeadlineMinute(),
    );
    _remindersEnabled = s?.remindersEnabled ?? true;
    _offsets = {...s?.offsets ?? SubscriptionRepository.defaultOffsets()};
    if (s != null) {
      _providerId = s.providerId;
      _isTrial = s.isTrial;
      _name.text = s.displayName;
      if (s.amountMinorUnits != null) {
        _price.text = Money.toInput(s.amountMinorUnits!, s.currency);
      }
      _customDays.text = '${s.customIntervalDays ?? 30}';
      _url.text = s.billingUrl ?? '';
      _notes.text = s.notes ?? '';
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _customDays.dispose();
    _url.dispose();
    _notes.dispose();
    super.dispose();
  }

  DateTime _suggestion() => _isTrial
      ? DateTime(
          _purchaseDate.year,
          _purchaseDate.month,
          _purchaseDate.day + 7,
        )
      : BillingCycle.suggestNextRenewal(
          _purchaseDate,
          _cycle,
          DateTime.now(),
          customDays: _days,
        );

  /// Keeps the suggested date and the deadline in step with the inputs.
  void _recalculate() {
    final lead = BillingCycle.daysBetween(_deadlineDate, _renewalDate);
    if (!_renewalChosen) _renewalDate = _suggestion();
    _deadlineDate = DateTime(
      _renewalDate.year,
      _renewalDate.month,
      _renewalDate.day - lead,
    );
  }

  void _selectProvider(SubscriptionProvider? provider) {
    setState(() => _applyProvider(provider));
  }

  void _applyProvider(SubscriptionProvider? provider) {
    final previous = ProviderCatalog.byId(_providerId);
    final replaceName =
        _name.text.trim().isEmpty || _name.text == previous?.name;
    _providerId = provider?.id ?? ProviderCatalog.customId;
    if (replaceName) _name.text = provider?.name ?? '';
    _url.text = provider?.billingUrl ?? '';
  }

  /// One form covers both kinds: a subscription renews, a package expires.
  void _setPackage(bool package) {
    if (package == _isPackage) return;
    setState(() {
      if (package) {
        _recurringCycle = _cycle;
        _cycle = BillingCycleType.oneTime;
        _isTrial = false;
      } else {
        _cycle = _recurringCycle;
      }
      final provider = ProviderCatalog.byId(_providerId);
      if (provider != null && _isPackageProvider(provider) != package) {
        _applyProvider(null);
      }
      _recalculate();
    });
  }

  bool _isPackageProvider(SubscriptionProvider p) =>
      p.defaultCycle == BillingCycleType.oneTime;

  Future<DateTime?> _pickDate(DateTime initial, {DateTime? last}) {
    // Converted records may hold dates outside the usual range, and the picker
    // requires the initial date to be inside it.
    final first = DateTime(2015);
    final end = last ?? DateTime(2100);
    return showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: initial.isBefore(first) ? initial : first,
      lastDate: initial.isAfter(end) ? initial : end,
    );
  }

  String? _validateUrl(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      return 'Enter a full https:// address';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) {
      if (_validateUrl(_url.text) != null) setState(() => _showMore = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check the highlighted fields')),
      );
      return;
    }
    setState(() => _saving = true);

    final now = DateTime.now();
    final old = _existing;
    final scheduleUnchanged =
        old != null &&
        old.cycle == _cycle &&
        old.customIntervalDays ==
            (_cycle == BillingCycleType.custom ? _days : null) &&
        BillingCycle.daysBetween(old.nextRenewalDate, _renewalDate) == 0;
    // A suggested date stays anchored to the purchase date, so a purchase on
    // the 31st does not drift to the 28th for good.
    final anchor = scheduleUnchanged
        ? old.anchorDate
        // After a trial, charges are counted from the day it ends.
        : (!_renewalChosen && !_isPackage && !_isTrial
              ? _purchaseDate
              : _renewalDate);
    final amount = _price.text.trim().isEmpty
        ? null
        : Money.parse(_price.text, _currency);
    String? text(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();

    final base =
        old ??
        Subscription(
          id: Helpers.generateId(),
          displayName: _name.text.trim(),
          currency: _currency,
          purchaseDate: _purchaseDate,
          cycle: _cycle,
          anchorDate: anchor,
          nextRenewalDate: _renewalDate,
          notificationSlot: SubscriptionRepository.nextNotificationSlot(),
          createdAt: now,
          updatedAt: now,
        );

    var status = base.status;
    final upcoming = BillingCycle.daysBetween(now, _renewalDate) >= 0;
    if (status == SubscriptionStatus.expired && upcoming) {
      status = SubscriptionStatus.active;
    }

    final subscription = base.copyWith(
      providerId: _providerId,
      displayName: _name.text.trim(),
      amountMinorUnits: amount,
      currency: _currency,
      purchaseDate: _purchaseDate,
      cycle: _cycle,
      customIntervalDays: _cycle == BillingCycleType.custom ? _days : null,
      isTrial: _isTrial,
      anchorDate: anchor,
      nextRenewalDate: _renewalDate,
      deadlineLeadDays: BillingCycle.daysBetween(_deadlineDate, _renewalDate),
      deadlineHour: _deadlineTime.hour,
      deadlineMinute: _deadlineTime.minute,
      status: status,
      remindersEnabled: _remindersEnabled,
      offsets: _offsets,
      billingUrl: text(_url),
      notes: text(_notes),
      keptRenewalDate: scheduleUnchanged ? old.keptRenewalDate : null,
      snoozedUntil: scheduleUnchanged ? old.snoozedUntil : null,
      updatedAt: now,
    );
    await SubscriptionService.save(subscription);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final adding = _existing == null;
    final noun = _isPackage ? 'package' : 'subscription';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: subscriptionAppBar(adding ? 'Add new' : 'Edit $noun'),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: PrimaryButton(
            label: adding ? 'Add $noun' : 'Save changes',
            icon: Icons.check_rounded,
            onPressed: _saving ? null : _save,
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._typeSection(),
              if (ProviderCatalog.all.isNotEmpty) ..._providerSection(),
              ..._detailsSection(),
              ..._datesSection(),
              ..._reminderSection(),
              _moreSection(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _typeSection() => [
    SegmentedPills<bool>(
      selected: _isPackage,
      onChanged: _setPackage,
      options: const [
        (false, 'Subscription', Icons.autorenew_rounded),
        (true, 'Package', Icons.inventory_2_rounded),
      ],
    ),
    Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
      child: Text(
        _isPackage
            ? 'Ends on its expiry date, like a data or prepaid package.'
            : 'Charges again automatically until you cancel it.',
        style: subscriptionText(12, color: AppColors.textMuted),
      ),
    ),
  ];

  List<Widget> _providerSection() {
    final providers = ProviderCatalog.all
        .where((p) => _isPackageProvider(p) == _isPackage)
        .toList();
    return [
      const SectionLabel('Provider'),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _providerTile(null),
            for (final p in providers) _providerTile(p),
          ],
        ),
      ),
      const SizedBox(height: 8),
    ];
  }

  Widget _providerTile(SubscriptionProvider? provider) {
    final id = provider?.id ?? ProviderCatalog.customId;
    final selected = _providerId == id;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected
              ? AppColors.primary.withValues(alpha: 0.14)
              : AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(kControlRadius),
            side: BorderSide(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(kControlRadius),
            onTap: () => _selectProvider(provider),
            child: SizedBox(
              width: 84,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 12,
                ),
                child: Column(
                  children: [
                    provider == null
                        ? Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Icon(
                              Icons.edit_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                          )
                        : ProviderAvatar(
                            name: provider.name,
                            isPackage: _isPackageProvider(provider),
                            size: 40,
                          ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 30,
                      child: Text(
                        provider?.name ?? 'Custom',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: subscriptionText(11, weight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _detailsSection() => [
    const SectionLabel('Details'),
    TextFormField(
      controller: _name,
      textCapitalization: TextCapitalization.words,
      style: subscriptionText(15),
      decoration: subscriptionInput(hint: 'Name', icon: Icons.label_rounded),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
    ),
    const SizedBox(height: 10),
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(kControlRadius), border: Border.all(color: AppColors.surfaceVariant),),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<CurrencyType>(
              value: _currency,
              dropdownColor: AppColors.surface,
              borderRadius: BorderRadius.circular(kControlRadius),
              style: subscriptionText(14, weight: FontWeight.w600),
              items: [
                for (final c in CurrencyType.values)
                  DropdownMenuItem(
                    value: c,
                    child: Text(c.name.toUpperCase()),
                  ),
              ],
              onChanged: (c) => setState(() => _currency = c!),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextFormField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: subscriptionText(18, weight: FontWeight.w700),
            decoration: subscriptionInput(
              hint: _isTrial ? 'Price after trial' : 'Price (optional)',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              return Money.parse(v, _currency) == null
                  ? 'Invalid amount'
                  : null;
            },
          ),
        ),
      ],
    ),
    if (!_isPackage) ...[
      const SizedBox(height: 14),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final type in BillingCycleType.values)
            if (type != BillingCycleType.oneTime)
              PillChip(
                label: type.label,
                selected: _cycle == type,
                onTap: () => setState(() {
                  _cycle = type;
                  _recalculate();
                }),
              ),
        ],
      ),
    ],
    if (_cycle == BillingCycleType.custom) ...[
      const SizedBox(height: 10),
      TextFormField(
        controller: _customDays,
        keyboardType: TextInputType.number,
        style: subscriptionText(15),
        decoration: subscriptionInput(
          hint: 'Repeats every (days)',
          icon: Icons.repeat_rounded,
        ),
        onChanged: (_) => setState(_recalculate),
        validator: (_) {
          final days = _days;
          return days == null || days < 1 || days > 3660
              ? 'Enter 1 to 3660 days'
              : null;
        },
      ),
    ],
    if (!_isPackage) ...[
      const SizedBox(height: 10),
      SubscriptionPanel(
        padding: EdgeInsets.zero,
        child: SwitchListTile(
          value: _isTrial,
          title: Text(
            'Free trial',
            style: subscriptionText(14, weight: FontWeight.w600),
          ),
          subtitle: Text(
            'Nothing is charged until the trial ends.',
            style: subscriptionText(12, color: AppColors.textMuted),
          ),
          onChanged: (v) => setState(() {
            _isTrial = v;
            _recalculate();
          }),
        ),
      ),
    ],
    const SizedBox(height: 8),
  ];

  void _setRenewalDate(DateTime picked) {
    final lead = BillingCycle.daysBetween(_deadlineDate, _renewalDate);
    _renewalChosen = true;
    _renewalDate = picked;
    _setLead(lead);
  }

  void _setLead(int days) {
    _deadlineDate = DateTime(
      _renewalDate.year,
      _renewalDate.month,
      _renewalDate.day - days,
    );
  }

  List<Widget> _datesSection() {
    final lead = BillingCycle.daysBetween(_deadlineDate, _renewalDate);
    const presets = [(0, 'Same day'), (1, '1 day before'), (3, '3 days before')];
    final isPreset = presets.any((p) => p.$1 == lead);
    return [
      const SectionLabel('Dates'),
      SubscriptionPanel(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            _row(
              Icons.play_circle_outline_rounded,
              _isPackage ? 'Activation date' : 'Start date',
              subscriptionDateFormat.format(_purchaseDate),
              () async {
                final picked = await _pickDate(
                  _purchaseDate,
                  last: DateTime.now(),
                );
                if (picked == null) return;
                setState(() {
                  _purchaseDate = picked;
                  _recalculate();
                });
              },
            ),
            _row(
              Icons.event_rounded,
              _isPackage
                  ? 'Expiry date'
                  : (_isTrial ? 'Trial ends' : 'Next renewal'),
              subscriptionDateFormat.format(_renewalDate),
              () async {
                final picked = await _pickDate(_renewalDate);
                if (picked != null) setState(() => _setRenewalDate(picked));
              },
              hint: _renewalChosen
                  ? null
                  : (_isTrial
                        ? '7 days assumed. Check your provider.'
                        : 'Estimate. Check your provider.'),
            ),
          ],
        ),
      ),
      SubscriptionPanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isPackage ? 'Act by' : 'Cancel by',
              style: subscriptionText(14, weight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              '${subscriptionDateFormat.format(_deadlineDate)} at '
              '${formatClock(_deadlineTime.hour, _deadlineTime.minute)}',
              style: subscriptionText(12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (days, label) in presets)
                  PillChip(
                    label: label,
                    selected: lead == days,
                    onTap: () => setState(() => _setLead(days)),
                  ),
                PillChip(
                  label: 'Pick date',
                  selected: !isPreset,
                  onTap: () async {
                    final picked = await _pickDate(
                      _deadlineDate,
                      last: _renewalDate,
                    );
                    if (picked != null) setState(() => _deadlineDate = picked);
                  },
                ),
                PillChip(
                  icon: Icons.access_time_rounded,
                  label: formatClock(_deadlineTime.hour, _deadlineTime.minute),
                  selected: false,
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: _deadlineTime,
                    );
                    if (picked != null) setState(() => _deadlineTime = picked);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _reminderSection() => [
    const SectionLabel('Reminders'),
    SubscriptionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Remind me before the deadline',
                  style: subscriptionText(14, weight: FontWeight.w600),
                ),
              ),
              Switch(
                value: _remindersEnabled,
                onChanged: (v) => setState(() => _remindersEnabled = v),
              ),
            ],
          ),
          if (_remindersEnabled) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final offset in ReminderOffset.values)
                  PillChip(
                    label: offset.label,
                    selected: _offsets.contains(offset),
                    onTap: () => setState(() {
                      _offsets.contains(offset)
                          ? _offsets.remove(offset)
                          : _offsets.add(offset);
                    }),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
  ];

  Widget _moreSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextButton.icon(
        onPressed: () => setState(() => _showMore = !_showMore),
        icon: Icon(
          _showMore ? Icons.expand_less_rounded : Icons.expand_more_rounded,
        ),
        label: Text(_showMore ? 'Hide link and notes' : 'Add link and notes'),
      ),
      // Kept in the tree while hidden so the fields are still validated.
      Visibility(
        visible: _showMore,
        maintainState: true,
        child: Column(
          children: [
            const SizedBox(height: 8),
            TextFormField(
              controller: _url,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: subscriptionText(14),
              decoration: subscriptionInput(
                hint: 'Billing page link (https://)',
                icon: Icons.link_rounded,
              ),
              validator: _validateUrl,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _notes,
              maxLines: 3,
              style: subscriptionText(14),
              decoration: subscriptionInput(hint: 'Notes'),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _row(
    IconData icon,
    String label,
    String value,
    VoidCallback onTap, {
    String? hint,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 22, color: AppColors.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: subscriptionText(14)),
                  if (hint != null)
                    Text(
                      hint,
                      style: subscriptionText(11, color: AppColors.warning),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(value, style: subscriptionText(14, weight: FontWeight.w600)),
            Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}
