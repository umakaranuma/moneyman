import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';

/// Full-width primary save button.
class SaveTransactionButton extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;

  const SaveTransactionButton({
    super.key,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onTap,
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: AppColors.onPrimary,
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: const StadiumBorder(),
        ),
        child: const Text('Save Transaction'),
      ),
    );
  }
}
