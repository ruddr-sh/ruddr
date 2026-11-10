import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';

final _at = DateTime(2026, 11, 6, 14, 2);

/// Your note [note] on the Try it rule.
PageEntry noteOf(String note) => PageEntry(
  kind: PageEntryKind.note,
  at: _at,
  id: note,
  note: note,
  words: 'Too hard for real projects?',
  version: 1,
  path: '#rules > li:nth-child(3)',
  text: 'Try it opens that option in the App tab.',
  address: '#d-card',
);

/// Your words [id] in note [note].
PageEntry writeIn(String note, String id) => PageEntry(
  kind: PageEntryKind.write,
  at: _at,
  id: id,
  note: note,
  words: 'Add it',
);

/// The agent's reply [id] in note [note].
PageEntry replyIn(String note, String id) => PageEntry(
  kind: PageEntryKind.reply,
  at: _at,
  id: id,
  note: note,
  words: 'Should I add it as a question?',
);

/// The agent's resolve of note [note], given your words up to [upTo].
PageEntry resolveOf(String note, {required int upTo}) =>
    PageEntry(kind: PageEntryKind.resolve, at: _at, note: note, upTo: upTo);

/// Version [version]'s entry, answering [answers], its agent given your
/// words up to [upTo].
PageEntry versionOf(int version, List<String> answers, {required int upTo}) =>
    PageEntry(
      kind: PageEntryKind.version,
      at: _at,
      version: version,
      answers: answers,
      upTo: upTo,
    );

void main() {
  group('Given your note and a version that answers it,', () {
    late List<PageNote> notes;

    setUpAll(() {
      notes = pageNotesOf([
        noteOf('n1'),
        versionOf(2, ['n1'], upTo: 1),
      ]);
    });

    test('when the notes are read, then the note is resolved in v2.', () {
      expect(notes.single.resolvedIn, 2);
    });

    test(
      "when the notes are read, then the version's entry joins its thread.",
      () {
        expect(notes.single.thread.map((entry) => entry.kind), [
          PageEntryKind.note,
          PageEntryKind.version,
        ]);
      },
    );
  });

  test('Given your note answered by v2, and your words in it after v2, '
      'when the notes are read, '
      'then the note is open again.', () {
    final notes = pageNotesOf([
      noteOf('n1'),
      versionOf(2, ['n1'], upTo: 1),
      writeIn('n1', 'n2'),
    ]);

    expect(notes.single.open, isTrue);
  });

  test(
    'Given your note and your words in it, and v2 answering it with its agent given your note alone, '
    'when the notes are read, '
    'then the note stays open.',
    () {
      final notes = pageNotesOf([
        noteOf('n1'),
        writeIn('n1', 'n2'),
        versionOf(2, ['n1'], upTo: 1),
      ]);

      expect(notes.single.open, isTrue);
    },
  );

  test(
    'Given your note answered by v2, your words in it after v2, and v3 answering those, '
    'when the notes are read, '
    'then the note is resolved in v3.',
    () {
      final notes = pageNotesOf([
        noteOf('n1'),
        versionOf(2, ['n1'], upTo: 1),
        writeIn('n1', 'n2'),
        versionOf(3, ['n1'], upTo: 2),
      ]);

      expect(notes.single.resolvedIn, 3);
    },
  );

  test('Given your note its agent resolved with no version, '
      'when the notes are read, '
      'then the note is resolved, in none.', () {
    final notes = pageNotesOf([noteOf('n1'), resolveOf('n1', upTo: 1)]);

    expect(notes.single.resolvedIn, 0);
  });

  test("Given two notes and the agent's reply in the second, "
      'when the notes are read, '
      'then each holds its own thread, in the order they were written.', () {
    final notes = pageNotesOf([
      noteOf('n1'),
      noteOf('n2'),
      replyIn('n2', 'n3'),
    ]);

    expect(
      [for (final note in notes) (note.id, note.thread.length)],
      [('n1', 1), ('n2', 2)],
    );
  });

  test('Given a reply in a note the thread never held, '
      'when the notes are read, '
      'then it is left out.', () {
    final notes = pageNotesOf([noteOf('n1'), replyIn('n7', 'n2')]);

    expect(notes.single.thread, hasLength(1));
  });

  test('Given a path that ends on a button, '
      'when its tag is read, '
      'then it is button.', () {
    expect(
      tagOfPath('#desktop > div:nth-child(3) > button:nth-child(2)'),
      'button',
    );
  });

  test('Given a path that is an id alone, '
      'when its tag is read, '
      'then it has none.', () {
    expect(tagOfPath('#rule-tryit'), '');
  });
}
