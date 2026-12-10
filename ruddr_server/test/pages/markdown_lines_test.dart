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

/// docs/features/decisions.md's Depends on, as design page 73 v2's #doc-b
/// draws it: its heading, a list two levels deep, the first item's second
/// item going on over a second line, and a paragraph.
const dependsOnMarkdown = '''## Depends on

- **The shell**, `docs/features/shell.md`:
  - **The card opens the decision**: a decision opens from its chat's card.
  - **Needs you is what blocks**: waiting decisions sit there, Not blocking ones
    apart.
- **SPEC.md**:
  - **§13 Notifications**: the push has no decision type yet.

Calm is the point.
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
/// Build notes), from the parser that draws the page, each list item its
/// own at any depth (S423; A268's question, 2026-12-10); and a block drawn
/// again from its Markdown is drawn as the page draws it.
void main() {
  group('Given threads.md drawn as a page,', () {
    late String page;

    setUpAll(() {
      page = markdownPage(threadsMarkdown);
    });

    test(
      'when its blocks are read, '
      'then its heading, paragraph, list, table, code block and quote name lines 1-1, 3-4, 6-10, 12-14, 16-18 and 20-20, the list\'s items 6-7, 8-9 and 10-10, and the second item\'s own item 9-9.',
      () {
        expect(namedIn(page), [
          ('h1', '1-1'),
          ('p', '3-4'),
          ('ul', '6-10'),
          ('li', '6-7'),
          ('li', '8-9'),
          ('li', '9-9'),
          ('li', '10-10'),
          ('table', '12-14'),
          ('pre', '16-18'),
          ('blockquote', '20-20'),
        ]);
      },
    );

    test(
      'when the second item\'s own list is read, '
      'then its item names its own line 9, two levels down, and the list none.',
      () {
        expect(
          page,
          contains(
            '<ul>\n<li data-lines="9-9">Its count, beside it.</li>\n</ul>',
          ),
        );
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
          '<ul>\n<li data-lines="9-9">Its count, beside it.</li>\n</ul>\n</li>',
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
    'then its items name lines 1-1 and 2-3, and the second\'s own item line 3.',
    () {
      final page = markdownPage(
        '   - First item\n- Second item\n   - Nested item\n',
      );

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-1'),
        ('li', '2-3'),
        ('li', '3-3'),
      ]);
    },
  );

  group(
    'Given decisions.md\'s Depends on drawn as a page, a list two levels deep, as design page 73 v2\'s #doc-b draws it,',
    () {
      late String page;

      setUpAll(() {
        page = markdownPage(dependsOnMarkdown);
      });

      test(
        'when its blocks are read, '
        'then its heading, list and paragraph name lines 1-1, 3-8 and 10-10, its item "The shell" 3-6, holding its own items\' 4-4 and 5-6, and its item "SPEC.md" 7-8, holding its own item\'s 8-8.',
        () {
          expect(namedIn(page), [
            ('h2', '1-1'),
            ('ul', '3-8'),
            ('li', '3-6'),
            ('li', '4-4'),
            ('li', '5-6'),
            ('li', '7-8'),
            ('li', '8-8'),
            ('p', '10-10'),
          ]);
        },
      );

      test(
        'when its nested item "The card opens the decision"\'s line 4 is drawn again from the page\'s file, '
        'then the drawing is that item\'s element in the page drawn whole, alone.',
        () {
          final drawn = markdownBlock(
            dependsOnMarkdown,
            from: 4,
            to: 4,
            item: true,
          );

          expect(
            drawn,
            '<li data-lines="4-4"><strong>The card opens the decision</strong>: '
            'a decision opens from its chat\'s card.</li>',
          );
          expect(page, contains(drawn));
        },
      );

      test(
        'when its nested item "The card opens the decision" ends "or from its row in Needs you." and its line 4 is drawn again from the file so changed, '
        'then the drawing is the item as changed, alone, naming line 4.',
        () {
          final drawn = markdownBlock(
            dependsOnMarkdown.replaceFirst(
              'opens from its chat\'s card.',
              'opens from its chat\'s card, or from its row in Needs you.',
            ),
            from: 4,
            to: 4,
            item: true,
          );

          expect(
            drawn,
            '<li data-lines="4-4"><strong>The card opens the decision</strong>: '
            'a decision opens from its chat\'s card, or from its row in Needs you.</li>',
          );
        },
      );
    },
  );

  test(
    'Given a list three levels deep, a blank line between each of its items, '
    'when it is drawn as a page, '
    'then each item at each level names its own lines, holding those of the items it holds: 1-7, 3-7, 5-5, 7-7 and 9-9.',
    () {
      final page = markdownPage(
        '- First\n\n  - Second\n\n    - Third\n\n    - Fourth\n\n- Fifth\n',
      );

      expect(namedIn(page), [
        ('ul', '1-9'),
        ('li', '1-7'),
        ('li', '3-7'),
        ('li', '5-5'),
        ('li', '7-7'),
        ('li', '9-9'),
      ]);
    },
  );

  test(
    'Given a list whose item "Parent" holds the items "Child" and "Sibling", '
    'when you edit "Child" into lines 2-4, "Updated child", a blank line and "New paragraph under the parent." as deep as "Child", and those lines are drawn again from the file so changed, '
    'then the drawing is the item and the paragraph its item "Parent" holds now, as the page draws them, the item naming line 2.',
    () {
      final drawn = markdownBlock(
        '- Parent\n'
        '  - Updated child\n'
        '\n'
        '  New paragraph under the parent.\n'
        '  - Sibling\n',
        from: 2,
        to: 4,
        item: true,
      );

      expect(
        drawn,
        '<li data-lines="2-2">Updated child</li>\n'
        '<p>New paragraph under the parent.</p>',
      );
    },
  );

  test(
    'Given a list whose item "Parent" holds the items "Child" and "Sibling", with no blank line among them, '
    'when you edit "Child" into lines 2-3, the heading "Details" and "The explanation now stands on its own." below it, and those lines are drawn again from the file so changed, '
    'then the drawing is the heading and the explanation, as the page draws them.',
    () {
      const markdown =
          '- Parent\n'
          '  ### Details\n'
          '  The explanation now stands on its own.\n'
          '  - Sibling\n';

      final drawn = markdownBlock(markdown, from: 2, to: 3, item: true);

      expect(
        drawn,
        '<h3>Details</h3>\nThe explanation now stands on its own.',
      );
      expect(markdownPage(markdown), contains(drawn));
    },
  );

  group(
    'Given a quote holding a list whose item holds its own, drawn as a page,',
    () {
      const markdown =
          '> The review found:\n>\n> - Fixes\n>   - Preserve the reply.\n';
      late String page;

      setUpAll(() {
        page = markdownPage(markdown);
      });

      test(
        'when its blocks are read, '
        'then the quote names lines 1-4, its list\'s item 3-4, and that item\'s own item 4-4.',
        () {
          expect(namedIn(page), [
            ('blockquote', '1-4'),
            ('li', '3-4'),
            ('li', '4-4'),
          ]);
        },
      );

      test(
        'when that item\'s own item\'s line 4 is drawn again from the page\'s file, '
        'then the drawing is that item\'s element in the page drawn whole, alone.',
        () {
          final drawn = markdownBlock(markdown, from: 4, to: 4, item: true);

          expect(drawn, '<li data-lines="4-4">Preserve the reply.</li>');
          expect(page, contains(drawn));
        },
      );
    },
  );

  test(
    'Given a list whose item holds a quote holding a list, '
    'when it is drawn as a page, '
    'then its item names lines 1-2, and the quote\'s item line 2.',
    () {
      final page = markdownPage('- Item\n  > - Quoted item\n');

      expect(namedIn(page), [
        ('ul', '1-2'),
        ('li', '1-2'),
        ('li', '2-2'),
      ]);
    },
  );

  test(
    'Given a list whose first item\'s marker stands alone on line 1, its own item on line 2, '
    'when it is drawn as a page, '
    'then its items name lines 1-2 and 3-3, and the first\'s own item line 2.',
    () {
      final page = markdownPage('-\n  - Nested item\n- Next item\n');

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-2'),
        ('li', '2-2'),
        ('li', '3-3'),
      ]);
    },
  );

  test(
    'Given a list whose item holds an item two spaces deep, which holds one a tab deep, '
    'when it is drawn as a page, '
    'then each item names its own lines, holding those of the items it holds: 1-3, 2-3 and 3-3.',
    () {
      final page = markdownPage('- First\n  - Second\n\t- Third\n');

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-3'),
        ('li', '2-3'),
        ('li', '3-3'),
      ]);
    },
  );

  test(
    'Given a list whose first item is its marker alone, and whose second holds its own item, '
    'when it is drawn as a page, '
    'then its items name lines 1-1 and 2-3, and the second\'s own item line 3.',
    () {
      final page = markdownPage('-\n- Second item\n  - Nested item\n');

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-1'),
        ('li', '2-3'),
        ('li', '3-3'),
      ]);
    },
  );

  test(
    'Given a list whose first item is its marker alone, a task\'s box alone on the line below it, then a blank line and an item "Parent" holding "Child", '
    'when it is drawn as a page, '
    'then its items name lines 1-2 and 4-5, and "Child" its own line 5.',
    () {
      final page = markdownPage('-\n  [ ] \n\n- Parent\n  - Child\n');

      expect(namedIn(page), [
        ('ul', '1-5'),
        ('li', '1-2'),
        ('li', '4-5'),
        ('li', '5-5'),
      ]);
    },
  );

  test(
    'Given a list whose item "Parent" holds an HTML comment, then its own item "Child", with no blank line among them, '
    'when it is drawn as a page, '
    'then its item names lines 1-3, and "Child" its own line 3.',
    () {
      final page = markdownPage(
        '- Parent\n  <!-- maintained with the parent -->\n  - Child\n',
      );

      expect(namedIn(page), [
        ('ul', '1-3'),
        ('li', '1-3'),
        ('li', '3-3'),
      ]);
    },
  );

  test(
    'Given a numbered list whose first item holds a numbered list of two items, '
    'when it is drawn as a page, '
    'then its items name lines 1-3 and 4-4, and the first\'s own items lines 2 and 3.',
    () {
      final page = markdownPage(
        '1. First\n   1. Inner first\n   2. Inner second\n2. Second\n',
      );

      expect(namedIn(page), [
        ('ol', '1-4'),
        ('li', '1-3'),
        ('li', '2-2'),
        ('li', '3-3'),
        ('li', '4-4'),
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
