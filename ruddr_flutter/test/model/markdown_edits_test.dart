import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';

// Your changes to a Markdown page where you read it (docs.md, *Read, Edit,
// Markdown*; A268): each a change of the version's lines, a block's or what
// you typed in the whole Markdown, none over another, which Save sends as
// S408 takes them.

/// A version's text: a heading, a paragraph and a list of two items.
const v1 = '''
# Decisions

A decision opens from its chat's card.

- The card opens the decision.
- Needs you is what blocks.
''';

/// The file as Save writes it over [v1]: each change of [edits] in the place of the
/// lines of [v1] that it names.
String _writes(MarkdownEdits edits) {
  final lines = MarkdownEdits.linesOf(v1);
  for (final MarkdownEdit(:from, :to, lines: put) in edits.pending.reversed) {
    lines.replaceRange(from - 1, to, put);
  }
  return lines.join('\n');
}

void main() {
  group('Given v1, six lines, with no change,', () {
    late MarkdownEdits edits;

    setUp(() {
      edits = MarkdownEdits.of(1, v1);
    });

    test('when its paragraph, line 3, is made two lines, '
        'then it is one change of line 3, its two lines.', () {
      final changed = edits.replaced(3, 3, [
        "A decision opens from its chat's card,",
        'or from its row.',
      ]);

      expect(changed.changes, [
        const MarkdownEdit(
          from: 3,
          to: 3,
          lines: ["A decision opens from its chat's card,", 'or from its row.'],
        ),
      ]);
    });

    test('when its paragraph is made as it was, '
        'then it has no change.', () {
      final changed = edits.replaced(3, 3, [
        "A decision opens from its chat's card.",
      ]);

      expect(changed.changes, isEmpty);
    });

    test(
      'when a line is added after line 3, then another just above it, '
      'then it is one change adding both before line 4, the second first.',
      () {
        final changed = edits.replaced(4, 3, ['A line.']).replaced(4, 3, [
          'Another line.',
        ]);

        expect(changed.changes, [
          const MarkdownEdit(
            from: 4,
            to: 3,
            lines: ['Another line.', 'A line.'],
          ),
        ]);
      },
    );

    test(
      'when a line is added after line 3, then another just below it, '
      'then it is one change adding both before line 4, the first first.',
      () {
        final changed = edits.replaced(4, 3, ['A line.']).replaced(5, 4, [
          'Another line.',
        ]);

        expect(changed.changes, [
          const MarkdownEdit(
            from: 4,
            to: 3,
            lines: ['A line.', 'Another line.'],
          ),
        ]);
      },
    );

    test('when its whole text is typed with a line added after its last, '
        'then it is one change adding a line before line 7.', () {
      final changed = edits.typed('${edits.text}\n- One side panel.');

      expect(changed.changes, [
        const MarkdownEdit(from: 7, to: 6, lines: ['- One side panel.']),
      ]);
    });

    test('when its whole text is typed with its first blank line gone, '
        'then it is one change taking line 2 out.', () {
      final changed = edits.typed(edits.text.replaceFirst('\n\n', '\n'));

      expect(changed.changes, [const MarkdownEdit(from: 2, to: 2, lines: [])]);
    });

    test(
      'when all of its text goes, '
      'then it is one change taking its six lines out, with none in their place.',
      () {
        final changed = edits.typed('');

        expect(changed.changes, [
          const MarkdownEdit(from: 1, to: 6, lines: []),
        ]);
      },
    );

    test(
      'when all of its text goes, and a word is typed, '
      'then it is one change with that word in the place of its six lines.',
      () {
        final changed = edits.typed('').typed('Anew');

        expect(changed.changes, [
          const MarkdownEdit(from: 1, to: 6, lines: ['Anew']),
        ]);
        expect(changed.text, 'Anew');
      },
    );
  });

  group('Given v1 with its paragraph, line 3, made two lines, the second new,', () {
    late MarkdownEdits edits;

    setUp(() {
      edits = MarkdownEdits.of(1, v1).replaced(3, 3, [
        "A decision opens from its chat's card,",
        'or from its row.',
      ]);
    });

    test('when its list\'s first item, line 6 now, is changed, '
        'then it has two changes, the second of line 5 of v1.', () {
      final changed = edits.replaced(6, 6, ['- The card opens it.']);

      expect(changed.changes.map((change) => (change.from, change.to)), [
        (3, 3),
        (5, 5),
      ]);
    });

    test(
      'when its second line, line 4, is changed again, '
      'then it stays one change of line 3, its two lines as they are now.',
      () {
        final changed = edits.replaced(4, 4, ['or from its row in Needs you.']);

        expect(changed.changes, [
          const MarkdownEdit(
            from: 3,
            to: 3,
            lines: [
              "A decision opens from its chat's card,",
              'or from its row in Needs you.',
            ],
          ),
        ]);
      },
    );

    test('when the lines changed are read, '
        'then they are lines 3 and 4, those it made.', () {
      final lines = edits.changedLines;

      expect(lines, {3, 4});
    });

    test(
      "when its list's first item, line 6 now, is read in the file as written, "
      'then it is line 5, where it stands there (A301).',
      () {
        final written = edits.writtenOf(6, 6);

        expect(written, (first: 5, last: 5));
      },
    );

    test('when its new second line, line 4, is read in the file as written, '
        'then it is line 3, the paragraph it was made of (A301).', () {
      final written = edits.writtenOf(4, 4);

      expect(written, (first: 3, last: 3));
    });

    test(
      "when line 5 of the file as written, its list's first item, is read where you edit it, "
      'then it is line 6 (A301).',
      () {
        final edited = edits.editedOf(5, 5);

        expect(edited, (first: 6, last: 6));
      },
    );

    test(
      'when lines 3 to 6, the paragraph and the item after it, are changed as one, '
      'then it is one change of lines 3 to 5 of v1.',
      () {
        final changed = edits.replaced(3, 6, [
          'A paragraph.',
          '',
          '- An item.',
        ]);

        expect(changed.changes.map((change) => (change.from, change.to)), [
          (3, 5),
        ]);
      },
    );
  });

  group(
    "Given v1 with its paragraph and its list's first item changed and saved but for the item, which its agent changed since v1,",
    () {
      late MarkdownEdits edits;

      setUp(() {
        edits = MarkdownEdits.of(1, v1)
            .replaced(3, 3, ['A decision opens from its card.'])
            .replaced(5, 5, ['- The card opens it.'])
            .savedAs(saved: [(from: 3, to: 3)], refused: [(from: 5, to: 5)]);
      });

      test('when its changes waiting for Save are read, '
          'then they are the item alone.', () {
        final pending = edits.pending;

        expect(pending.map((change) => (change.from, change.to)), [(5, 5)]);
      });

      test('when the changes the save left out are read, '
          'then they are the item, at line 5.', () {
        final refused = edits.refusedLines;

        expect(refused, [(first: 5, last: 5)]);
      });

      test('when its text is read, '
          'then it holds both changes.', () {
        final text = edits.text;

        expect(
          text,
          v1
              .replaceFirst("its chat's card.", 'its card.')
              .replaceFirst(
                'The card opens the decision.',
                'The card opens it.',
              )
              .trimRight(),
        );
      });
    },
  );

  test('Given v1 with four lines of yours typed after its paragraph, line 3, '
      'when the second of them is changed, '
      'then every line of v1 is still there.', () {
    final edits = MarkdownEdits.of(
      1,
      v1,
    ).replaced(4, 3, ['', 'Tide', 'Berth', 'Quay']);

    final changed = edits.replaced(5, 5, ['Tides']);

    expect(changed.changes, [
      const MarkdownEdit(from: 4, to: 3, lines: ['', 'Tides', 'Berth', 'Quay']),
    ]);
  });

  test('Given v1, '
      'when letters and lines are typed, pasted, cut and undone at places all over it, '
      'then after each what Save would write is what shows.', () {
    String? wrong;

    for (var seed = 0; seed < 40 && wrong == null; seed++) {
      final random = math.Random(seed);
      var edits = MarkdownEdits.of(1, v1);
      final shown = [edits.text];
      // Where the last one was, which every other goes in, across or beside.
      var near = 0;
      for (var edit = 0; edit < 25 && wrong == null; edit++) {
        final was = shown.last;
        final at = random.nextBool()
            ? random.nextInt(was.length + 1)
            : (near + random.nextInt(41) - 20).clamp(0, was.length);
        final cutTo = math.min(was.length, at + random.nextInt(50));
        final pasted = [
          for (var line = random.nextInt(6); line >= 0; line--)
            random.nextInt(3) == 0 ? '' : 'Line $edit.$line',
        ].join('\n');
        final now = switch (random.nextInt(5)) {
          0 => was.replaceRange(at, at, 'x'),
          1 => was.replaceRange(at, at, pasted),
          2 => was.replaceRange(at, cutTo, ''),
          3 => was.replaceRange(at, cutTo, pasted),
          _ => shown[random.nextInt(shown.length)],
        };
        edits = edits.typed(now);
        shown.add(now);
        near = at;
        if (_writes(edits) != now) wrong = 'seed $seed, edit $edit: $now';
      }
    }

    expect(wrong, isNull);
  });

  test('Given v1, '
      'when blocks of it are closed with other lines, one over another, '
      'then after each what Save would write is what shows.', () {
    String? wrong;

    for (var seed = 0; seed < 40 && wrong == null; seed++) {
      final random = math.Random(seed);
      var edits = MarkdownEdits.of(1, v1);
      for (var edit = 0; edit < 25 && wrong == null; edit++) {
        final was = edits.lines;
        final from = random.nextInt(was.length + 1);
        final to = math.min(was.length, from + random.nextInt(4));
        final put = [
          for (var line = random.nextInt(5); line > 0; line--)
            'Line $edit.$line',
        ];
        final now = [...was.take(from), ...put, ...was.skip(to)].join('\n');
        edits = edits.replaced(from + 1, to, put);
        if (_writes(edits) != now) wrong = 'seed $seed, edit $edit: $now';
      }
    }

    expect(wrong, isNull);
  });
}
