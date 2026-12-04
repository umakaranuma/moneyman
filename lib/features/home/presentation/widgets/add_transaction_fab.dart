import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';
import '../../../../core/router/app_router.dart';

class AddTransactionFAB extends StatelessWidget {
  final VoidCallback? onSaved;

  const AddTransactionFAB({super.key, this.onSaved});

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'add_transaction_fab',
      tooltip: 'Add transaction',
      backgroundColor: AppColors.primary,
      foregroundColor: AppColors.onPrimary,
      shape: const CircleBorder(),
      onPressed: () async {
        final result = await context.goToAddTransaction<bool>();
        if (result == true && onSaved != null) {
          onSaved!();
        }
      },
      child: const Icon(Icons.add_rounded, size: 28),
    );
  }
}
