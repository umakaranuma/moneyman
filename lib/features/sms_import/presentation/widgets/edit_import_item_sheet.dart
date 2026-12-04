import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../models/transaction.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';
import '../../../transactions/presentation/bottom_sheets/account_picker_sheet.dart';
import '../../../transactions/presentation/bottom_sheets/category_picker_sheet.dart';
import '../../../transactions/presentation/bottom_sheets/date_time_picker_sheet.dart';
import '../../../transactions/presentation/widgets/transfer_section.dart';
import '../../domain/import_item.dart';
import '../../domain/import_suggester.dart';
import 'import_item_card.dart';

enum EditResult { done, remove }

/// Edits one review item. The item changes only when the user taps Done.
Future<EditResult?> showEditImportItemSheet(
  BuildContext context, {
  required ImportItem item,
  required ImportSuggester suggester,
}) => showModalBottomSheet<EditResult>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => _EditSheet(item: item, suggester: suggester),
);

class _EditSheet extends StatefulWidget {
  final ImportItem item;
  final ImportSuggester suggester;

  const _EditSheet({required this.item, required this.suggester});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  late final ImportItem _draft = widget.item.copy();
  late final _amount = TextEditingController(
    text: _draft.amount?.toStringAsFixed(2) ?? '',
  );
  late final _title = TextEditingController(text: _draft.title);
  late final _note = TextEditingController(text: _draft.note);

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _setType(TransactionType type) {
    if (type == _draft.type) return;
    setState(() {
      _draft.type = type;
      widget.suggester.applyCategory(_draft);
      if (type == TransactionType.transfer &&
          _draft.fromAccount.isEmpty &&
          _draft.toAccount.isEmpty) {
        final tail = _draft.message.accountTail;
        final own =
            '${_draft.message.bank ?? 'Bank'}${tail == null ? '' : ' ••$tail'}';
        if (widget.item.type == TransactionType.income) {
          _draft.toAccount = own;
        } else {
          _draft.fromAccount = own;
        }
      }
    });
  }

  void _pickCategory() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => CategoryPickerSheet(
        isIncome: _draft.type == TransactionType.income,
        selectedCategory: _draft.category,
        onSelected: (category, _) => setState(() {
          _draft.category = category;
          _draft.categorySource = CategorySource.user;
        }),
      ),
    );
  }

  void _pickAccount() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => AccountPickerSheet(
        selected: _draft.accountType,
        onSelected: (type) => setState(() => _draft.accountType = type),
      ),
    );
  }

  Future<void> _pickDate() async {
    var picked = _draft.date;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => DateTimePickerSheet(
        initialDateTime: _draft.date,
        onSelected: (date) => picked = DateTime(
          date.year,
          date.month,
          date.day,
          _draft.date.hour,
          _draft.date.minute,
        ),
      ),
    );
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => TimePickerSheet(
        initialDateTime: picked,
        onSelected: (time) => picked = DateTime(
          picked.year,
          picked.month,
          picked.day,
          time.hour,
          time.minute,
        ),
      ),
    );
    if (mounted) setState(() => _draft.date = picked);
  }

  void _done() {
    _draft.amount = double.tryParse(_amount.text.replaceAll(',', '').trim());
    _draft.title = _title.text.trim();
    _draft.note = _note.text.trim();
    widget.item.copyFrom(_draft);
    Navigator.pop(context, EditResult.done);
  }

  @override
  Widget build(BuildContext context) {
    final message = _draft.message;
    final isTransfer = _draft.type == TransactionType.transfer;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const AppSheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Check details',
                style: AppFonts.display(
                  fontSize: 17,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              children: [
                SegmentedButton<TransactionType>(
                  segments: const [
                    ButtonSegment(
                      value: TransactionType.expense,
                      label: Text('Expense'),
                    ),
                    ButtonSegment(
                      value: TransactionType.income,
                      label: Text('Income'),
                    ),
                    ButtonSegment(
                      value: TransactionType.transfer,
                      label: Text('Transfer'),
                    ),
                  ],
                  selected: {_draft.type},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) => _setType(value.single),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    prefixText: 'Rs. ',
                    helperText: message.isForeignCurrency
                        ? 'The message says ${message.currency} '
                              '${message.amount.toStringAsFixed(2)}. Enter what '
                              'it cost in rupees.'
                        : null,
                    helperMaxLines: 3,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                const SizedBox(height: 12),
                _Row(
                  label: 'Date',
                  value: DateFormat('d MMM yyyy, h:mm a').format(_draft.date),
                  onTap: _pickDate,
                ),
                if (isTransfer) ...[
                  const SizedBox(height: 12),
                  TransferSection(
                    fromAccount: _draft.fromAccount,
                    toAccount: _draft.toAccount,
                    onFromChanged: (v) => _draft.fromAccount = v,
                    onToChanged: (v) => _draft.toAccount = v,
                  ),
                ] else ...[
                  const SizedBox(height: 12),
                  _Row(
                    label: 'Category',
                    value: _draft.category ?? 'Choose',
                    onTap: _pickCategory,
                  ),
                ],
                const SizedBox(height: 12),
                _Row(
                  label: 'Account',
                  value: accountLabel(_draft.accountType),
                  onTap: _pickAccount,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _note,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Note'),
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Keep the message text'),
                  subtitle: const Text('Adds the original message to the note'),
                  value: _draft.keepOriginal,
                  onChanged: (v) => setState(() => _draft.keepOriginal = v),
                ),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: appCardDecoration(color: AppColors.fill),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Original message',
                        style: AppFonts.body(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        message.rawText,
                        style: AppFonts.body(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              12 + MediaQuery.paddingOf(context).bottom,
            ),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, EditResult.remove),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.expense,
                  ),
                  child: const Text('Remove'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _done,
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;

  const _Row({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.input),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.chevron_right_rounded, size: 20),
        ),
        child: Text(
          value,
          style: AppFonts.body(fontSize: 14, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
