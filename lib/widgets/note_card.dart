import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../features/subscriptions/presentation/widgets/subscription_widgets.dart'
    show kCardRadius, subscriptionText;
import '../models/note.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/note_organizer.dart';

Color noteColor(String? hex) {
  if (hex == null || hex.isEmpty) return AppColors.primary;
  final value = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
  return value == null ? AppColors.primary : Color(0xFF000000 | value);
}

enum NoteAction { edit, copy, delete }

/// Deleting is immediate; this offers the way back.
void showNoteDeleted(
  ScaffoldMessengerState messenger,
  Note note, {
  VoidCallback? onRestored,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Note deleted'),
        persist: false,
        duration: const Duration(seconds: 5),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await StorageService.addNote(note);
            onRestored?.call();
          },
        ),
      ),
    );
}

class NoteColorDot extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const NoteColorDot({
    super.key,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Note colour',
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: selected ? 34 : 28,
              height: selected ? 34 : 28,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.textPrimary : Colors.transparent,
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 18,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

class NoteCard extends StatelessWidget {
  final Note note;
  final VoidCallback onTap;
  final ValueChanged<NoteAction> onAction;

  /// Search terms to highlight.
  final List<String> terms;

  const NoteCard({
    super.key,
    required this.note,
    required this.onTap,
    required this.onAction,
    this.terms = const [],
  });

  @override
  Widget build(BuildContext context) {
    final color = noteColor(note.color);
    final now = DateTime.now();
    final preview = NoteOrganizer.preview(
      NoteOrganizer.bodyBelowTitle(note),
      terms,
    );
    final sameYear = note.createdAt.year == now.year;
    final date = DateFormat(
      sameYear ? 'd MMM, h:mm a' : 'd MMM yyyy',
    ).format(note.createdAt);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Color.alphaBlend(
          color.withValues(alpha: 0.07),
          AppColors.surface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(kCardRadius),
          side: BorderSide(color: color.withValues(alpha: 0.22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 4, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _highlighted(
                        note.title,
                        subscriptionText(16, weight: FontWeight.w600),
                        maxLines: 1,
                      ),
                    ),
                    _menu(),
                  ],
                ),
                if (preview.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(right: 12, bottom: 10),
                    child: _highlighted(
                      preview,
                      subscriptionText(
                        13,
                        color: AppColors.textSecondary,
                      ).copyWith(height: 1.5),
                      maxLines: 3,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_rounded,
                        size: 14,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          date,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: subscriptionText(
                            12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      Text(
                        NoteOrganizer.relativeDay(note.createdAt, now),
                        style: subscriptionText(
                          12,
                          weight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu() {
    PopupMenuItem<NoteAction> item(
      NoteAction value,
      IconData icon,
      String label,
    ) => PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 12),
          Text(label, style: subscriptionText(14)),
        ],
      ),
    );

    return PopupMenuButton<NoteAction>(
      tooltip: 'Note actions',
      icon: Icon(Icons.more_vert_rounded, size: 20, color: AppColors.textMuted),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      onSelected: onAction,
      itemBuilder: (_) => [
        item(NoteAction.edit, Icons.edit_rounded, 'Edit'),
        item(NoteAction.copy, Icons.copy_rounded, 'Copy text'),
        item(NoteAction.delete, Icons.delete_outline_rounded, 'Delete'),
      ],
    );
  }

  Widget _highlighted(String text, TextStyle style, {required int maxLines}) {
    final lower = text.toLowerCase();
    final spans = <TextSpan>[];
    var index = 0;
    // Lower-casing can change the length of rare characters; skip highlighting
    // then rather than slice at the wrong place.
    if (terms.isNotEmpty && lower.length == text.length) {
      while (index < text.length) {
        var start = -1;
        var length = 0;
        for (final term in terms) {
          final at = lower.indexOf(term, index);
          if (at >= 0 && (start < 0 || at < start)) {
            start = at;
            length = term.length;
          }
        }
        if (start < 0) break;
        spans.add(TextSpan(text: text.substring(index, start)));
        spans.add(
          TextSpan(
            text: text.substring(start, start + length),
            style: TextStyle(
              color: AppColors.textPrimary,
              backgroundColor: AppColors.primary.withValues(alpha: 0.32),
            ),
          ),
        );
        index = start + length;
      }
    }
    spans.add(TextSpan(text: text.substring(index)));
    return Text.rich(
      TextSpan(children: spans),
      style: style,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
    );
  }
}
