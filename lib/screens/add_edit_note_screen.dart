import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../features/subscriptions/presentation/widgets/subscription_widgets.dart'
    show PillChip, PrimaryButton, subscriptionText;
import '../models/note.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/note_organizer.dart';
import '../widgets/note_card.dart';

enum _LeaveChoice { save, discard }

class AddEditNoteScreen extends StatefulWidget {
  final Note? note;

  const AddEditNoteScreen({super.key, this.note});

  @override
  State<AddEditNoteScreen> createState() => _AddEditNoteScreenState();
}

class _AddEditNoteScreenState extends State<AddEditNoteScreen> {
  late final TextEditingController _title;
  late final TextEditingController _content;
  late final String _originalTitle;
  late final DateTime _originalDate;
  late DateTime _date;
  String? _color;
  bool _saving = false;

  bool get _isEditing => widget.note != null;

  bool get _hasChanges {
    final note = widget.note;
    if (note == null) {
      return _title.text.trim().isNotEmpty || _content.text.trim().isNotEmpty;
    }
    return _title.text != _originalTitle ||
        _content.text != note.content ||
        _color != note.color ||
        _date != _originalDate;
  }

  @override
  void initState() {
    super.initState();
    final note = widget.note;
    // A title taken from the text stays blank here; saving derives it again.
    _originalTitle = note == null || NoteOrganizer.hasDerivedTitle(note)
        ? ''
        : note.title;
    _title = TextEditingController(text: _originalTitle);
    _content = TextEditingController(text: note?.content);
    _color = note == null ? AppConstants.noteColors.first : note.color;
    _originalDate = note?.createdAt ?? DateTime.now();
    _date = _originalDate;
    // Keeps the unsaved-changes guard current while typing.
    _title.addListener(_onTyped);
    _content.addListener(_onTyped);
  }

  void _onTyped() => setState(() {});

  @override
  void dispose() {
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime() async {
    FocusScope.of(context).unfocus();
    var first = DateTime(2000);
    var last = DateTime.now().add(const Duration(days: 3650));
    if (_date.isBefore(first)) first = _date;
    if (_date.isAfter(last)) last = _date;

    final day = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: first,
      lastDate: last,
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (!mounted) return;
    final clock = time ?? TimeOfDay.fromDateTime(_date);
    final picked = DateTime(
      day.year,
      day.month,
      day.day,
      clock.hour,
      clock.minute,
    );
    final unchanged =
        picked ==
        DateTime(
          _originalDate.year,
          _originalDate.month,
          _originalDate.day,
          _originalDate.hour,
          _originalDate.minute,
        );
    setState(() => _date = unchanged ? _originalDate : picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _title.text.trim();
    final content = _content.text.trim();
    if (title.isEmpty && content.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write something before saving')),
      );
      return;
    }
    _saving = true;
    final note = Note(
      id: widget.note?.id ?? Helpers.generateId(),
      title: NoteOrganizer.titleFrom(title, content),
      content: content,
      createdAt: _date,
      updatedAt: DateTime.now(),
      color: _color,
    );
    if (_isEditing) {
      await StorageService.updateNote(note);
    } else {
      await StorageService.addNote(note);
    }
    if (mounted) context.pop(true);
  }

  Future<void> _delete() async {
    final note = widget.note!;
    final messenger = ScaffoldMessenger.of(context);
    await StorageService.deleteNote(note.id);
    if (mounted) context.pop(true);
    showNoteDeleted(messenger, note);
  }

  Future<void> _confirmLeave() async {
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        title: Text(
          'Save changes?',
          style: subscriptionText(18, weight: FontWeight.w700),
        ),
        content: Text(
          'This note has changes that are not saved yet.',
          style: subscriptionText(14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.discard),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.save),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    // Tapping outside the dialog keeps editing.
    if (!mounted || choice == null) return;
    if (choice == _LeaveChoice.save) {
      await _save();
    } else {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = noteColor(_color);
    final background = Color.alphaBlend(
      accent.withValues(alpha: 0.05),
      AppColors.background,
    );

    return PopScope(
      canPop: !_hasChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: background,
        appBar: AppBar(
          backgroundColor: background,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          leading: IconButton(
            tooltip: 'Back',
            icon: Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
            onPressed: () => Navigator.maybePop(context),
          ),
          title: Text(
            _isEditing ? 'Edit note' : 'New note',
            style: subscriptionText(20, weight: FontWeight.w700),
          ),
          actions: [
            if (_isEditing)
              IconButton(
                tooltip: 'Delete note',
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.textSecondary,
                ),
                onPressed: _delete,
              ),
            const SizedBox(width: 4),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _editor(accent)),
              _bottomBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _editor(Color accent) {
    InputDecoration plain(String hint, TextStyle style) => InputDecoration(
      hintText: hint,
      hintStyle: style.copyWith(color: AppColors.textMuted),
      filled: false,
      isCollapsed: true,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    );
    final titleStyle = subscriptionText(24, weight: FontWeight.w700);
    final bodyStyle = subscriptionText(15).copyWith(height: 1.6);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PillChip(
            label: DateFormat('EEE, d MMM yyyy · h:mm a').format(_date),
            icon: Icons.event_rounded,
            selected: false,
            onTap: _pickDateTime,
          ),
          if (_isEditing)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Last edited '
                '${DateFormat('d MMM yyyy').format(widget.note!.updatedAt)}',
                style: subscriptionText(11, color: AppColors.textMuted),
              ),
            ),
          const SizedBox(height: 18),
          TextField(
            controller: _title,
            style: titleStyle,
            cursorColor: accent,
            minLines: 1,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            decoration: plain('Title', titleStyle),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: TextField(
              controller: _content,
              style: bodyStyle,
              cursorColor: accent,
              autofocus: !_isEditing,
              expands: true,
              maxLines: null,
              textAlignVertical: TextAlignVertical.top,
              textCapitalization: TextCapitalization.sentences,
              keyboardType: TextInputType.multiline,
              decoration: plain('Start writing…', bodyStyle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    final colors = [
      ...AppConstants.noteColors,
      if (_color != null && !AppConstants.noteColors.contains(_color)) _color!,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final hex in colors)
                  NoteColorDot(
                    color: noteColor(hex),
                    selected: _color == hex,
                    onTap: () => setState(() => _color = hex),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Save note',
            icon: Icons.check_rounded,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
