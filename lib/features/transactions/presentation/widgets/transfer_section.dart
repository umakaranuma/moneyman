import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

/// Transfer-specific: From Account & To Account.
class TransferSection extends StatelessWidget {
  final String? fromAccount;
  final String? toAccount;
  final ValueChanged<String> onFromChanged;
  final ValueChanged<String> onToChanged;

  const TransferSection({
    super.key,
    required this.fromAccount,
    required this.toAccount,
    required this.onFromChanged,
    required this.onToChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: appCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._field(
            'From Account',
            'Enter from account',
            fromAccount,
            onFromChanged,
          ),
          const SizedBox(height: 14),
          ..._field('To Account', 'Enter to account', toAccount, onToChanged),
        ],
      ),
    );
  }

  List<Widget> _field(
    String label,
    String hint,
    String? value,
    ValueChanged<String> onChanged,
  ) {
    return [
      Text(
        label,
        style: AppFonts.body(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      const SizedBox(height: 6),
      TextFormField(
        initialValue: value,
        onChanged: onChanged,
        style: AppFonts.body(fontSize: 14, color: AppColors.textPrimary),
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 12,
          ),
        ),
      ),
    ];
  }
}
