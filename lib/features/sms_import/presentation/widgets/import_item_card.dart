import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/transaction.dart';
import '../../../../services/category_service.dart';
import '../../../../theme/app_theme.dart';
import '../../../../utils/helpers.dart';
import '../../../../widgets/ui_kit.dart';
import '../../domain/duplicate_detector.dart';
import '../../domain/import_item.dart';

String accountLabel(AccountType type) {
  switch (type) {
    case AccountType.cash:
      return 'Cash';
    case AccountType.card:
      return 'Card';
    case AccountType.bank:
      return 'Bank Account';
    case AccountType.other:
      return 'Other';
  }
}

/// Bank amounts are rupees whatever the app's display currency is.
String rupees(double amount) => Helpers.formatCurrency(amount, symbol: 'Rs.');

Color typeColor(TransactionType type) => switch (type) {
  TransactionType.income => AppColors.income,
  TransactionType.expense => AppColors.expense,
  TransactionType.transfer => AppColors.transfer,
};

/// Money in is marked +, money out −, and a transfer neither.
String signed(TransactionType type, String amount) => switch (type) {
  TransactionType.income => '+ $amount',
  TransactionType.expense => '− $amount',
  TransactionType.transfer => amount,
};

/// The time of day, or null when only the day is known.
String? timeOf(DateTime date) => date.hour == 0 && date.minute == 0
    ? null
    : DateFormat('h:mm a').format(date);

/// A message waiting to be added.
class ImportItemCard extends StatelessWidget {
  final ImportItem item;
  final VoidCallback onTap;
  final ValueChanged<bool> onSelected;

  const ImportItemCard({
    super.key,
    required this.item,
    required this.onTap,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final blocked = item.isBlocked;
    final ticked = !blocked && item.selected && item.problem == null;
    final amount = item.amount != null
        ? rupees(item.amount!)
        : '${item.message.currency} '
              '${Helpers.formatCurrencyCompact(item.message.amount)}';

    return EntryCard(
      type: item.type,
      category: item.category,
      title: item.title,
      subtitle: _subtitle(
        item.type,
        item.category,
        item.fromAccount,
        item.toAccount,
        item.accountType,
      ),
      detail: [?item.message.bank, ?timeOf(item.date)].join(' · '),
      amount: signed(item.type, amount),
      highlighted: ticked,
      faded: blocked,
      onTap: blocked ? null : onTap,
      trailing: blocked
          ? null
          : Checkbox(
              value: ticked,
              shape: const CircleBorder(),
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              // An incomplete item opens the editor instead of being ticked.
              onChanged: (value) =>
                  item.problem == null ? onSelected(value!) : onTap(),
              semanticLabel: 'Add ${item.title}',
            ),
      flags: [
        if (blocked)
          EntryFlag(
            Icons.check_circle_rounded,
            'Already added',
            AppColors.income,
          )
        else ...[
          if (item.problem != null)
            EntryFlag(
              Icons.error_outline_rounded,
              '${item.problem} - tap to fix',
              AppColors.expense,
            ),
          for (final warning in item.warnings)
            EntryFlag(
              item.duplicate.status == DuplicateStatus.none
                  ? Icons.info_outline_rounded
                  : Icons.copy_all_rounded,
              warning,
              AppColors.warning,
            ),
        ],
      ],
    );
  }
}

/// A transaction that bank message import has already saved.
class AddedEntryCard extends StatelessWidget {
  final Transaction transaction;
  final VoidCallback onTap;

  const AddedEntryCard({
    super.key,
    required this.transaction,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    return EntryCard(
      type: t.type,
      category: t.category,
      title: t.title,
      subtitle: _subtitle(
        t.type,
        t.category,
        t.fromAccount ?? '',
        t.toAccount ?? '',
        t.accountType,
      ),
      detail: timeOf(t.date) ?? '',
      amount: signed(t.type, rupees(t.amount)),
      onTap: onTap,
      trailing: Icon(
        Icons.check_circle_rounded,
        size: 20,
        color: AppColors.income,
        semanticLabel: 'Added',
      ),
    );
  }
}

/// A message the user took out of the list.
class RemovedEntryCard extends StatelessWidget {
  final ImportItem item;
  final VoidCallback onRestore;

  const RemovedEntryCard({
    super.key,
    required this.item,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final amount = item.amount != null
        ? rupees(item.amount!)
        : '${item.message.currency} '
              '${Helpers.formatCurrencyCompact(item.message.amount)}';
    return EntryCard(
      type: item.type,
      category: item.category,
      title: item.title,
      subtitle: _subtitle(
        item.type,
        item.category,
        item.fromAccount,
        item.toAccount,
      ),
      detail: [?item.message.bank, ?timeOf(item.date)].join(' · '),
      amount: signed(item.type, amount),
      faded: true,
      trailing: TextButton(
        onPressed: onRestore,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 32),
        ),
        child: const Text('Restore'),
      ),
    );
  }
}

String _subtitle(
  TransactionType type,
  String? category,
  String from,
  String to, [
  AccountType? account,
]) {
  if (type == TransactionType.transfer) {
    return 'Transfer · ${from.isEmpty ? '?' : from} → ${to.isEmpty ? '?' : to}';
  }
  return [
    category ?? 'No category',
    if (account != null) accountLabel(account),
  ].join(' · ');
}

/// The shared look of a bank message entry: a category tile, what it was, the
/// amount, and any notes underneath.
class EntryCard extends StatelessWidget {
  final TransactionType type;
  final String? category;
  final String title;
  final String subtitle;
  final String detail;
  final String amount;
  final Widget? trailing;
  final List<Widget> flags;
  final bool highlighted;
  final bool faded;
  final VoidCallback? onTap;

  const EntryCard({
    super.key,
    required this.type,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.amount,
    this.trailing,
    this.flags = const [],
    this.highlighted = false,
    this.faded = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = typeColor(type);
    final emoji = type == TransactionType.transfer
        ? ''
        : CategoryService.getCategoryEmoji(
            category,
            isIncome: type == TransactionType.income,
          );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
          side: BorderSide(
            color: highlighted
                ? AppColors.primary.withValues(alpha: 0.55)
                : AppColors.outline,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Opacity(
              opacity: faded ? 0.65 : 1,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppIconTile(
                    size: 42,
                    color: color.withValues(alpha: 0.13),
                    child: emoji.isEmpty
                        ? Icon(
                            type == TransactionType.transfer
                                ? Icons.swap_horiz_rounded
                                : Icons.receipt_long_rounded,
                            size: 21,
                            color: color,
                          )
                        : Text(emoji, style: const TextStyle(fontSize: 19)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.body(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppFonts.body(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (detail.isNotEmpty)
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppFonts.body(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ...flags,
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        amount,
                        style: AppFonts.money(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                      if (trailing != null) ...[
                        const SizedBox(height: 8),
                        trailing!,
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EntryFlag extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const EntryFlag(this.icon, this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: AppFonts.body(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
