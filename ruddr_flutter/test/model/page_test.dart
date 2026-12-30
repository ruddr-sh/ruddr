import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/standing.dart' show Standing;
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

/// Your resolve of note [note], from its card's head, closing your words
/// up to [upTo].
PageEntry yourResolveOf(String note, {required int upTo}) => PageEntry(
  kind: PageEntryKind.resolve,
  at: _at,
  note: note,
  upTo: upTo,
  byYou: true,
);

/// The draft for GitHub [id] in note [note], its agent's; or yours, [byYou];
/// or its agent's as [yourWord] says whose word it is.
PageEntry draftIn(
  String note,
  String id, {
  bool byYou = false,
  bool? yourWord,
}) => PageEntry(
  kind: PageEntryKind.draft,
  at: _at,
  id: id,
  note: note,
  words: 'It keeps nothing.',
  byYou: byYou,
  yourWord: yourWord,
);

/// Your discard of the draft for GitHub in note [note].
PageEntry discardIn(String note) =>
    PageEntry(kind: PageEntryKind.discard, at: _at, note: note);

/// Your Post of [note]'s draft for GitHub [sent].
PageEntry postOf(String note, {required String sent}) =>
    PageEntry(kind: PageEntryKind.posted, at: _at, note: note, sent: sent);

/// Its agent's own note [id] (S333), its thread's start.
PageEntry agentNoteOf(String id) =>
    PageEntry(kind: PageEntryKind.agentNote, at: _at, id: id);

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

/// Your read of note [note]'s replies up to [upTo].
PageEntry readOf(String note, {required int upTo}) =>
    PageEntry(kind: PageEntryKind.read, at: _at, note: note, upTo: upTo);

/// Page 1's v1 with [thread], [unread] naming the notes with a reply you
/// haven't read.
AgentPageView viewOf(List<PageEntry> thread, {required Set<String> unread}) =>
    AgentPageView(
      page: const PageId(1),
      version: 1,
      file: 'design/decisions/index.html',
      thread: thread,
      unread: unread,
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

  test("Given your note, its agent's reply and your read up to it, "
      'when the notes are read, '
      'then the read joins no thread.', () {
    final notes = pageNotesOf([
      noteOf('n1'),
      replyIn('n1', 'n2'),
      readOf('n1', upTo: 2),
    ]);

    expect(notes.single.thread.map((entry) => entry.kind), [
      PageEntryKind.note,
      PageEntryKind.reply,
    ]);
  });

  test("Given your note marked with a reply you haven't read, "
      "its agent's two replies and your read up to the first, "
      'when the notes are read, '
      "then the second reply alone is one you haven't read.", () {
    final notes = pageNotesOf(
      [
        noteOf('n1'),
        replyIn('n1', 'n2'),
        readOf('n1', upTo: 2),
        replyIn('n1', 'n3'),
      ],
      unread: {'n1'},
    );

    expect(notes.single.unreadReplies, ['n3']);
  });

  test("Given your note and its agent's reply, the note not marked, "
      'when the notes are read, '
      "then no reply in it is one you haven't read.", () {
    final notes = pageNotesOf([noteOf('n1'), replyIn('n1', 'n2')]);

    expect(notes.single.unreadReplies, isEmpty);
  });

  test("Given a view of your note with no reply you haven't read, "
      "when its agent's reply comes, "
      'then the note is marked.', () {
    final view = viewOf([noteOf('n1')], unread: {});

    expect(view.gained(replyIn('n1', 'n2')).unread, {'n1'});
  });

  test("Given a view of your note with its agent's reply unread, "
      'when your read up to that reply comes, '
      'then the mark is cleared.', () {
    final view = viewOf([noteOf('n1'), replyIn('n1', 'n2')], unread: {'n1'});

    expect(view.gained(readOf('n1', upTo: 2)).unread, isEmpty);
  });

  test("Given a view of your note with its agent's two replies unread, "
      'when a read up to the first comes, '
      'then the mark stays.', () {
    final view = viewOf(
      [noteOf('n1'), replyIn('n1', 'n2'), replyIn('n1', 'n3')],
      unread: {'n1'},
    );

    expect(view.gained(readOf('n1', upTo: 2)).unread, {'n1'});
  });

  test(
    'Given a view of your note on an issue, waiting to be sent, its words edited since you wrote it, '
    'when the note is told again as you first wrote it, its words on GitHub moved to 40, '
    'then it stands there with your edited words.',
    () {
      final view = viewOf([noteOf('n1')], unread: {}).gained(
        PageEntry(
          kind: PageEntryKind.edit,
          at: _at,
          edits: 'n1',
          words: 'Too hard for a first project?',
        ),
      );

      final told = view.gained(
        PageEntry(
          kind: PageEntryKind.note,
          at: _at,
          id: 'n1',
          note: 'n1',
          words: 'Too hard for real projects?',
          movedTo: 40,
        ),
      );

      expect(
        [for (final each in told.thread) (each.words, each.movedTo)],
        [('Too hard for a first project?', 40)],
      );
    },
  );

  test("Given a view of your note with its agent's reply unread, "
      'when your resolve of the note comes, '
      'then the mark is cleared.', () {
    final view = viewOf([noteOf('n1'), replyIn('n1', 'n2')], unread: {'n1'});

    expect(view.gained(yourResolveOf('n1', upTo: 1)).unread, isEmpty);
  });

  test("Given a view of your note with its agent's reply unread, "
      "when its agent's resolve of the note comes, "
      'then the mark stays.', () {
    final view = viewOf([noteOf('n1'), replyIn('n1', 'n2')], unread: {'n1'});

    expect(view.gained(resolveOf('n1', upTo: 1)).unread, {'n1'});
  });

  test(
    "Given your note marked with a reply you haven't read: its agent's reply, your resolve of the note, and its agent's reply after it, "
    'when the notes are read, '
    "then the reply after your resolve alone is one you haven't read.",
    () {
      final notes = pageNotesOf(
        [
          noteOf('n1'),
          replyIn('n1', 'n2'),
          yourResolveOf('n1', upTo: 1),
          replyIn('n1', 'n3'),
        ],
        unread: {'n1'},
      );

      expect(notes.single.unreadReplies, ['n3']);
    },
  );

  test(
    "Given your note marked with a reply you haven't read: its agent's reply, your write in the note's thread, and its agent's reply after it, "
    'when the notes are read, '
    "then the reply after your write alone is one you haven't read.",
    () {
      final notes = pageNotesOf(
        [
          noteOf('n1'),
          replyIn('n1', 'n2'),
          writeIn('n1', 'n3'),
          replyIn('n1', 'n4'),
        ],
        unread: {'n1'},
      );

      expect(notes.single.unreadReplies, ['n4']);
    },
  );

  test("Given a view of your note with its agent's reply unread, "
      "when your write in the note's thread comes, "
      'then the mark is cleared.', () {
    final view = viewOf([noteOf('n1'), replyIn('n1', 'n2')], unread: {'n1'});

    expect(view.gained(writeIn('n1', 'n3')).unread, isEmpty);
  });

  group("Given your note and its agent's reply,", () {
    late List<PageEntry> thread;

    setUp(() => thread = [noteOf('n1'), replyIn('n1', 'n2')]);

    test('when the notes are read, you having commented for GitHub after it, '
        'then the note is answered (A717).', () {
      final notes = pageNotesOf([...thread, draftIn('n1', 'n3', byYou: true)]);

      expect(notes.single.standing, Standing.answered);
    });

    test('when the notes are read, you having made it the draft, '
        'then the note is answered (A717).', () {
      final notes = pageNotesOf([
        ...thread,
        draftIn('n1', 'n3', yourWord: true),
      ]);

      expect(notes.single.standing, Standing.answered);
    });
  });

  group("Given your note and its agent's draft for GitHub in it,", () {
    late List<PageEntry> thread;

    setUp(() => thread = [noteOf('n1'), draftIn('n1', 'n2')]);

    test('when the notes are read, then the note waits on you (A717).', () {
      expect(pageNotesOf(thread).single.standing, Standing.waiting);
    });

    test('when the notes are read, you having edited the draft, '
        'then the note is answered (A717).', () {
      final notes = pageNotesOf([...thread, draftIn('n1', 'n3', byYou: true)]);

      expect(notes.single.standing, Standing.answered);
    });

    test('when the notes are read, you having discarded the draft, '
        'then the note is answered (A717).', () {
      final notes = pageNotesOf([...thread, discardIn('n1')]);

      expect(notes.single.standing, Standing.answered);
    });

    test('when the notes are read, you having posted the draft, '
        'then the note is answered (A717).', () {
      final notes = pageNotesOf([...thread, postOf('n1', sent: 'n2')]);

      expect(notes.single.standing, Standing.answered);
    });

    test(
      'when the notes are read, its agent having drafted another as you posted it, '
      'then the note waits on you (A717).',
      () {
        final notes = pageNotesOf([
          ...thread,
          draftIn('n1', 'n3'),
          postOf('n1', sent: 'n2'),
        ]);

        expect(notes.single.standing, Standing.waiting);
      },
    );

    test(
      'when the notes are read, your Undo having put the draft back as it stood, '
      'then the note waits on you (A717).',
      () {
        final notes = pageNotesOf([
          ...thread,
          discardIn('n1'),
          draftIn('n1', 'n3', yourWord: false),
        ]);

        expect(notes.single.standing, Standing.waiting);
      },
    );
  });

  test('Given your note its agent resolved, and your draft for GitHub in it, '
      'when the notes are read, you having edited the draft since, '
      'then the note stays resolved (A717).', () {
    final notes = pageNotesOf([
      noteOf('n1'),
      draftIn('n1', 'n2', byYou: true),
      resolveOf('n1', upTo: 1),
      draftIn('n1', 'n3', byYou: true),
    ]);

    expect(notes.single.standing, Standing.settled);
  });

  test(
    'Given a view of your note, whose comment for GitHub you posted, with your words after it, '
    "when the post is told again, naming GitHub's comment, "
    'then the thread holds it once, where and when it went, by that comment (A724).',
    () {
      final went = DateTime.utc(2026, 12, 29, 1, 44);
      PageEntry posted({required DateTime at, int? github}) => PageEntry(
        kind: PageEntryKind.posted,
        at: at,
        note: 'n1',
        sent: 'n2',
        github: github,
      );
      final view = viewOf([
        noteOf('n1'),
        draftIn('n1', 'n2', byYou: true),
        posted(at: went),
        writeIn('n1', 'n3'),
      ], unread: {});

      final told = view.gained(
        posted(at: DateTime.utc(2026, 12, 29, 2), github: 601),
      );

      expect(
        [
          for (final entry in told.thread)
            if (entry.kind == PageEntryKind.posted)
              (entry.kind, entry.at, entry.github)
            else
              entry.id,
        ],
        ['n1', 'n2', (PageEntryKind.posted, went, 601), 'n3'],
      );
    },
  );

  group("Given a view of your note with no reply you haven't read,", () {
    late AgentPageView view;

    setUp(() => view = viewOf([noteOf('n1')], unread: {}));

    test("when its agent's draft for GitHub in it comes, "
        'then the note is marked (A717).', () {
      expect(view.gained(draftIn('n1', 'n2')).unread, {'n1'});
    });

    test('when your comment for GitHub in it comes, '
        'then the note is not marked (A717).', () {
      final gained = view.gained(draftIn('n1', 'n2', byYou: true));

      expect(gained.unread, isEmpty);
    });

    test("when a draft you made of its agent's reply comes, "
        'then the note is not marked (A717).', () {
      final gained = view.gained(draftIn('n1', 'n2', yourWord: true));

      expect(gained.unread, isEmpty);
    });

    test("when its agent's draft your Undo put back comes, "
        'then the note is not marked (A717).', () {
      final gained = view.gained(draftIn('n1', 'n2', yourWord: false));

      expect(gained.unread, isEmpty);
    });
  });

  test(
    "Given a view of your note with its agent's reply and its draft for GitHub after it unread, "
    'when your read up to the reply comes, '
    'then the mark stays (A717).',
    () {
      final view = viewOf(
        [noteOf('n1'), replyIn('n1', 'n2'), draftIn('n1', 'n3')],
        unread: {'n1'},
      );

      expect(view.gained(readOf('n1', upTo: 2)).unread, {'n1'});
    },
  );

  test("Given its agent's own note you haven't read, "
      'when the notes are read with your resolve of it, '
      "then none of its words is one you haven't read.", () {
    final notes = pageNotesOf(
      [agentNoteOf('n1'), yourResolveOf('n1', upTo: 0)],
      unread: {'n1'},
    );

    expect(notes.single.unreadReplies, isEmpty);
  });
}
