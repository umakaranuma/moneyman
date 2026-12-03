import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';
import '../widgets/subscription_widgets.dart';

class CancellationConfirmation {
  final DateTime confirmedOn;
  final String? evidenceNote;
  const CancellationConfirmation(this.confirmedOn, this.evidenceNote);
}

Future<CancellationConfirmation?> showCancelConfirmationSheet(
  BuildContext context,
  String name,
) {
  return showModalBottomSheet<CancellationConfirmation>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _CancelSheet(name: name),
  );
}

class _CancelSheet extends StatefulWidget {
  final String name;
  const _CancelSheet({required this.name});

  @override
  State<_CancelSheet> createState() => _CancelSheetState();
}

class _CancelSheetState extends State<_CancelSheet> {
  final _note = TextEditingController();
  DateTime _date = DateTime.now();
  bool _confirmed = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cancelled ${widget.name}?',
            style: subscriptionText(20, weight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Finzo cannot check this. Your provider\'s confirmation and your '
            'actual billing are what count.',
            style: subscriptionText(13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 16),
          SubscriptionPanel(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                CheckboxListTile(
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(
                    'I checked that auto-renewal is off',
                    style: subscriptionText(14),
                  ),
                  value: _confirmed,
                  onChanged: (v) => setState(() => _confirmed = v ?? false),
                ),
                ListTile(
                  leading: const Icon(Icons.event_rounded),
                  title: Text('Cancelled on', style: subscriptionText(14)),
                  trailing: Text(
                    subscriptionDateFormat.format(_date),
                    style: subscriptionText(13, weight: FontWeight.w600),
                  ),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => _date = picked);
                  },
                ),
              ],
            ),
          ),
          TextField(
            controller: _note,
            style: subscriptionText(14),
            decoration: subscriptionInput(
              hint: 'Evidence note (optional), e.g. email received',
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: 'Mark as cancelled',
            icon: Icons.check_rounded,
            onPressed: _confirmed
                ? () => Navigator.pop(
                    context,
                    CancellationConfirmation(
                      _date,
                      _note.text.trim().isEmpty ? null : _note.text.trim(),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
