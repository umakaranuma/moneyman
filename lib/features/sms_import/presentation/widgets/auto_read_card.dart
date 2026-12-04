import 'package:flutter/material.dart';

import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../data/sms_import_repository.dart';
import '../../services/sms_auto_read.dart';

String sendersText(int count) => count == 1 ? '1 sender' : '$count senders';

/// One line saying automatic reading is working, for the month overview.
class AutoReadStatus extends StatelessWidget {
  final SmsAutoRead auto;
  final VoidCallback onManage;

  const AutoReadStatus({super.key, required this.auto, required this.onManage});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(Icons.circle, size: 9, color: AppColors.income),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            auto.isReading
                ? 'Reading your bank SMS…'
                : 'Automatic reading on · '
                      '${sendersText(SmsImportRepository.senders.length)}',
            style: AppFonts.body(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
        TextButton(
          onPressed: onManage,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 32),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text('Senders'),
        ),
      ],
    );
  }
}

/// Offers automatic reading, or shows how it is going.
class AutoReadCard extends StatelessWidget {
  final SmsAutoRead auto;
  final VoidCallback onSetUp;
  final VoidCallback onCheck;
  final VoidCallback onTurnOff;

  const AutoReadCard({
    super.key,
    required this.auto,
    required this.onSetUp,
    required this.onCheck,
    required this.onTurnOff,
  });

  @override
  Widget build(BuildContext context) {
    final on = auto.isOn;
    final problem = on ? auto.problem : null;
    final senders = SmsImportRepository.senders.length;

    final title = !on
        ? 'Read bank SMS automatically'
        : switch (problem) {
            SmsReadProblem.permissionOff => 'SMS access is off',
            SmsReadProblem.failed => 'Could not read your SMS',
            null => 'Automatic reading is on',
          };
    final body = !on
        ? 'Finzo lists new transactions from your bank\'s SMS for you to check.'
        : switch (problem) {
            SmsReadProblem.permissionOff =>
              'Allow SMS again to keep finding bank messages.',
            SmsReadProblem.failed => 'Try again in a moment.',
            null => '${sendersText(senders)}, checked when you open Finzo.',
          };

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                problem == null
                    ? Icons.sms_outlined
                    : Icons.error_outline_rounded,
                size: 20,
                color: problem == null ? AppColors.primary : AppColors.warning,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppFonts.body(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (auto.isReading)
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: AppFonts.body(
              fontSize: 12.5,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 10),
          if (!on)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onSetUp,
                child: const Text('Turn on'),
              ),
            )
          else
            Wrap(
              spacing: 4,
              children: [
                if (problem == SmsReadProblem.permissionOff)
                  TextButton(onPressed: onSetUp, child: const Text('Allow'))
                else
                  TextButton(
                    onPressed: auto.isReading ? null : onCheck,
                    child: const Text('Check now'),
                  ),
                TextButton(onPressed: onSetUp, child: const Text('Senders')),
                TextButton(onPressed: onTurnOff, child: const Text('Turn off')),
              ],
            ),
        ],
      ),
    );
  }
}
