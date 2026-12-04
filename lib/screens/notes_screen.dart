import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../core/router/app_router.dart';
import '../features/subscriptions/presentation/widgets/subscription_widgets.dart'
    show
        PillChip,
        PrimaryButton,
        SectionLabel,
        subscriptionInput,
        subscriptionText;
import '../models/note.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/constants.dart';
import '../utils/note_organizer.dart';
import '../widgets/note_card.dart';

class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  final _search = TextEditingController();
  NoteSort _sort = NoteSort.newest;

  /// Null shows every month.
  DateTime? _month;
  String? _color;

  /// Swiped-away notes stay hidden until storage has caught up.
  final _removed = <String>{};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _search.clear();
      _month = null;
      _color = null;
    });
  }

  Future<void> _delete(Note note) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _removed.add(note.id));
    await StorageService.deleteNote(note.id);
    showNoteDeleted(
      messenger,
      note,
      onRestored: () {
        if (mounted) setState(() => _removed.remove(note.id));
      },
    );
  }

  Future<void> _onAction(Note note, NoteAction action) async {
    switch (action) {
      case NoteAction.edit:
        context.goToEditNote(note);
      case NoteAction.copy:
        final messenger = ScaffoldMessenger.of(context);
        await Clipboard.setData(
          ClipboardData(
            text: [
              note.title,
              NoteOrganizer.bodyBelowTitle(note),
            ].where((t) => t.isNotEmpty).join('\n\n'),
          ),
        );
        messenger.showSnackBar(const SnackBar(content: Text('Note copied')));
      case NoteAction.delete:
        await _delete(note);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: StorageService.notesListenable(),
      builder: (context, box, _) {
        final all = StorageService.getAllNotes()
            .where((n) => !_removed.contains(n.id))
            .toList();
        final months = NoteOrganizer.months(all);
        final colors = [
          for (final c in AppConstants.noteColors)
            if (all.any((n) => n.color == c)) c,
        ];
        // Drop a filter whose last note has gone.
        if (_month != null && !months.any((m) => m.month == _month)) {
          _month = null;
        }
        if (_color != null && !colors.contains(_color)) _color = null;

        final terms = NoteOrganizer.searchTerms(_search.text);
        final visible = NoteOrganizer.filter(
          all,
          query: _search.text,
          month: _month,
          color: _color,
        );
        final sections = NoteOrganizer.sections(visible, _sort, DateTime.now());
        final filtered = terms.isNotEmpty || _month != null || _color != null;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: _appBar(all.length),
          body: SafeArea(
            top: false,
            bottom: false,
            child: all.isEmpty
                ? _emptyState()
                : Column(
                    children: [
                      _searchBar(colors),
                      _monthBar(months, all.length),
                      Expanded(
                        child: visible.isEmpty
                            ? _noResults()
                            : _list(sections, terms, filtered, visible.length),
                      ),
                    ],
                  ),
          ),
          // One add button: the empty state has its own.
          floatingActionButton: all.isEmpty
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => context.goToAddNote(),
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.onPrimary,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    'New note',
                    style: subscriptionText(
                      14,
                      weight: FontWeight.w600,
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
        );
      },
    );
  }

  PreferredSizeWidget _appBar(int count) {
    return AppBar(
      backgroundColor: AppColors.background,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      iconTheme: IconThemeData(color: AppColors.textPrimary),
      leading: IconButton(
        tooltip: 'Back',
        icon: Icon(Icons.arrow_back_rounded, color: AppColors.textPrimary),
        onPressed: () => context.pop(),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Notes', style: subscriptionText(20, weight: FontWeight.w700)),
          if (count > 0)
            Text(
              count == 1 ? '1 note' : '$count notes',
              style: subscriptionText(12, color: AppColors.textMuted),
            ),
        ],
      ),
    );
  }

  Widget _searchBar(List<String> colors) {
    final changed = _sort != NoteSort.newest || _color != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              style: subscriptionText(14),
              decoration:
                  subscriptionInput(
                    hint: 'Search all notes',
                    icon: Icons.search_rounded,
                  ).copyWith(
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                            onPressed: () => setState(_search.clear),
                          ),
                  ),
            ),
          ),
          const SizedBox(width: 10),
          Badge(
            isLabelVisible: changed,
            backgroundColor: AppColors.primary,
            smallSize: 10,
            child: IconButton.filledTonal(
              tooltip: 'Sort and filter',
              onPressed: () => _showSortSheet(colors),
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surface,
                minimumSize: const Size(52, 52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: Icon(Icons.tune_rounded, color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }

  /// Only months that contain notes are listed, so any old note is one tap away.
  Widget _monthBar(List<NoteMonth> months, int total) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        children: [
          PillChip(
            label: 'All  $total',
            selected: _month == null,
            onTap: () => setState(() => _month = null),
          ),
          for (final m in months)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: PillChip(
                label: '${DateFormat('MMM yyyy').format(m.month)}  ${m.count}',
                selected: _month == m.month,
                onTap: () =>
                    setState(() => _month = _month == m.month ? null : m.month),
              ),
            ),
        ],
      ),
    );
  }

  Widget _list(
    List<NoteSection> sections,
    List<String> terms,
    bool filtered,
    int count,
  ) {
    final rows = <Widget>[
      if (filtered)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 0, 0),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  count == 1 ? '1 note found' : '$count notes found',
                  style: subscriptionText(13, color: AppColors.textSecondary),
                ),
              ),
              TextButton(
                onPressed: _clearFilters,
                child: const Text('Show all'),
              ),
            ],
          ),
        ),
      for (final section in sections) ...[
        if (section.title != null) SectionLabel(section.title!),
        for (final note in section.notes) _row(note, terms),
      ],
    ];
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.fromLTRB(
        16,
        6,
        16,
        96 + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: rows.length,
      itemBuilder: (_, index) => rows[index],
    );
  }

  Widget _row(Note note, List<String> terms) {
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => _delete(note),
      background: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.only(right: 24),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppColors.expense,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      child: NoteCard(
        note: note,
        terms: terms,
        onTap: () => context.goToEditNote(note),
        onAction: (action) => _onAction(note, action),
      ),
    );
  }

  Future<void> _showSortSheet(List<String> colors) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (context, setSheetState) {
          void update(VoidCallback change) {
            setState(change);
            setSheetState(() {});
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SectionLabel('Sort by'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final sort in NoteSort.values)
                      PillChip(
                        label: sort.label,
                        selected: _sort == sort,
                        onTap: () => update(() => _sort = sort),
                      ),
                  ],
                ),
                if (colors.length > 1) ...[
                  const SizedBox(height: 12),
                  const SectionLabel('Colour'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PillChip(
                        label: 'Any',
                        selected: _color == null,
                        onTap: () => update(() => _color = null),
                      ),
                      for (final hex in colors)
                        NoteColorDot(
                          color: noteColor(hex),
                          selected: _color == hex,
                          onTap: () => update(() => _color = hex),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _noResults() {
    return _message(
      icon: Icons.search_off_rounded,
      title: 'No notes match',
      text: 'Try another word, or look through all your notes.',
      action: PrimaryButton(
        label: 'Show all notes',
        icon: Icons.list_rounded,
        onPressed: _clearFilters,
      ),
    );
  }

  Widget _emptyState() {
    return _message(
      icon: Icons.sticky_note_2_rounded,
      title: 'No notes yet',
      text:
          'Keep reminders, ideas and lists here. Everything you write stays in '
          'one searchable list.',
      action: PrimaryButton(
        label: 'Write your first note',
        icon: Icons.add_rounded,
        onPressed: () => context.goToAddNote(),
      ),
    );
  }

  Widget _message({
    required IconData icon,
    required String title,
    required String text,
    required Widget action,
  }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(32),
              ),
              child: Icon(icon, size: 44, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            Text(title, style: subscriptionText(20, weight: FontWeight.w700)),
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: subscriptionText(13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 24),
            action,
          ],
        ),
      ),
    );
  }
}
