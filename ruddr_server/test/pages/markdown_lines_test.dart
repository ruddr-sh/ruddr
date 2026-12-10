import 'package:ruddr_server/src/pages/markdown_page.dart';
import 'package:test/test.dart';

/// A doc drawn as a page, as docs/features/threads.md is: its heading, a
/// paragraph of two lines, a list whose first item goes on over a second
/// line and whose second holds a list of its own, a table, a code block
/// and a quote.
const threadsMarkdown = '''# A chat's threads

Settled on 2026-11-12, on design page 11,
with its notes.

- **A thread starts** from a message,
  or from nothing.
- The chat shows its line alone.
  - Its count, beside it.
- The agent's answer lands in the thread.

| Part | Who |
| --- | --- |
| Card | app |

```sh
ruddr thread open
```

> Threads are a page's margin.
''';

/// Each element of [html] that names its lines, in order: its tag and its
/// lines.
List<(String, String)> namedIn(String html) => [
  for (final match in RegExp(
    r'<(\w+)(?: [^>]*?)? data-lines="([0-9]+-[0-9]+)"',
  ).allMatches(html))
    (match[1]!, match[2]!),
];

/// A Markdown page's blocks name their lines in its file (S408; docs.md,
/// Build notes), from the parser that draws the page, its list's items one
/// level down; and a block drawn again from its Markdown is drawn as the
/// page draws it.
void main() {
  group('Given threads.md drawn as a page,', () {
    late String page;

    setUpAll(() {
      page = markdownPage(threadsMarkdown);
    });

    test(
      'when its blocks are read, '
      'then its heading, paragraph, list, table, code block and quote name lines 1-1, 3-4, 6-10, 12-14, 16-18 and 20-20, and the list\'s items 6-7, 8-9 and 10-10.',
      () {
        expect(namedIn(page), [
          ('h1', '1-1'),
          ('p', '3-4'),
          ('ul', '6-10'),
          ('li', '6-7'),
          ('li', '8-9'),
          ('li', '10-10'),
          ('table', '12-14'),
          ('pre', '16-18'),
          ('blockquote', '20-20'),
        ]);
      },
    );

    test(
      'when the second item\'s own list is read, '
      'then its item names no lines, two levels down.',
      () {
        expect(page, contains('<li>Its count, beside it.</li>'));
      },
    );

    test(
      'when its paragraph\'s lines 3-4 are drawn again from the page\'s file, '
      'then the drawing is the paragraph\'s element in the page drawn whole, naming lines 3-4.',
      () {
        final drawn = markdownBlock(
          threadsMarkdown,
          from: 3,
          to: 4,
          item: false,
        );

        expect(
          drawn,
          '<p data-lines="3-4">Settled on 2026-11-12, on design page 11,\nwith its notes.</p>',
        );
        expect(page, contains(drawn));
      },
    );

    test(
      'when its list\'s second item\'s lines 8-9 are drawn again from the page\'s file, '
      'then the drawing is that item\'s element in the page drawn whole, with its own list.',
      () {
        final drawn = markdownBlock(
          threadsMarkdown,
          from: 8,
          to: 9,
          item: true,
        );

        expect(
          drawn,
          '<li data-lines="8-9">The chat shows its line alone.\n'
          '<ul>\n<li>Its count, beside it.</li>\n</ul>\n</li>',
        );
        expect(page, contains(drawn));
      },
    );

    test(
      'when its paragraph\'s lines 3-4 become "Settled on 2026-12-09." and that line 3 is drawn again from the file so changed, '
      'then the drawing is the paragraph as changed, naming line 3 alone.',
      () {
        final drawn = markdownBlock(
          threadsMarkdown.replaceFirst(
            'Settled on 2026-11-12, on design page 11,\nwith its notes.',
            'Settled on 2026-12-09.',
          ),
          from: 3,
          to: 3,
          item: false,
        );

        expect(drawn, '<p data-lines="3-3">Settled on 2026-12-09.</p>');
      },
    );

    test(
      'when its paragraph\'s lines 3-4 become "Settled on 2026-12-09.", a blank line and "With its notes.", and those lines 3-5 are drawn again from the file so changed, '
      'then the drawing is the two paragraphs your edit split it into, naming lines 3-3 and 5-5.',
      () {
        final drawn = markdownBlock(
          threadsMarkdown.replaceFirst(
            'Settled on 2026-11-12, on design page 11,\nwith its notes.',
            'Settled on 2026-12-09.\n\nWith its notes.',
          ),
          from: 3,
          to: 5,
          item: false,
        );

        expect(
          drawn,
          '<p data-lines="3-3">Settled on 2026-12-09.</p>\n'
          '<p data-lines="5-5">With its notes.</p>',
        );
      },
    );

    test(
      'when its table\'s lines 12-14 are drawn again from the page\'s file, '
      'then the drawing is the table\'s element in the page drawn whole.',
      () {
        final drawn = markdownBlock(
          threadsMarkdown,
          from: 12,
          to: 14,
          item: false,
        );

        expect(drawn, startsWith('<table data-lines="12-14">\n<thead>'));
        expect(page, contains(drawn));
      },
    );

    test(
      'when its line 2, a blank line, is drawn again, '
      'then there is none.',
      () {
        expect(
          markdownBlock(threadsMarkdown, from: 2, to: 2, item: false),
          isNull,
        );
      },
    );
  });

  test(
    'Given a list whose first item stands three spaces deep, its second at the margin, holding its own item three spaces deep, '
    'when it is drawn as a page, '
    'then its items name lines 1-1 and 2-3.',
    () {
      final page = markdownPage(
        '   - First item\n- Second item\n   - Nested item\n',
      );

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-1'),
        ('li', '2-3'),
      ]);
    },
  );

  test(
    'Given a list whose second item stands one space deep, '
    'when it is drawn as a page, '
    'then its items name lines 1-1 and 2-2.',
    () {
      final page = markdownPage('- First item\n - Second item\n');

      expect(namedIn(page), [
        ('ul', '1-2'),
        ('li', '1-1'),
        ('li', '2-2'),
      ]);
    },
  );

  test(
    'Given a list of two items with a blank line between them, '
    'when its first item is drawn again from the page\'s file, '
    'then the drawing is its item as the page draws it, its words a paragraph.',
    () {
      const markdown = '- First item\n\n- Second item\n';

      final drawn = markdownBlock(markdown, from: 1, to: 1, item: true);

      expect(drawn, '<li data-lines="1-1">\n<p>First item</p>\n</li>');
      expect(markdownPage(markdown), contains(drawn));
    },
  );

  test(
    'Given a paragraph linking "the guide" by a reference defined below it, '
    'when the paragraph is drawn again from the page\'s file, '
    'then the drawing keeps the link.',
    () {
      const markdown = 'Read [the guide][guide].\n\n[guide]: guide.md\n';

      final drawn = markdownBlock(markdown, from: 1, to: 1, item: false);

      expect(
        drawn,
        '<p data-lines="1-1">Read <a href="guide.md">the guide</a>.</p>',
      );
    },
  );

  test(
    'Given a list of one item, "- Only item", on line 3, between a heading and a paragraph, '
    'when you edit its item to "- Edited item" and that item\'s line 3 is drawn again from the file so changed, '
    'then the drawing is the item as the page draws it, not its list.',
    () {
      const markdown = '# Notes\n\n- Edited item\n\nA separate paragraph.\n';

      final drawn = markdownBlock(markdown, from: 3, to: 3, item: true);

      expect(drawn, '<li data-lines="3-3">Edited item</li>');
      expect(markdownPage(markdown), contains(drawn));
    },
  );

  test(
    'Given a paragraph on line 3, between a heading and a paragraph, '
    'when you edit it into a list of two items, "- Grip first." and "- Speed after.", and those lines 3-4 are drawn again from the file so changed, '
    'then the drawing is the list, whole.',
    () {
      const markdown =
          '# Notes\n\n- Grip first.\n- Speed after.\n\nA separate paragraph.\n';

      final drawn = markdownBlock(markdown, from: 3, to: 4, item: false);

      expect(
        drawn,
        '<ul data-lines="3-4">\n'
        '<li data-lines="3-3">Grip first.</li>\n'
        '<li data-lines="4-4">Speed after.</li>\n'
        '</ul>',
      );
    },
  );
}
