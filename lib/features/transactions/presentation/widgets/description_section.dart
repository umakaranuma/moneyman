import 'package:flutter/material.dart';
import '../../../../theme/app_theme.dart';
import '../../../../widgets/ui_kit.dart';

/// Description (title) and note fields, with an optional footer block that
/// shares the same card (used for attachments).
class DescriptionSection extends StatelessWidget {
  final TextEditingController titleController;
  final TextEditingController noteController;
  final Color color;
  final Widget? footer;

  const DescriptionSection({
    super.key,
    required this.titleController,
    required this.noteController,
    required this.color,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _FieldLabel('Description', isRequired: true),
                TextFormField(
                  controller: titleController,
                  cursorColor: color,
                  style: AppFonts.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                  decoration: _decoration('What was this for?'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Description is required'
                      : null,
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Note'),
                TextFormField(
                  controller: noteController,
                  cursorColor: color,
                  style: AppFonts.body(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                  decoration: _decoration('Add a note'),
                  maxLines: 3,
                  minLines: 1,
                ),
              ],
            ),
          ),
          if (footer != null) ...[
            Divider(height: 1, color: AppColors.outline),
            footer!,
          ],
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final String text;
  final bool isRequired;

  const _FieldLabel(this.text, {this.isRequired = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          text: text,
          children: [
            if (isRequired)
              TextSpan(
                text: ' *',
                style: TextStyle(color: AppColors.error),
              ),
          ],
        ),
        style: AppFonts.body(
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
