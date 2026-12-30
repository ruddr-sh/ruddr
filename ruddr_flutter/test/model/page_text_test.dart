import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/markdown_file.dart' show FileLines;
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/model/page_text.dart';

import '../support/page_typing.dart';

// The rows of a Markdown page you type in, and where their letters stand in the
// file (docs.md, *You type into the page*; A757): the same as those of the page
// you read, though a letter has its own section alone read again.

/// A file of several sections, with each kind of block a page draws.
const _harbor = '''
# Tides at the *old* harbor

High water comes **twelve minutes** later each day at the outer wall,
and the `bar` shows an hour before it.

## Reading the gauge

1. Read the gauge at the slipway.
   - Write down the ~~wind~~ weather.
2. Call the lock.

- [x] Sound the bar
- [ ] Paint the marks

> A quote with a [link](https://example.com/chart), on two
> lines of the file.

> [!NOTE]
> The chart is two years old.

---

## In code

```dart
int minutes(int days) => days * 12;

// later each day
```

| Day | High water |
| --- | --- |
| Monday | At **nine** |
| Tuesday |

<details>
<summary>More</summary>
</details>''';

/// What each row of a page reads as, with its lines of the file.
List<String> _reads(Iterable<(FileLines, PageBlock)> rows) => [
  for (final (lines, block) in rows)
    '${lines.first}-${lines.last} ${block.block.runtimeType} '
        '${[for (final words in block.words) words.text].join(' / ')}',
];

/// What each of [rows] reads as, and where in the file it and its letters stand.
String _stands(List<TypedRow> rows) => [
  for (final row in rows)
    '${row.first}-${row.last} ${row.kind.name} ${row.block.runtimeType} '
        '${[for (final field in row.fields) '${field.text}@${field.fileAt(0)}-${field.fileAt(field.length)}'].join(' / ')}',
].join('\n');

void main() {
  test('Given a file of three sections, '
      'when it is read to type in, '
      'then its rows are those of the page you read, on the same lines.', () {
    final page = PageText(_harbor);

    expect(
      _reads([
        for (final row in page.rows)
          if (row.kind != TypedKind.written)
            ((first: row.first, last: row.last), row.part.block),
      ]),
      _reads([
        for (final part in PageChange.read(
          was: _harbor,
          now: _harbor,
          changes: const [],
        )!.parts)
          if (!part.block.written) (part.block.lines, part.block),
      ]),
    );
  });

  test("Given a link whose address stands in a quote of another section, "
      'when the file is read to type in, '
      'then it shows the words and leads where the page you read does.', () {
    const file =
        '# Use\n\nRead [the guide][guide].\n\n'
        '# Sources\n\n> [guide]: ./guide.md\n';

    final page = PageText(file);

    final read = PageChange.read(was: file, now: file, changes: const [])!;
    List<(String, String?)> runsOf(PageWords words) => [
      for (final run in words.runs) (run.words, run.marks.link),
    ];
    expect(
      runsOf(page.rows[1].fields.single.words),
      runsOf(read.parts[1].block.words.single),
    );
    expect(page.rows[1].fields.single.text, 'Read the guide.');
  });

  test("Given a link whose address is a task's words in another item, "
      'when the file is read to type in, '
      'then it shows the words, not their brackets.', () {
    final page = PageText('- [ ] [guide]: ./guide.md\n- Read [this][guide].');

    expect(page.rows.last.fields.single.text, 'Read this.');
  });

  test(
    "Given a link whose address stands in another section's quote, its name broken across two lines, "
    'when the file is read to type in, '
    'then it shows the words, not their brackets.',
    () {
      final page = PageText(
        '# Use\n\nRead [this][the guide label].\n\n'
        '# Sources\n\n> [the guide\n> label]: ./guide.md\n',
      );

      expect(page.rows[1].fields.single.text, 'Read this.');
    },
  );

  test(
    "Given an item's code that a line at the page's edge ends, and a heading in the code after it, "
    'when the file is read to type in, '
    'then its rows are those of the page you read.',
    () {
      const file = '- one\n  ```\n  two\n```\n\n# three\n\nfour\n```';

      final page = PageText(file);

      final read = PageChange.read(was: file, now: file, changes: const [])!;
      expect(
        [
          for (final row in page.rows)
            (row.first, row.part.block.block.runtimeType),
        ],
        [
          for (final part in read.parts)
            (part.block.lines.first, part.block.block.runtimeType),
        ],
      );
      expect(page.rows.last.kind, TypedKind.code);
    },
  );

  test('Given a page of two numbered items, '
      'when an item is added over them, '
      'then neither stands as it was drawn, its number another.', () {
    final typing = typingIn('¦1. one\n1. two');
    final before = [for (final row in typing.rows) row.part];

    typing.edits = MarkdownEdits.of(2, '1. none\n1. one\n1. two');

    final after = [for (final row in typing.rows) row.part];
    expect(
      [after[1].isStill(before[0]), after[2].isStill(before[1])],
      [false, false],
    );
  });

  test('Given a page of a picture under words, '
      'when another version has another picture of the same words there, '
      'then the words stand as they were drawn, and the picture does not.', () {
    final typing = typingIn('¦one\n\n![two](two.png)');
    final before = [for (final row in typing.rows) row.part];

    typing.edits = MarkdownEdits.of(2, 'one\n\n![two](three.png)');

    final after = [for (final row in typing.rows) row.part];
    expect(
      [after[0].isStill(before[0]), after[1].isStill(before[1])],
      [true, false],
    );
  });

  group('Given a list of three items, the second with one of its own,', () {
    const file = '- one\n- two\n  - three\n- four';

    test(
      'when it is read to type in, '
      'then its rows are those of the page you read, each as it goes on the others.',
      () {
        final page = PageText(file);

        final read = PageChange.read(was: file, now: file, changes: const [])!;
        expect(
          [
            for (final row in page.rows)
              (
                row.first,
                row.fields.single.text,
                row.part.joins,
                row.part.joined,
              ),
          ],
          [
            for (final part in read.parts)
              (
                part.block.lines.first,
                part.block.words.single.text,
                part.joins,
                part.joined,
              ),
          ],
        );
      },
    );

    test('when a letter is typed in the last, '
        'then the others are the same rows, read no more.', () {
      final typing = typingIn('$file¦');
      final before = [for (final row in typing.rows) row.part];

      typing.type('s');

      expect(
        [for (final row in typing.rows.take(3)) row.part],
        [same(before[0]), same(before[1]), same(before[2])],
      );
    });

    test('when Enter is pressed at the end of the last and a word typed, '
        'then the one that comes stands in the same list.', () {
      final typing = typingIn('$file¦');

      typing.enter();
      typeIn(typing, 'five');

      final rows = typing.rows;
      expect(rows.last.fields.single.text, 'five');
      expect((rows[3].part.joined, rows.last.part.joins), (true, true));
    });
  });

  test('Given a file with HTML, '
      'when it is read to type in, '
      'then each of its lines is a row, as the file writes it.', () {
    final page = PageText(_harbor);

    expect(
      [
        for (final row in page.rows)
          if (row.kind == TypedKind.written) row.fields.single.text,
      ],
      ['<details>', '<summary>More</summary>', '</details>'],
    );
  });

  test('Given HTML that begins two spaces in, with lines of dashes in it, '
      'when the file is read to type in, '
      'then each of its lines is a row, as the file writes it.', () {
    final page = PageText('  <div>\n- one\n- two\n  </div>');

    expect(
      [for (final row in page.rows) (row.kind, row.fields.single.text)],
      [
        (TypedKind.written, '  <div>'),
        (TypedKind.written, '- one'),
        (TypedKind.written, '- two'),
        (TypedKind.written, '  </div>'),
      ],
    );
  });

  test(
    'Given HTML over lines of dashes, and between them a line of a room that no line breaks at alone, '
    'when it is read as you type in it, '
    'then each line stands as the file has it.',
    () {
      final page = PageText('  <div>\n\u00A0\n- one\n- two\n  </div>');

      expect(
        [for (final row in page.rows) (row.kind, row.fields.single.text)],
        [
          (TypedKind.written, '  <div>'),
          (TypedKind.written, '\u00A0'),
          (TypedKind.written, '- one'),
          (TypedKind.written, '- two'),
          (TypedKind.written, '  </div>'),
        ],
      );
    },
  );

  test("Given a fence's line in HTML, and another under the heading after it, "
      'when the file is read to type in, '
      'then what is under the second is code.', () {
    final page = PageText('<div>\n```\n\n## High\n\n```\none\n\n## Low');

    final last = page.rows.last;
    expect((last.kind, last.fields.single.text), (TypedKind.code, '## Low'));
  });

  test('Given a block of Dart and one of YAML with the same words, '
      'when a letter is typed in the second, '
      'then each goes on with the colours it had.', () {
    const dart = '```dart\ntide: high\n```\n\n';
    final was = PageText('$dart```yaml\ntide: high\n```');

    final now = PageText('$dart```yaml\ntide: highs\n```', before: was);

    expect(
      [for (final row in now.rows) row.colours],
      [same(was.rows.first.colours), same(was.rows.last.colours)],
    );
  });

  test(
    'Given a file of three sections, '
    'when a caret stands before each letter in turn, and after the last, '
    'then each stands before the same letter once its place in the file is read back.',
    () {
      final page = PageText(_harbor);

      final lost = [
        for (final row in page.rows)
          for (final field in row.fields)
            for (var at = 0; at <= field.length; at++)
              if (field.shownAt(field.fileAt(at)) != at) (field.text, at),
      ];

      expect(lost, isEmpty);
    },
  );

  test('Given a file of three sections, '
      'when a letter is typed and taken out at each place beside a mark, '
      'then the page showed it there, and the file is as it was.', () {
    final page = PageText(_harbor);
    final places = [
      for (final row in page.rows)
        if (row.kind != TypedKind.code && row.kind != TypedKind.written)
          for (final field in row.fields)
            for (var at = 0; at <= field.length; at++)
              if (page.marksAt(field, at).isNotEmpty)
                (
                  offset: field.fileAt(at),
                  shown: field.text.replaceRange(at, at, 'x'),
                ),
    ];

    final wrong = [
      for (final (:offset, :shown) in places)
        () {
          final typing = typingIn('¦$_harbor')
            ..moveTo(PagePlace.written(offset));
          typing.type('x');
          final showed = typing.caret.field.text;
          typing.erase();
          return showed == shown && typing.value.text == _harbor
              ? null
              : '$showed, for $shown';
        }(),
    ].nonNulls;

    expect(
      (places: places.length > 10, wrong: wrong.join('\n')),
      (places: true, wrong: ''),
    );
  });

  test('Given a heading, a paragraph and a list, '
      'when Enter is pressed in the paragraph, '
      'then every row keeps its name but the one that came.', () {
    final typing = typingIn('# Head\n\none¦ two\n\n- three\n- four');
    final before = typing.names;

    typing.enter();

    expect(typing.names, [
      before[0],
      before[1],
      isNot(isIn(before)),
      before[2],
      before[3],
    ]);
  });

  test('Given a paragraph over a list of the same section, '
      'when Enter is pressed in the paragraph, '
      'then the items under it are told to stand as tall as they did.', () {
    final typing = typingIn('# Head\n\none¦ two\n\n- three\n- four');
    final before = [for (final row in typing.rows) row.part.measured];

    typing.enter();

    expect(
      [for (final row in typing.rows.skip(3)) row.part.measured],
      [same(before[2]), same(before[3])],
    );
  });

  test('Given a code block of three lines, the last the longest, '
      'when a letter is typed in the first, '
      'then the others are told to stand as tall as they did.', () {
    final typing = typingIn('```\none¦\ntwo\nthree and four\n```');
    final before = [for (final row in typing.rows) row.part.measured];

    typing.type('s');

    expect(
      [for (final row in typing.rows.skip(1)) row.part.measured],
      [same(before[1]), same(before[2])],
    );
  });

  test(
    'Given a code block of two lines, the last the longest, '
    'when a letter is typed in that one, '
    'then the other is told to stand as it did, and that their ground, wide enough for 14 letters, has 15 to hold.',
    () {
      final typing = typingIn('```\none\nthree and four¦\n```');
      final before = typing.rows.first.part.measured;

      typing.type('s');

      expect(typing.rows.first.part.measured, same(before));
      expect(typing.rows.first.held, (was: 14, most: 15));
    },
  );

  test('Given a paragraph begun by Enter over a list, '
      'when the list is typed in, '
      'then the row it has stays.', () {
    final typing = typingIn('one¦\n\n- two')..enter();
    typing.moveTo(PagePlace.written(typing.value.text.length));

    typing.type('s');

    expect(shown(typing), 'one\n\ntwos');
  });

  test('Given a file with nothing in it, '
      'when a word is typed, '
      'then it is the file.', () {
    final typing = typingIn('¦');

    typeIn(typing, 'one');

    expect(written(typing), 'one¦');
  });

  test('Given a file of a picture alone, '
      'when it is read to type in, '
      'then it has a row to type in at its foot.', () {
    final page = PageText('![The tide](tide.png)');

    expect(
      [for (final row in page.rowsWith(const {})) row.fields.length],
      [0, 1],
    );
  });

  test('Given a file of a Mermaid drawing alone, '
      'when it is read to type in, '
      'then it has a row to type in at its foot, and none in the drawing.', () {
    final page = PageText('```mermaid\nflowchart LR\n  disk --> copy\n```\n');
    final drawn = {for (final diagram in page.diagrams.keys) diagram: true};

    final rows = page.rowsWith(const {}, closed: drawn);

    expect([for (final row in rows) row.fields.length], [0, 0, 1]);
  });

  group(
    "Given a table's row whose letters have no place that can be told, its task's box on the same line,",
    () {
      test(
        'when it is read to type in, '
        'then it stands as the file writes it, and a caret goes from one edge to the other.',
        () {
          final typing = typingIn('¦- [ ] | Near | Deep |\n  |---|---|');

          typing.moveTo(typing.beside(back: false));

          expect(
            (
              kind: typing.rows.single.kind,
              shown: shown(typing),
              after: written(typing),
            ),
            (
              kind: TypedKind.shut,
              shown: '- [ ] | Near | Deep |',
              after: '- [ ] | Near | Deep |¦\n  |---|---|',
            ),
          );
        },
      );

      test('when a letter is typed at its end and Backspace pressed, '
          'then the file stays as it is.', () {
        final typing = typingIn('- [ ] | Near | Deep |¦\n  |---|---|');

        typing
          ..type('x')
          ..erase();

        expect(written(typing), '- [ ] | Near | Deep |¦\n  |---|---|');
      });

      test('when Enter is pressed at its start and a letter typed, '
          'then that one starts a paragraph over it.', () {
        final typing = typingIn('¦- [ ] | Near | Deep |\n  |---|---|');

        typing
          ..enter()
          ..type('x');

        expect(written(typing), 'x¦\n\n- [ ] | Near | Deep |\n  |---|---|');
      });
    },
  );

  test('Given a file with each kind of block a page draws, '
      'when letters, lines and blocks are typed and taken out all over it, '
      'then after each its rows are those of its whole text read anew.', () {
    const puts = [
      'a',
      ' ',
      '\n',
      '\n\n',
      '- ',
      '  ',
      '# ',
      '> ',
      '1. ',
      '**',
      '\n```\n',
      '\n---\n',
      '\n\nOne.\n\n- two\n  - three\n\n',
      '\n| a | b |\n| --- | --- |\n| c | d |\n',
    ];
    final random = math.Random(790);
    var page = PageText(_harbor);
    String? wrong;

    for (var edit = 0; edit < 600 && wrong == null; edit++) {
      final was = edit % 40 == 0 ? _harbor : page.text;
      final at = random.nextInt(was.length + 1);
      final text = random.nextInt(3) > 0
          ? was.replaceRange(at, at, puts[random.nextInt(puts.length)])
          : was.replaceRange(
              at,
              math.min(was.length, at + 1 + random.nextInt(30)),
              '',
            );
      page = PageText(text, before: page);
      final made = {
        for (var line = 1; line <= page.starts.length; line++)
          if (page.isBlank(line) && random.nextBool()) line,
      };
      final whole = PageText(text).rowsWith(made);
      if (_stands(page.rowsWith(made)) != _stands(whole)) wrong = text;
    }

    expect(wrong, isNull);
  });
}
