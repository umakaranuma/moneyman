import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../../core/router/app_router.dart';
import '../../../../services/notification_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../models/account.dart';
import '../../data/subscription_repository.dart';
import '../../domain/money.dart';
import '../../domain/subscription.dart';
import '../../domain/urgency.dart';
import '../widgets/subscription_widgets.dart';

enum _Filter { active, cancelled, expired }

enum _Sort { date, name, amount }

class SubscriptionsScreen extends StatefulWidget {
  const SubscriptionsScreen({super.key});

  @override
  State<SubscriptionsScreen> createState() => _SubscriptionsScreenState();
}

class _SubscriptionsScreenState extends State<SubscriptionsScreen>
    with WidgetsBindingObserver {
  _Filter _filter = _Filter.active;
  _Sort _sort = _Sort.date;
  final _search = TextEditingController();
  bool _notificationsAllowed = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermission();
  }

  Future<void> _checkPermission() async {
    final allowed = await NotificationService.hasNotificationPermission();
    if (mounted) setState(() => _notificationsAllowed = allowed);
  }

  Future<void> _enableNotifications() async {
    final granted = await NotificationService.requestNotificationPermission();
    if (!granted) await openAppSettings();
    await _checkPermission();
  }

  bool _matches(Subscription s, _Filter filter) => switch (filter) {
    _Filter.active =>
      s.status == SubscriptionStatus.active ||
          s.status == SubscriptionStatus.paused,
    _Filter.cancelled => s.status == SubscriptionStatus.cancelled,
    _Filter.expired => s.status == SubscriptionStatus.expired,
  };

  int _compare(Subscription a, Subscription b) {
    switch (_sort) {
      case _Sort.date:
        return a.nextRenewalDate.compareTo(b.nextRenewalDate);
      case _Sort.name:
        return a.displayName.toLowerCase().compareTo(
          b.displayName.toLowerCase(),
        );
      case _Sort.amount:
        // Grouped by currency first: amounts are only comparable within one.
        final byCurrency = a.currency.index.compareTo(b.currency.index);
        if (byCurrency != 0) return byCurrency;
        return (b.amountMinorUnits ?? -1).compareTo(a.amountMinorUnits ?? -1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Box>(
      valueListenable: SubscriptionRepository.listenable(),
      builder: (context, _, _) {
        final all = SubscriptionRepository.getAll();
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: subscriptionAppBar(
            'Subscriptions',
            actions: [
              IconButton(
                tooltip: 'Reminder settings',
                icon: const Icon(Icons.tune_rounded),
                onPressed: () => context.goToSubscriptionSettings(),
              ),
              const SizedBox(width: 4),
            ],
          ),
          // The empty state carries its own button, so only one is ever shown.
          floatingActionButton: all.isEmpty
              ? null
              : FloatingActionButton.extended(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  onPressed: () => context.goToSubscriptionForm(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add new'),
                ),
          body: SafeArea(
            top: false,
            child: all.isEmpty ? _emptyState() : _content(all),
          ),
        );
      },
    );
  }

  Widget _content(List<Subscription> all) {
    final now = DateTime.now();
    final attention =
        all.where((s) => SubscriptionSummary.needsAttention(s, now)).toList()
          ..sort(
            (a, b) => a.cancellationDeadline.compareTo(b.cancellationDeadline),
          );
    final query = _search.text.trim().toLowerCase();
    // Trials not already urgent get their own section, so none goes unnoticed.
    final trials = all
        .where(
          (s) =>
              s.isTrial &&
              s.status == SubscriptionStatus.active &&
              !SubscriptionSummary.needsAttention(s, now),
        )
        .toList();
    // Items already shown in a section above are not repeated below, unless the
    // user is searching.
    final highlighted = query.isEmpty
        ? {for (final s in attention) s.id, for (final s in trials) s.id}
        : <String>{};
    final matching = all
        .where(
          (s) =>
              _matches(s, _filter) &&
              (query.isEmpty || s.displayName.toLowerCase().contains(query)),
        )
        .toList();
    final visible =
        matching.where((s) => !highlighted.contains(s.id)).toList()
          ..sort(_compare);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      children: [
        _hero(all, attention.length, now),
        _recurringCost(all),
        if (!_notificationsAllowed) _permissionNotice(),
        if (attention.isNotEmpty) ...[
          const SectionLabel('Needs attention'),
          ...attention.map(_card),
        ],
        if (trials.isNotEmpty) ...[
          const SectionLabel('Free trials'),
          ...trials.map(_card),
        ],
        Column(
          key: const ValueKey('controls'),
          children: [
            const SectionLabel('Your list'),
            SegmentedPills<_Filter>(
              selected: _filter,
              onChanged: (v) => setState(() => _filter = v),
              options: [
                for (final (filter, label) in [
                  (_Filter.active, 'Active'),
                  (_Filter.cancelled, 'Cancelled'),
                  (_Filter.expired, 'Expired'),
                ])
                  (
                    filter,
                    '$label ${all.where((s) => _matches(s, filter)).length}',
                    null,
                  ),
              ],
            ),
            const SizedBox(height: 10),
            _searchRow(),
            const SizedBox(height: 12),
          ],
        ),
        if (visible.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: Text(
                matching.isEmpty
                    ? 'Nothing here yet'
                    : 'Everything here is listed above',
                textAlign: TextAlign.center,
                style: subscriptionText(13, color: AppColors.textMuted),
              ),
            ),
          )
        else
          ...visible.map(_card),
      ],
    );
  }

  Widget _card(Subscription s) => SubscriptionCard(
    key: ValueKey(s.id),
    subscription: s,
    onTap: () => context.goToSubscriptionDetail(s.id),
  );

  Widget _hero(List<Subscription> all, int attention, DateTime now) {
    final active = all
        .where((s) => s.status == SubscriptionStatus.active)
        .length;
    final exposure = SubscriptionSummary.upcomingExposure(all, now);
    final white = AppColors.onPrimary;
    final faded = white.withValues(alpha: 0.82);

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Renewing in the next 30 days',
            style: subscriptionText(13, color: faded),
          ),
          const SizedBox(height: 6),
          if (exposure.isEmpty)
            Text(
              'No charges expected',
              style: subscriptionText(
                22,
                weight: FontWeight.w700,
                color: white,
              ),
            )
          else
            for (final entry in exposure.entries)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  Money.format(entry.value, entry.key),
                  style: subscriptionText(
                    exposure.length == 1 ? 32 : 24,
                    weight: FontWeight.w800,
                    color: white,
                  ),
                ),
              ),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat('$active', 'Active'),
              const SizedBox(width: 10),
              _stat('$attention', 'Need attention'),
            ],
          ),
        ],
      ),
    );
  }

  /// What the paid subscriptions add up to over a month and a year.
  Widget _recurringCost(List<Subscription> all) {
    final costs = SubscriptionSummary.recurringCost(all);
    final trials = all
        .where((s) => s.isTrial && s.status == SubscriptionStatus.active)
        .length;
    if (costs.isEmpty) return const SizedBox.shrink();

    Widget column(String label, int amount, CurrencyType currency) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: subscriptionText(11, color: AppColors.textMuted),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              Money.format(amount, currency),
              style: subscriptionText(18, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    return SubscriptionPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recurring cost',
            style: subscriptionText(14, weight: FontWeight.w600),
          ),
          for (final entry in costs.entries) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                column('Per month', entry.value.monthly, entry.key),
                const SizedBox(width: 12),
                column('Per year', entry.value.yearly, entry.key),
              ],
            ),
          ],
          if (trials > 0) ...[
            const SizedBox(height: 8),
            Text(
              trials == 1
                  ? '1 free trial is not counted yet.'
                  : '$trials free trials are not counted yet.',
              style: subscriptionText(11, color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.onPrimary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: subscriptionText(
              18,
              weight: FontWeight.w700,
              color: AppColors.onPrimary,
            ),
          ),
          Text(label, style: subscriptionText(11, color: AppColors.onPrimary)),
        ],
      ),
    ),
  );

  Widget _permissionNotice() => SubscriptionPanel(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
    child: Row(
      children: [
        Icon(Icons.notifications_off_rounded, color: AppColors.warning),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Notifications are off, so reminders cannot appear.',
            style: subscriptionText(13),
          ),
        ),
        TextButton(onPressed: _enableNotifications, child: const Text('Enable')),
      ],
    ),
  );

  Widget _searchRow() => Row(
    children: [
      Expanded(
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          style: subscriptionText(14),
          decoration: subscriptionInput(
            hint: 'Search by name',
            icon: Icons.search_rounded,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(kControlRadius),
        child: PopupMenuButton<_Sort>(
          tooltip: 'Sort',
          icon: Icon(Icons.swap_vert_rounded, color: AppColors.textPrimary),
          padding: const EdgeInsets.all(14),
          initialValue: _sort,
          onSelected: (v) => setState(() => _sort = v),
          itemBuilder: (_) => const [
            PopupMenuItem(value: _Sort.date, child: Text('By date')),
            PopupMenuItem(value: _Sort.name, child: Text('By name')),
            PopupMenuItem(value: _Sort.amount, child: Text('By amount')),
          ],
        ),
      ),
    ],
  );

  Widget _emptyState() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(
                Icons.autorenew_rounded,
                size: 48,
                color: AppColors.onPrimary,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Never miss a renewal',
              textAlign: TextAlign.center,
              style: subscriptionText(22, weight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Subscriptions and packages in one place.',
              textAlign: TextAlign.center,
              style: subscriptionText(14, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            SubscriptionPanel(
              child: Column(
                children: [
                  _feature(
                    Icons.playlist_add_check_rounded,
                    'Track renewal and expiry dates',
                  ),
                  _feature(
                    Icons.notifications_active_rounded,
                    'Get reminded before the deadline',
                  ),
                  _feature(
                    Icons.open_in_new_rounded,
                    'Open the billing page to cancel yourself',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            PrimaryButton(
              label: 'Add new',
              icon: Icons.add_rounded,
              onPressed: () => context.goToSubscriptionForm(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feature(IconData icon, String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, size: 20, color: AppColors.primary),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: subscriptionText(14))),
      ],
    ),
  );
}
