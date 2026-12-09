import 'dart:io';

import 'package:ruddr_server/src/units/pinned_tests.dart';
import 'package:ruddr_server/src/units/review_worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart';

/// Which tests pinned to a decision a patch changes or drops (S373;
/// checks.md, check 5): a `test` or `testWidgets` whose description, or a
/// `group`'s it's in, names a decision's code in its parentheses, as
/// `(notes/p1 A)`, read in its file before the patch, as the blob its
/// `index` line names, or as HEAD has it for a file with none, and after
/// it; changed when its text, its groups' own code, their fixtures, setUp
/// and arguments after their body, or main's own code, changes beyond
/// spaces and comments, dropped when it goes, its description changes or
/// its file is renamed to no test file's name. A test added pins nothing
/// yet, and neither do a sibling group's code nor a helper outside main.
void main() {
  /// A test file of two groups: the first with a setUp, a test pinned to
  /// notes/p1 A and one pinned to none; the second pinned to pins/p2 B by
  /// its description, with one test.
  const before = '''
import 'package:test/test.dart';

void main() {
  group('Given a chat with two notes,', () {
    late List<String> notes;

    setUp(() {
      notes = ['a', 'b'];
    });

    test('when one is read, then one stays unread (notes/p1 A).', () {
      expect(notes.length - 1, 1);
    });

    test('when both are read, then none stays unread.', () {
      expect(notes.length - 2, 0);
    });
  });

  group('Given a pinned chat (pins/p2 B),', () {
    test('when it moves, then it stays first.', () {
      expect(1, 1);
    });
  });
}
''';

  group(
    'Given test/notes_test.dart committed, a group whose setUp makes two notes, with a test pinned to notes/p1 A and one pinned to none, '
    'and a group pinned to pins/p2 B with one test,',
    () {
      late String repository;

      setUp(() async {
        repository = await _committed(before);
      });

      test(
        'when a patch changes what the notes/p1 test expects, '
        'then it is changed, pinned to notes/p1.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              'expect(notes.length - 1, 1);',
              'expect(notes.length - 1, 2);',
            ),
          );

          expect(_read(changes), [
            (
              path: 'test/notes_test.dart',
              test:
                  'Given a chat with two notes,'
                  'when one is read, then one stays unread (notes/p1 A).',
              dropped: false,
              decisions: 'notes/p1',
            ),
          ]);
        },
      );

      test(
        'when a patch only breaks the notes/p1 test\'s lines and adds a comment to it, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              '      expect(notes.length - 1, 1);\n',
              '      // One of the two.\n'
                  '      expect(\n'
                  '        notes.length - 1,\n'
                  '        1,\n'
                  '      );\n',
            ),
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch drops the notes/p1 test, '
        'then it is dropped, pinned to notes/p1.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              "    test('when one is read, then one stays unread (notes/p1 A).', () {\n"
                  '      expect(notes.length - 1, 1);\n'
                  '    });\n\n',
              '',
            ),
          );

          expect(_read(changes), [
            (
              path: 'test/notes_test.dart',
              test:
                  'Given a chat with two notes,'
                  'when one is read, then one stays unread (notes/p1 A).',
              dropped: true,
              decisions: 'notes/p1',
            ),
          ]);
        },
      );

      test(
        'when a patch changes the words of the notes/p1 test\'s description, '
        'then it is dropped.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              'then one stays unread (notes/p1 A).',
              'then one stays unread, its mark kept (notes/p1 A).',
            ),
          );

          expect([for (final change in changes) change.dropped], [true]);
        },
      );

      test(
        'when a patch changes the first group\'s setUp, '
        'then the notes/p1 test alone is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              "notes = ['a', 'b'];",
              "notes = ['a', 'b', 'c'];",
            ),
          );

          expect(
            [for (final change in changes) (change.test, change.dropped)],
            [
              (
                'Given a chat with two notes,'
                    'when one is read, then one stays unread (notes/p1 A).',
                false,
              ),
            ],
          );
        },
      );

      test(
        'when a patch changes the test pinned to none, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              'expect(notes.length - 2, 0);',
              'expect(notes.length - 2, 1);',
            ),
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch changes the test of the group pinned to pins/p2 B, '
        'then that test is changed, pinned to pins/p2.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst('expect(1, 1);', 'expect(1, 2);'),
          );

          expect(_read(changes), [
            (
              path: 'test/notes_test.dart',
              test:
                  'Given a pinned chat (pins/p2 B),'
                  'when it moves, then it stays first.',
              dropped: false,
              decisions: 'pins/p2',
            ),
          ]);
        },
      );

      test(
        'when a patch adds a test to the group pinned to pins/p2 B, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              '      expect(1, 1);\n    });\n',
              '      expect(1, 1);\n    });\n\n'
                  "    test('when it is unpinned, then it moves down.', () {\n"
                  '      expect(2, 2);\n'
                  '    });\n',
            ),
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch skips the group of the notes/p1 test, '
        'then the notes/p1 test alone is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            before.replaceFirst(
              "    });\n  });\n\n  group('Given a pinned chat",
              "    });\n  }, skip: true);\n\n  group('Given a pinned chat",
            ),
          );

          expect(
            [
              for (final change in _read(changes))
                (change.dropped, change.decisions),
            ],
            [(false, 'notes/p1')],
          );
        },
      );

      test(
        'when a patch renames the file to test/notes.dart, alike to the byte, '
        'then both pinned tests are dropped, each pinned to its decision.',
        () async {
          final changes = await _renamedTo(repository, 'test/notes.dart');

          expect(
            [
              for (final change in _read(changes))
                (change.dropped, change.decisions),
            ],
            [(true, 'notes/p1'), (true, 'pins/p2')],
          );
        },
      );

      test(
        'when a patch renames the file to test/chat_notes_test.dart, alike to the byte, '
        'then no pinned test is changed.',
        () async {
          final changes = await _renamedTo(
            repository,
            'test/chat_notes_test.dart',
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch deletes the file, '
        'then both pinned tests are dropped, each pinned to its decision.',
        () async {
          final changes = await _changesTo(repository, null);

          expect(
            [
              for (final change in _read(changes))
                (change.dropped, change.decisions),
            ],
            [(true, 'notes/p1'), (true, 'pins/p2')],
          );
        },
      );
    },
  );

  test(
    'Given test/notes_test.dart committed with a test whose description names notes/p3 A in its words, outside parentheses, '
    'when a patch changes that test, '
    'then no pinned test is changed.',
    () async {
      final named = before.replaceFirst(
        'when both are read, then none stays unread.',
        'when notes/p3 A opens, then none stays unread.',
      );
      final repository = await _committed(named);

      final changes = await _changesTo(
        repository,
        named.replaceFirst(
          'expect(notes.length - 2, 0);',
          'expect(notes.length - 2, 1);',
        ),
      );

      expect(changes, isEmpty);
    },
  );

  test(
    'Given test/notes_test.dart committed with its notes/p1 A test expecting a string that reads like a test, '
    'when a patch changes what that string says, '
    'then the notes/p1 test alone is changed, no test read from the string.',
    () async {
      final quoted = before.replaceFirst(
        'expect(notes.length - 1, 1);',
        "expect('test(\\'x\\', () {', isNotEmpty);",
      );
      final repository = await _committed(quoted);

      final changes = await _changesTo(
        repository,
        quoted.replaceFirst("test(\\'x\\'", "test(\\'y\\'"),
      );

      expect(
        [for (final change in changes) change.test],
        [
          'Given a chat with two notes,'
              'when one is read, then one stays unread (notes/p1 A).',
        ],
      );
    },
  );

  test(
    'Given test/notes_test.dart committed with a test pinned to notes/p1 A, and a setUp in main that makes two notes, '
    'when a patch makes the setUp make one, '
    'then the notes/p1 test is changed.',
    () async {
      const inMain = """
import 'package:test/test.dart';

void main() {
  late List<String> notes;

  setUp(() {
    notes = ['a', 'b'];
  });

  test('when one is read, then one stays unread (notes/p1 A).', () {
    expect(notes.length - 1, 1);
  });
}
""";
      final repository = await _committed(inMain);

      final changes = await _changesTo(
        repository,
        inMain.replaceFirst("['a', 'b']", "['a']"),
      );

      expect(
        [for (final change in changes) change.decisions.single],
        [
          'notes/p1',
        ],
      );
    },
  );

  group(
    'Given test/notes_test.dart committed with a test pinned to notes/p1 A expecting the one-field record (\'a\',),',
    () {
      const record = """
import 'package:test/test.dart';

void main() {
  test('when one is read, then its note is kept (notes/p1 A).', () {
    expect(('a',), isNotNull);
  });
}
""";
      late String repository;

      setUp(() async {
        repository = await _committed(record);
      });

      test(
        "when a patch makes it expect ('a'), the string alone, "
        'then the notes/p1 test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            record.replaceFirst("('a',)", "('a')"),
          );

          expect(
            [for (final change in changes) change.decisions.single],
            [
              'notes/p1',
            ],
          );
        },
      );

      test(
        'when a patch writes its expect over lines, as dart format does, a comma closing its arguments, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            record.replaceFirst(
              "expect(('a',), isNotNull);",
              "expect(\n      ('a',),\n      isNotNull,\n    );",
            ),
          );

          expect(changes, isEmpty);
        },
      );
    },
  );

  test(
    "Given test/notes_test.dart committed with a test pinned to notes/p1 A keeping List.of(Zone.root.run<List<String>>(() => ['a'])), "
    'when a patch writes those calls over lines, a comma closing each one argument, as dart format does, '
    'then no pinned test is changed.',
    () async {
      const kept = """
import 'package:test/test.dart';

void main() {
  test('when one is read, then its note is kept (notes/p1 A).', () {
    expect(List.of(Zone.root.run<List<String>>(() => ['a'])), hasLength(1));
  });
}
""";
      final repository = await _committed(kept);

      final changes = await _changesTo(
        repository,
        kept.replaceFirst(
          "List.of(Zone.root.run<List<String>>(() => ['a']))",
          'List.of(\n'
              '        Zone.root.run<List<String>>(\n'
              "          () => ['a'],\n"
              '        ),\n'
              '      )',
        ),
      );

      expect(changes, isEmpty);
    },
  );

  group(
    'Given test/notes_test.dart committed, main counting 2 notes, a helper above main that reads the first, '
    'and a group of two unread notes with a test pinned to notes/p1 A, and a group of two read notes with a test pinned to none,',
    () {
      const scoped = '''
import 'package:test/test.dart';

/// The notes once the first is read.
List<bool> readFirst(List<bool> unread) => [false, ...unread.skip(1)];

void main() {
  const count = 2;

  group('Given a chat with two unread notes,', () {
    final unread = List.filled(count, true);

    test('when the first is read, then the other stays unread (notes/p1 A).', () {
      expect(readFirst(unread).last, isTrue);
    });
  });

  group('Given a chat with two read notes,', () {
    final unread = List.filled(count, false);

    test('when the first is read, then none is unread.', () {
      expect(readFirst(unread).contains(true), isFalse);
    });
  });
}
''';
      late String repository;

      setUp(() async {
        repository = await _committed(scoped);
      });

      test(
        'when a patch makes the notes of the notes/p1 test\'s group already read, '
        'then the notes/p1 test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            scoped.replaceFirst(
              'final unread = List.filled(count, true);',
              'final unread = List.filled(count, false);',
            ),
          );

          expect(_read(changes), [
            (
              path: 'test/notes_test.dart',
              test:
                  'Given a chat with two unread notes,'
                  'when the first is read, then the other stays unread (notes/p1 A).',
              dropped: false,
              decisions: 'notes/p1',
            ),
          ]);
        },
      );

      test(
        'when a patch makes main count 1 note, '
        'then the notes/p1 test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            scoped.replaceFirst('const count = 2;', 'const count = 1;'),
          );

          expect(
            [for (final change in changes) change.decisions.single],
            ['notes/p1'],
          );
        },
      );

      test(
        'when a patch makes the notes of the other group unread, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            scoped.replaceFirst(
              'final unread = List.filled(count, false);',
              'final unread = List.filled(count, true);',
            ),
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch adds a group beside the two in main, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            scoped.replaceFirst(
              '  });\n}\n',
              '  });\n\n'
                  "  group('Given a chat with no notes,', () {\n"
                  "    test('when none is read, then none is unread.', () {\n"
                  '      expect(readFirst([]).isEmpty, isFalse);\n'
                  '    });\n'
                  '  });\n'
                  '}\n',
            ),
          );

          expect(changes, isEmpty);
        },
      );

      test(
        'when a patch changes the helper above main, mechanics the test skill keeps out of a scenario, '
        'then no pinned test is changed.',
        () async {
          final changes = await _changesTo(
            repository,
            scoped.replaceFirst(
              '[false, ...unread.skip(1)]',
              '[false, ...unread.skip(1).map((each) => each)]',
            ),
          );

          expect(changes, isEmpty);
        },
      );
    },
  );

  test(
    'Given a repository that has never had test/new_test.dart, '
    'when a patch adds it with a test pinned to notes/p1 A, '
    'then no pinned test is changed.',
    () async {
      final repository = await _committed(before);
      await File('$repository/test/new_test.dart').writeAsString(before);
      await _git(repository, ['add', '-N', 'test/new_test.dart']);
      final patch = await _git(repository, ['diff']);
      final worktrees = ReviewWorktrees(environment: scratchGit);

      final changes = await pinnedChangesOf(
        patch,
        (blob) => worktrees.blobOf(repository, blob),
      );

      expect(changes, isEmpty);
    },
  );

  test(
    "Given a patch of test/notes_test.dart whose blob before it the repository hasn't, "
    'when its pinned tests are read, '
    'then the read fails, naming the file and the blob.',
    () async {
      final repository = await _committed(before);
      const patch =
          'diff --git a/test/notes_test.dart b/test/notes_test.dart\n'
          'index 1234567..89abcde 100644\n'
          '--- a/test/notes_test.dart\n'
          '+++ b/test/notes_test.dart\n'
          '@@ -1 +1 @@\n'
          '-a\n'
          '+b\n';
      final worktrees = ReviewWorktrees(environment: scratchGit);

      final read = pinnedChangesOf(
        patch,
        (blob) => worktrees.blobOf(repository, blob),
      );

      await expectLater(
        read,
        throwsA(
          isA<PinnedTestsException>().having(
            (error) => error.message,
            'message',
            "test/notes_test.dart before the patch, blob 1234567, isn't in "
                'the repository',
          ),
        ),
      );
    },
  );
}

/// [changes], each with its decisions as one text, so two read alike
/// compare equal (mechanics only).
List<({String path, String test, bool dropped, String decisions})> _read(
  List<PinnedChange> changes,
) => [
  for (final change in changes)
    (
      path: change.path,
      test: change.test,
      dropped: change.dropped,
      decisions: change.decisions.join(', '),
    ),
];

/// A repository whose one commit after its first holds
/// test/notes_test.dart with [text] (mechanics only).
Future<String> _committed(String text) async {
  final repository = await gitRepository();
  await Directory('$repository/test').create();
  await File('$repository/test/notes_test.dart').writeAsString(text);
  await _git(repository, ['add', '-A']);
  await _git(repository, [
    '-c',
    'user.name=Test',
    '-c',
    'user.email=test@example.com',
    'commit',
    '-q',
    '-m',
    'Notes tests',
  ]);
  return repository;
}

/// The pinned tests that a patch of [repository] changes or drops, the
/// patch taking test/notes_test.dart to [after], or deleting it with
/// null; the file is put back after (mechanics only).
Future<List<PinnedChange>> _changesTo(String repository, String? after) async {
  final file = File('$repository/test/notes_test.dart');
  if (after == null) {
    await file.delete();
  } else {
    await file.writeAsString(after);
  }
  final patch = await _git(repository, ['diff']);
  await _git(repository, ['checkout', '--', 'test/notes_test.dart']);
  final worktrees = ReviewWorktrees(environment: scratchGit);
  return pinnedChangesOf(patch, (blob) => worktrees.blobOf(repository, blob));
}

/// The pinned tests that a patch of [repository] changes or drops, the
/// patch renaming test/notes_test.dart to [path], its text alike to the
/// byte, as git writes it, with no `index` line; the rename is taken back
/// after (mechanics only).
Future<List<PinnedChange>> _renamedTo(String repository, String path) async {
  await _git(repository, ['mv', 'test/notes_test.dart', path]);
  final patch = await _git(repository, ['diff', '--cached', '-M']);
  await _git(repository, ['mv', path, 'test/notes_test.dart']);
  final worktrees = ReviewWorktrees(environment: scratchGit);
  return pinnedChangesOf(patch, (blob) => worktrees.blobOf(repository, blob));
}

/// What git prints in [repository] for [args]; throws [StateError] when it
/// fails (mechanics only).
Future<String> _git(String repository, List<String> args) async {
  final result = await Process.run('git', [
    '-C',
    repository,
    ...args,
  ], environment: scratchGit);
  if (result.exitCode != 0) throw StateError('${result.stderr}');
  return '${result.stdout}';
}
