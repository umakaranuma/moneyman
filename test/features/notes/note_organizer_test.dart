import 'package:flutter_test/flutter_test.dart';
import 'package:money_man/models/note.dart';
import 'package:money_man/utils/note_organizer.dart';

Note note(
  String id,
  DateTime created, {
  String title = 'Title',
  String content = '',
  DateTime? updated,
  String? color,
}) => Note(
  id: id,
  title: title,
  content: content,
  createdAt: created,
  updatedAt: updated ?? created,
  color: color,
);

void main() {
  final now = DateTime(2026, 12, 3, 10);
  final notes = [
    note('old', DateTime(2025, 3, 12), title: 'Rent', content: 'Pay landlord'),
    note('recent', DateTime(2026, 12, 3, 8), title: 'Groceries'),
    note('yesterday', DateTime(2026, 12, 2, 23), title: 'Call bank'),
    note(
      'october',
      DateTime(2026, 10, 5),
      title: 'Trip ideas',
      updated: DateTime(2026, 12, 3, 9),
      color: '#2563EB',
    ),
  ];

  List<String> ids(Iterable<Note> list) => [for (final n in list) n.id];

  test('without filters every note is listed, whatever its month', () {
    expect(NoteOrganizer.filter(notes), hasLength(4));
  });

  test('search covers title, text and date, and needs every word', () {
    expect(ids(NoteOrganizer.filter(notes, query: 'LANDLORD')), ['old']);
    expect(ids(NoteOrganizer.filter(notes, query: 'march rent')), ['old']);
    expect(ids(NoteOrganizer.filter(notes, query: 'october 2026')), [
      'october',
    ]);
    expect(NoteOrganizer.filter(notes, query: 'rent groceries'), isEmpty);
  });

  test('month and colour filters', () {
    expect(ids(NoteOrganizer.filter(notes, month: DateTime(2026, 12))), [
      'recent',
      'yesterday',
    ]);
    expect(ids(NoteOrganizer.filter(notes, color: '#2563EB')), ['october']);
  });

  test('only months with notes are offered, newest first', () {
    final months = NoteOrganizer.months(notes);
    expect(
      [for (final m in months) (m.month, m.count)],
      [
        (DateTime(2026, 12), 2),
        (DateTime(2026, 10), 1),
        (DateTime(2025, 3), 1),
      ],
    );
  });

  test('newest first groups under date headings', () {
    final sections = NoteOrganizer.sections(notes, NoteSort.newest, now);
    expect(
      [for (final s in sections) s.title],
      ['Today', 'Yesterday', 'October 2026', 'March 2025'],
    );
  });

  test('recently edited groups by the edit date', () {
    final sections = NoteOrganizer.sections(
      notes,
      NoteSort.recentlyEdited,
      now,
    );
    expect(sections.first.title, 'Today');
    expect(ids(sections.first.notes), ['october', 'recent']);
  });

  test('title order is one ungrouped list', () {
    final sections = NoteOrganizer.sections(notes, NoteSort.title, now);
    expect(sections.single.title, isNull);
    expect(ids(sections.single.notes), [
      'yesterday',
      'recent',
      'old',
      'october',
    ]);
  });

  test('relative dates', () {
    String ago(DateTime d) => NoteOrganizer.relativeDay(d, now);
    expect(ago(DateTime(2026, 12, 3, 23)), 'Today');
    expect(ago(DateTime(2026, 12, 2)), 'Yesterday');
    expect(ago(DateTime(2026, 11, 28)), '5 days ago');
    expect(ago(DateTime(2026, 11, 19)), '2 weeks ago');
    expect(ago(DateTime(2026, 10, 3)), '2 months ago');
    expect(ago(DateTime(2025, 3, 12)), '1 year ago');
    expect(ago(DateTime(2026, 12, 6)), 'In 3 days');
  });

  test('preview starts near a match deep in the text', () {
    final content = '${'filler ' * 30}needle at the end';
    final preview = NoteOrganizer.preview(content, ['needle']);
    expect(preview, startsWith('…'));
    expect(preview, contains('needle'));
    expect(preview.indexOf('needle'), lessThan(40));
    expect(
      NoteOrganizer.preview('line one\nline two', []),
      'line one  line two',
    );
  });

  test('a title taken from the text is not shown twice', () {
    final only = note('a', now, title: 'Pay bill', content: 'Pay bill');
    expect(NoteOrganizer.hasDerivedTitle(only), isTrue);
    expect(NoteOrganizer.bodyBelowTitle(only), '');

    final more = note('b', now, title: 'Pay bill', content: 'Pay bill\nToday');
    expect(NoteOrganizer.bodyBelowTitle(more), 'Today');

    final typed = note('c', now, title: 'Rent', content: 'Rental papers');
    expect(NoteOrganizer.hasDerivedTitle(typed), isFalse);
    expect(NoteOrganizer.bodyBelowTitle(typed), 'Rental papers');
  });

  test('a missing title is taken from the first line', () {
    expect(NoteOrganizer.titleFrom('  Mine ', 'body'), 'Mine');
    expect(NoteOrganizer.titleFrom('', 'First line\nSecond'), 'First line');
    expect(NoteOrganizer.titleFrom('', 'a' * 80), '${'a' * 50}…');
  });
}
