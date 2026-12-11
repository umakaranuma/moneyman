import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';
import '../../../../core/router/app_router.dart';
import '../../../../models/transaction.dart';

enum _QuickAction { expense, income, subscription }

/// The home screen's add button: expense, income or subscription.
class AddTransactionFAB extends StatelessWidget {
  final VoidCallback? onSaved;

  const AddTransactionFAB({super.key, this.onSaved});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'add_transaction_fab',
      tooltip: 'Add',
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      shape: const CircleBorder(),
      onPressed: () => _choose(context),
      child: const Icon(Icons.add_rounded, size: 28),
    );
  }

  Future<void> _choose(BuildContext context) async {
    final action = await showModalBottomSheet<_QuickAction>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      builder: (sheet) {
        Widget tile(
          _QuickAction action,
          IconData icon,
          Color color,
          String label,
        ) => ListTile(
          leading: Icon(icon, color: color),
          title: Text(
            label,
            style: AppFonts.body(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          onTap: () => Navigator.pop(sheet, action),
        );

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              tile(
                _QuickAction.expense,
                Icons.remove_circle_outline_rounded,
                AppColors.expense,
                'Add expense',
              ),
              tile(
                _QuickAction.income,
                Icons.add_circle_outline_rounded,
                AppColors.income,
                'Add income',
              ),
              tile(
                _QuickAction.subscription,
                Icons.autorenew_rounded,
                AppColors.primary,
                'Add subscription',
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (action == null || !context.mounted) return;

    if (action == _QuickAction.subscription) {
      context.goToSubscriptionForm();
      return;
    }
    final result = await context.goToAddTransaction<bool>(
      type: action == _QuickAction.income
          ? TransactionType.income
          : TransactionType.expense,
    );
    if (result == true) onSaved?.call();
  }
}
