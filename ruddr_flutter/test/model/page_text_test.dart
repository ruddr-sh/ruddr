import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/markdown_file.dart' show FileLines;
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

  test('Given a code block of two lines, the last the longest, '
      'when a letter is typed in that one, '
      'then the other is measured again, as their ground stands wider.', () {
    final typing = typingIn('```\none\nthree and four¦\n```');
    final before = typing.rows.first.part.measured;

    typing.type('s');

    expect(typing.rows.first.part.measured, isNot(same(before)));
  });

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

  group(
    'Given a paragraph whose letters have no place that can be told, a line break in the words of its picture,',
    () {
      test(
        'when it is read to type in, '
        'then it stands as the file writes it, and a caret goes from one edge to the other.',
        () {
          final typing = typingIn('¦one ![two  \nthree](tide.png) four');

          typing.moveTo(typing.beside(back: false));

          expect(
            (
              kind: typing.rows.single.kind,
              shown: shown(typing),
              after: written(typing),
            ),
            (
              kind: TypedKind.shut,
              shown: 'one ![two  \nthree](tide.png) four',
              after: 'one ![two  \nthree](tide.png) four¦',
            ),
          );
        },
      );

      test('when a letter is typed at its end and Backspace pressed, '
          'then the file stays as it is.', () {
        final typing = typingIn('one ![two  \nthree](tide.png) four¦');

        typing
          ..type('x')
          ..erase();

        expect(written(typing), 'one ![two  \nthree](tide.png) four¦');
      });

      test('when Enter is pressed at its end and a letter typed, '
          'then that one starts a paragraph after it.', () {
        final typing = typingIn('one ![two  \nthree](tide.png) four¦');

        typing
          ..enter()
          ..type('x');

        expect(written(typing), 'one ![two  \nthree](tide.png) four\n\nx¦');
      });
    },
  );
}
