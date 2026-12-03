import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';
import '../models/note.dart';

enum NoteSort { newest, oldest, recentlyEdited, title }

extension NoteSortLabel on NoteSort {
  String get label {
    switch (this) {
      case NoteSort.newest:
        return 'Newest first';
      case NoteSort.oldest:
        return 'Oldest first';
      case NoteSort.recentlyEdited:
        return 'Recently edited';
      case NoteSort.title:
        return 'Title A–Z';
    }
  }
}

class NoteSection {
  /// Null when the list is not grouped by date.
  final String? title;
  final List<Note> notes;
  const NoteSection(this.title, this.notes);
}

class NoteMonth {
  final DateTime month;
  final int count;
  const NoteMonth(this.month, this.count);
}

/// Search, filtering and grouping for the notes list. Kept free of widgets so
/// it can be tested.
class NoteOrganizer {
  static List<String> searchTerms(String query) => query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();

  /// Every term must appear in the title, the text or the written-out date, so
  /// "march rent" finds a note about rent made in March.
  static bool matches(Note note, List<String> terms) {
    if (terms.isEmpty) return true;
    final haystack = [
      note.title,
      note.content,
      DateFormat('d MMMM yyyy EEEE').format(note.createdAt),
    ].join('\n').toLowerCase();
    return terms.every(haystack.contains);
  }

  static bool isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  static List<Note> filter(
    List<Note> notes, {
    String query = '',
    DateTime? month,
    String? color,
  }) {
    final terms = searchTerms(query);
    return notes
        .where(
          (n) =>
              (month == null || isSameMonth(n.createdAt, month)) &&
              (color == null || n.color == color) &&
              matches(n, terms),
        )
        .toList();
  }

  /// Months that actually contain notes, newest first.
  static List<NoteMonth> months(List<Note> notes) {
    final counts = <DateTime, int>{};
    for (final note in notes) {
      final key = DateTime(note.createdAt.year, note.createdAt.month);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final keys = counts.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final key in keys) NoteMonth(key, counts[key]!)];
  }

  static List<NoteSection> sections(
    List<Note> notes,
    NoteSort sort,
    DateTime now,
  ) {
    if (notes.isEmpty) return const [];
    DateTime dateOf(Note n) =>
        sort == NoteSort.recentlyEdited ? n.updatedAt : n.createdAt;

    final sorted = [...notes];
    switch (sort) {
      case NoteSort.newest:
      case NoteSort.recentlyEdited:
        sorted.sort((a, b) => dateOf(b).compareTo(dateOf(a)));
      case NoteSort.oldest:
        sorted.sort((a, b) => dateOf(a).compareTo(dateOf(b)));
      case NoteSort.title:
        sorted.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
        return [NoteSection(null, sorted)];
    }

    final grouped = <String, List<Note>>{};
    for (final note in sorted) {
      grouped.putIfAbsent(sectionTitle(dateOf(note), now), () => []).add(note);
    }
    return [for (final e in grouped.entries) NoteSection(e.key, e.value)];
  }

  static int _daysFromToday(DateTime date, DateTime now) => DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

  static String sectionTitle(DateTime date, DateTime now) {
    final days = _daysFromToday(date, now);
    if (days > 0) return 'Upcoming';
    if (days == 0) return 'Today';
    if (days == -1) return 'Yesterday';
    return DateFormat('MMMM yyyy').format(date);
  }

  /// How long ago a note was dated, e.g. "3 months ago".
  static String relativeDay(DateTime date, DateTime now) {
    final days = _daysFromToday(date, now);
    if (days == 0) return 'Today';
    if (days == -1) return 'Yesterday';
    if (days == 1) return 'Tomorrow';
    final n = days.abs();
    final String span;
    if (n < 7) {
      span = '$n days';
    } else if (n < 30) {
      span = _plural(n ~/ 7, 'week');
    } else if (n < 365) {
      span = _plural((n ~/ 30).clamp(1, 11), 'month');
    } else {
      span = _plural(n ~/ 365, 'year');
    }
    return days < 0 ? '$span ago' : 'In $span';
  }

  static String _plural(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';

  /// Preview text that starts near the first search hit, so the reason a note
  /// matched is visible on its card.
  static String preview(String content, List<String> terms) {
    final flat = content.replaceAll(RegExp(r'\s*\n\s*'), '  ').trim();
    if (terms.isEmpty) return flat;
    final lower = flat.toLowerCase();
    var first = -1;
    for (final term in terms) {
      final at = lower.indexOf(term);
      if (at >= 0 && (first < 0 || at < first)) first = at;
    }
    if (first <= 60) return flat;
    var start = first - 30;
    final space = flat.indexOf(' ', start);
    if (space >= 0 && space < first) start = space + 1;
    return '…${flat.substring(start)}';
  }

  /// True when the title is just the first line of the text, as happens when
  /// the user did not type one.
  static bool hasDerivedTitle(Note note) =>
      note.content.trim().isNotEmpty &&
      note.title == titleFrom('', note.content);

  /// The text to show under the title, without repeating the title itself.
  static String bodyBelowTitle(Note note) {
    final content = note.content.trim();
    if (content == note.title) return '';
    if (content.startsWith('${note.title}\n')) {
      return content.substring(note.title.length).trim();
    }
    return content;
  }

  /// Title used when the user only wrote the note text.
  static String titleFrom(String title, String content) {
    final trimmed = title.trim();
    if (trimmed.isNotEmpty) return trimmed;
    final line = content.trim().split('\n').first.trim();
    if (line.characters.length <= 50) return line;
    return '${line.characters.take(50).toString().trimRight()}…';
  }
}
