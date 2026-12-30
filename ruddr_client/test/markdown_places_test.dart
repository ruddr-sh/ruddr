import 'package:ruddr_client/markdown_file.dart';
import 'package:test/test.dart';

// Where the words of a Markdown file's blocks stand in it, letter by letter, so
// that you type into the page and the file changes (A757; docs.md, *You type
// into the page*).

/// The places of [file]'s one paragraph.
MarkdownPlaces paragraphIn(String file) =>
    markdownBlocksOf(file).whereType<MarkdownParagraph>().single.places!;

/// Each letter of [places] as [file] writes it.
List<String> written(String file, MarkdownPlaces places) => [
  for (var at = 0; at < places.length; at++)
    switch (places.rangeOf(at, at + 1)) {
      (:final from, :final to) => file.substring(from, to),
    },
];

void main() {
  group('Given a paragraph with bold, italic and struck words, '
      'when the file is read,', () {
    const file = 'Tides\n=====\n\nThe **tide** _turns_ ~~late~~ now.\n';
    late MarkdownPlaces places;

    setUpAll(() => places = paragraphIn(file));

    test('then each letter stands where the file writes it.', () {
      expect(written(file, places).join(), 'The tide turns late now.');
    });

    test('then a caret after the bold word stands before its marks.', () {
      expect(places.fileAt(8), file.indexOf('** _turns_'));
    });

    test('then a caret onto what follows it stands past its marks.', () {
      expect(places.fileAt(8, onto: true), file.indexOf(' _turns_'));
    });

    test("then a place inside the bold word's marks is the word's start.", () {
      expect(places.drawnAt(file.indexOf('*tide')), 4);
    });
  });

  test('Given marks that make nothing beside marks that do, '
      'when the file is read, '
      'then those that make nothing are letters.', () {
    const file = '2 * 3 and ***a** b* and [c] and `d';

    final places = paragraphIn(file);

    expect(written(file, places).join(), '2 * 3 and a b and [c] and `d');
  });

  test(
    'Given a paragraph of two lines in a quote, '
    'when the file is read, '
    "then the space between them is the line's end and the quote's mark.",
    () {
      const file = '> High\n> tide\n';

      final places = paragraphIn(file);

      expect(written(file, places), [
        ...['H', 'i', 'g', 'h'],
        '\n> ',
        ...['t', 'i', 'd', 'e'],
      ]);
    },
  );

  test('Given a file whose lines end as Windows ends them, '
      'when it is read, '
      'then its second paragraph stands where the file writes it.', () {
    const file = 'High\r\n\r\ntide\r\n';

    final places = (markdownBlocksOf(file).last as MarkdownParagraph).places!;

    expect(places.rangeOf(0, 4), (
      from: file.indexOf('tide'),
      to: file.indexOf('tide') + 4,
    ));
  });

  test('Given a sign by its name, one after a backslash and a line cut by one, '
      'when the file is read, '
      'then each is one letter, as long as it is written.', () {
    const file = 'a&amp;b\\*c\\\nd';

    final places = paragraphIn(file);

    expect(written(file, places), [
      'a',
      '&amp;',
      'b',
      r'\*',
      'c',
      '\\\n',
      'd',
    ]);
  });

  test('Given links, '
      'when the file is read, '
      'then the words alone are its letters, and an address as it is.', () {
    const file =
        'See [the **map**](https://example.com/a "Map"), '
        '<https://example.com/b> and https://example.com/c';

    final places = paragraphIn(file);

    expect(
      written(file, places).join(),
      'See the map, https://example.com/b and https://example.com/c',
    );
  });

  test('Given a picture named by words of its own among words, '
      'when the file is read, '
      "then each letter of its name takes all that's written of it.", () {
    const file = 'See ![bar](a.png) now';

    final places = paragraphIn(file);

    expect(written(file, places), [
      ...['S', 'e', 'e', ' '],
      ...['![bar](a.png)', '![bar](a.png)', '![bar](a.png)'],
      ...[' ', 'n', 'o', 'w'],
    ]);
  });

  test('Given a picture among words, a line break in the ones that name it, '
      'when the file is read, '
      "then a letter of its name takes all that's written of it.", () {
    const file = 'one ![two  \nthree](tide.png) four';

    final places = paragraphIn(file);

    expect(places.rangeOf(4, 5), (
      from: file.indexOf('!'),
      to: file.indexOf(' four'),
    ));
  });

  test('Given a picture with no words of its own among words, '
      'when the file is read, '
      "then each letter of its name takes all that's written of it.", () {
    const file = 'See ![](a.png) now';

    final places = paragraphIn(file);

    expect(written(file, places), [
      ...['S', 'e', 'e', ' '],
      ...['![](a.png)', '![](a.png)', '![](a.png)', '![](a.png)', '![](a.png)'],
      ...[' ', 'n', 'o', 'w'],
    ]);
  });

  test('Given a picture by a reference as long as the name drawn for it, '
      'when the file is read, '
      "then a letter of that name takes all that's written of it.", () {
    const file = 'See ![][logo] here\n\n[logo]: logo.webp\n';

    final places = paragraphIn(file);

    expect(places.rangeOf(4, 5), (
      from: file.indexOf('!'),
      to: file.indexOf(' here'),
    ));
  });

  test(
    "Given a site's picture among words, "
    'when the file is read, '
    "then a letter of its address, which stands for it, takes all that's written of it.",
    () {
      const file = 'See ![a chart](https://example.com/c.png) now';

      final places = paragraphIn(file);

      expect(places.rangeOf(4, 5), (
        from: file.indexOf('!'),
        to: file.indexOf(' now'),
      ));
    },
  );

  test("Given one of GitHub's alerts with bold words, "
      'when the file is read, '
      'then its words stand on the line under its marker.', () {
    const file = '> [!NOTE]\n> The **bar** is shallow\n';

    final places = paragraphIn(file);

    expect(places.rangeOf(0, 18), (
      from: file.indexOf('The'),
      to: file.length - 1,
    ));
  });

  test('Given code in a line that holds a backquote, '
      'when the file is read, '
      'then its letters stand between its marks and the room in them.', () {
    const file = 'Run `` a`b `` now';

    final places = paragraphIn(file);

    expect(places.rangeOf(4, 7), (
      from: file.indexOf('a`b'),
      to: file.indexOf('a`b') + 3,
    ));
  });

  test('Given a heading closed by its marks, '
      'when the file is read, '
      'then its words stand between them.', () {
    const file = '## C# and tides ##\n';

    final heading = markdownBlocksOf(file).single as MarkdownHeading;

    expect(heading.places!.rangeOf(0, 12), (from: 3, to: 15));
  });

  group('Given a table in a quote, a bar in one cell and a row a cell short, '
      'when the file is read,', () {
    const file =
        '> | Name | Way |\n'
        '> |---|---|\n'
        '> | a \\| b | **in** |\n'
        '> | c |\n';
    late List<MarkdownRow> rows;

    setUpAll(
      () => rows = markdownBlocksOf(file).whereType<MarkdownRow>().toList(),
    );

    test('then each cell stands where the file writes it.', () {
      expect(
        [
          for (final cell in rows[1].places) written(file, cell!),
        ],
        [
          ['a', ' ', r'\|', ' ', 'b'],
          ['i', 'n'],
        ],
      );
    });

    test('then the cell the short row leaves out stands nowhere.', () {
      expect(
        [for (final cell in rows[2].places) cell?.length],
        [1, null],
      );
    });
  });

  test('Given a code block in an item, '
      'when the file is read, '
      "then its line stands past the item's room.", () {
    const file = '- Run\n\n  ```sh\n  ls -a\n  ```\n';

    final line = markdownBlocksOf(file).whereType<MarkdownCodeLine>().single;

    expect(line.places!.rangeOf(0, 5), (
      from: file.indexOf('ls -a'),
      to: file.indexOf('ls -a') + 5,
    ));
  });

  test("Given a code block by its depth in an item, two tabs before it, "
      'when the file is read, '
      "then the spaces it's drawn with are the first tab's.", () {
    const file = '- Run\n\n\t\tfoo\n';

    final line = markdownBlocksOf(file).whereType<MarkdownCodeLine>().single;

    expect(
      [for (var at = 0; at < 5; at++) line.places!.rangeOf(at, at + 1)],
      [
        (from: 7, to: 8),
        (from: 7, to: 8),
        (from: 9, to: 10),
        (from: 10, to: 11),
        (from: 11, to: 12),
      ],
    );
  });

  test(
    "Given a code block by its depth in an item, a tab and four spaces before it, "
    'when the file is read, '
    "then the spaces it's drawn with are the tab's.",
    () {
      const file = '- Run\n\n\t    foo\n';

      final line = markdownBlocksOf(file).whereType<MarkdownCodeLine>().single;

      expect(
        [for (var at = 0; at < 5; at++) line.places!.rangeOf(at, at + 1)],
        [
          (from: 7, to: 8),
          (from: 7, to: 8),
          (from: 12, to: 13),
          (from: 13, to: 14),
          (from: 14, to: 15),
        ],
      );
    },
  );

  test("Given a code block by its depth in a task's item, "
      'when the file is read, '
      "then its line stands past the item's box and that depth.", () {
    const file = '- [x]     foo\n';

    final line = markdownBlocksOf(file).whereType<MarkdownCodeLine>().single;

    expect(line.places!.rangeOf(0, 3), (from: 10, to: 13));
  });

  test("Given a task's item, "
      'when the file is read, '
      'then its words stand past its box.', () {
    const file = '- [x] Sound the bar\n';

    final places = paragraphIn(file);

    expect(places.rangeOf(0, 13), (
      from: file.indexOf('Sound'),
      to: file.length - 1,
    ));
  });

  test('Given an item with no words, '
      'when the file is read, '
      "then what's typed in it stands at its line's end.", () {
    const file = '- High\n- \n- Low\n';

    final places = [
      for (final block in markdownBlocksOf(file))
        (block as MarkdownParagraph).places!,
    ];

    expect(places[1].fileAt(0), file.indexOf('- \n') + 2);
  });
}
