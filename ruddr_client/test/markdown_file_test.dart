import 'dart:convert';
import 'dart:isolate';

import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineRun, wordRunsOf;
import 'package:test/test.dart';

/// Each of [blocks] in a line of words: the lines it stands on, what it stands
/// in, then what it is and what it says.
List<String> said(List<MarkdownBlock> blocks) => [
  for (final block in blocks)
    [
      '${block.lines.first}-${block.lines.last}',
      for (final holder in block.within)
        switch (holder) {
          MarkdownQuote() => 'quote',
          MarkdownItem(:final number) => number == null ? '•' : '$number.',
        },
      ...switch (block) {
        MarkdownHeading(:final level, :final node) => [
          'h$level',
          node.textContent,
        ],
        MarkdownParagraph(:final node) => [
          'p',
          if (node.textContent case final words when words.isNotEmpty)
            words.replaceAll('\n', ' / '),
        ],
        MarkdownRow(:final node, :final isHead) => [
          if (isHead) 'head' else 'row',
          [for (final cell in node.children!) cell.textContent].join(' | '),
        ],
        MarkdownCodeLine(:final text) => ['code', if (text.isNotEmpty) text],
        MarkdownBreak() => ['break'],
        MarkdownWritten(:final kind) => ['written', kind.name],
      },
    ].join(' '),
];

/// A page as Docusaurus reads one: its settings, its imports, two tabs whose
/// words stand as deep as you like, and a tip.
const mooring = '''
---
title: Mooring
sidebar_position: 2
---

import Tabs from '@theme/Tabs';
import TabItem from '@theme/TabItem';

# Mooring

<Tabs groupId="boat">
  <TabItem value="sail" label="Sail">
    Drop the sails first.

    1. Bow line
    2. Stern line
  </TabItem>
  <TabItem value="motor" label="Motor">

```bash
tide stop
```

  </TabItem>
</Tabs>

:::tip[Slack water]
Easiest at **slack water**.
:::
''';

/// A Markdown file's blocks and the lines each stands on, as a review draws
/// them (S936; review.md, *A Markdown file reads as its page*). The page of a
/// file is drawn from the same reading, whose lines the server's
/// `markdown_lines_test` holds.
void main() {
  test(
    'Given a file with a heading, a paragraph of two lines, a line across and a heading underlined, '
    'when its blocks are read, '
    'then each stands on its lines, the underline with its heading.',
    () {
      const file = '''
# Tide tables

High water moves
an hour a day.

---

Low water
=========
''';

      expect(said(markdownBlocksOf(file)), [
        '1-1 h1 Tide tables',
        '3-4 p High water moves / an hour a day.',
        '6-6 break',
        '8-9 h1 Low water',
      ]);
    },
  );

  group(
    'Given a tight list numbered from 4, its first item on two lines and holding two tasks, one done,',
    () {
      const file = '''
4. Moor the boat,
   bow first.
   - [x] Fenders out
   - [ ] Lines ready
9. Switch off
''';

      test(
        'when its blocks are read, '
        'then each item stands on its own lines, numbered as it is drawn.',
        () {
          expect(said(markdownBlocksOf(file)), [
            '1-2 4. p Moor the boat, / bow first.',
            '3-3 4. • p Fenders out',
            '4-4 4. • p Lines ready',
            '5-5 5. p Switch off',
          ]);
        },
      );

      test(
        'when its blocks are read, '
        'then its tasks say whether they are done, and the other items have no box.',
        () {
          expect(
            [
              for (final block in markdownBlocksOf(file))
                (block.within.last as MarkdownItem).checked,
            ],
            [null, true, false, null],
          );
        },
      );

      test(
        'when its blocks are read, '
        'then none of its items stands apart.',
        () {
          expect(
            [
              for (final block in markdownBlocksOf(file))
                (block.within.last as MarkdownItem).isLoose,
            ],
            [false, false, false, false],
          );
        },
      );
    },
  );

  group(
    'Given a loose list whose first item holds two paragraphs and a code block,',
    () {
      const file = '''
- Tie up.

  Then go ashore.

  ```
  tide log
  ```
- Eat.
''';

      test(
        'when its blocks are read, '
        'then each paragraph and the code\'s line stands on its own lines, in its item.',
        () {
          expect(said(markdownBlocksOf(file)), [
            '1-1 • p Tie up.',
            '3-3 • p Then go ashore.',
            '6-6 • code tide log',
            '8-8 • p Eat.',
          ]);
        },
      );

      test(
        'when its blocks are read, '
        'then those of the first item hold the same one, which stands apart from the next, on lines 1 to 7.',
        () {
          final [first, second, third, fourth] = [
            for (final block in markdownBlocksOf(file))
              block.within.single as MarkdownItem,
          ];

          expect(
            [identical(first, second), identical(first, third)],
            [true, true],
          );
          expect(identical(first, fourth), isFalse);
          expect((first.isLoose, first.lines), (true, (first: 1, last: 7)));
        },
      );
    },
  );

  group(
    'Given a list of "One" and an item with no words, a blank line under it, then a paragraph,',
    () {
      const file = '- One\n- \n\nAshore.\n';

      test(
        'when its blocks are read, '
        'then neither item stands apart.',
        () {
          expect(
            [
              for (final block in markdownBlocksOf(file))
                for (final item in block.within) (item as MarkdownItem).isLoose,
            ],
            [false, false],
          );
        },
      );

      test(
        'when it is drawn, '
        'then the words of "One" stand in no paragraph of their own.',
        () {
          expect(
            md.renderToHtml(markdownNodesOf(file).nodes),
            '<ul>\n<li>One</li>\n<li></li>\n</ul>\n<p>Ashore.</p>',
          );
        },
      );
    },
  );

  test(
    'Given a list of "One" and "Two" with a blank line between them, then an item with no words and a blank line under it, '
    'when its blocks are read, '
    'then each of its items stands apart.',
    () {
      expect(
        [
          for (final block in markdownBlocksOf(
            '- One\n\n- Two\n- \n\nAshore.\n',
          ))
            for (final item in block.within) (item as MarkdownItem).isLoose,
        ],
        [true, true, true],
      );
    },
  );

  test(
    'Given a list whose item "One" holds two paragraphs, then an item with no words and a blank line under it, '
    'when its blocks are read, '
    'then each of its items stands apart.',
    () {
      expect(
        [
          for (final block in markdownBlocksOf(
            '- One\n\n  More.\n- \n\nAshore.\n',
          ))
            for (final item in block.within) (item as MarkdownItem).isLoose,
        ],
        [true, true, true],
      );
    },
  );

  test(
    'Given a list whose first item is its marker alone, '
    'when its blocks are read, '
    'then that item has a paragraph with no words, on its line.',
    () {
      expect(said(markdownBlocksOf('-\n- Two\n')), ['1-1 • p', '2-2 • p Two']);
    },
  );

  test(
    'Given a quote that holds a list two levels deep between two paragraphs, '
    'when its blocks are read, '
    'then each stands on its line, in the quote and in its items.',
    () {
      const file = '''
> Before you leave:
> - Shut the hatch
>   - Twice
>
> Then go.
''';

      expect(said(markdownBlocksOf(file)), [
        '1-1 quote p Before you leave:',
        '2-2 quote • p Shut the hatch',
        '3-3 quote • • p Twice',
        '5-5 quote p Then go.',
      ]);
    },
  );

  group('Given a table of two rows, its second column to the right,', () {
    const file = '''
| Berth | Boat |
| --- | ---: |
| 4 | *Tide* |
| 5 | Kelp |
''';

    test(
      'when its blocks are read, '
      'then its head and its rows each stand on their line.',
      () {
        expect(said(markdownBlocksOf(file)), [
          '1-1 head Berth | Boat',
          '3-3 row 4 | Tide',
          '4-4 row 5 | Kelp',
        ]);
      },
    );

    test(
      'when its blocks are read, '
      'then its rows share the whole table, on lines 1 to 4, its cells saying their side.',
      () {
        final rows = markdownBlocksOf(file).cast<MarkdownRow>();
        final table = rows.first.table;

        expect(rows.every((row) => identical(row.table, table)), isTrue);
        expect((table.lines, table.node.tag), ((first: 1, last: 4), 'table'));
        expect(
          [
            for (final cell in rows.last.node.children!)
              (cell as md.Element).attributes['align'],
          ],
          [null, 'right'],
        );
      },
    );
  });

  group(
    'Given a code block between fences that name dart, one by its depth, one with no line and one whose fence never closes,',
    () {
      const file = '''
```dart
void main() {}

// done
```

    as deep

~~~
~~~

```
left open

''';

      test(
        'when its blocks are read, '
        'then each line stands on its own, a blank one too, and the block with none has one with no words, on its fences.',
        () {
          expect(said(markdownBlocksOf(file)), [
            '2-2 code void main() {}',
            '3-3 code',
            '4-4 code // done',
            '7-7 code as deep',
            '9-10 code',
            '13-13 code left open',
          ]);
        },
      );

      test(
        'when its blocks are read, '
        'then each line has its whole block, its fences among its lines, and the language its fence names.',
        () {
          expect(
            {
              for (final block in markdownBlocksOf(file))
                if (block case MarkdownCodeLine(:final code))
                  (code.lines, code.language),
            },
            {
              ((first: 1, last: 5), 'dart'),
              ((first: 7, last: 7), null),
              ((first: 9, last: 10), null),
              ((first: 12, last: 13), null),
            },
          );
        },
      );
    },
  );

  test(
    'Given a code block whose fences hold one blank line, '
    'when its blocks are read, '
    'then that line stands on its own, with no words.',
    () {
      expect(said(markdownBlocksOf('```\n\n```\n')), ['2-2 code']);
    },
  );

  test(
    'Given a file whose link and footnote are defined below, '
    'when its blocks are read, '
    'then each definition stands as written, on its line.',
    () {
      const file = '''
See [the chart][chart]. It's old.[^1]

[chart]: /charts/harbor.md
[^1]: Drawn in 1912.

Done.
''';

      expect(said(markdownBlocksOf(file)), [
        "1-1 p See the chart. It's old.1",
        '3-3 written definition',
        '4-4 written definition',
        '6-6 p Done.',
      ]);
    },
  );

  test(
    'Given headings with marks, an accent, code, and the same words twice, '
    'when their anchors are read, '
    'then each is as GitHub makes it, the second of the same ending in 1.',
    () {
      const file = '''
# Tide tables
## What's new?
## What's new?
## Maré & café 2
## `tide log` opens
''';

      expect(
        [
          for (final block in markdownBlocksOf(file))
            (block as MarkdownHeading).anchor,
        ],
        [
          'tide-tables',
          'whats-new',
          'whats-new-1',
          'maré--café-2',
          'tide-log-opens',
        ],
      );
    },
  );

  test(
    'Given a file with HTML round a paragraph, blank lines between them, '
    'when its blocks are read, '
    'then the HTML stands as written, and the paragraph is drawn.',
    () {
      const file = '''
<details>
<summary>More</summary>

Some *words*.

</details>
''';

      expect(said(markdownBlocksOf(file)), [
        '1-2 written html',
        '4-4 p Some words.',
        '6-6 written html',
      ]);
    },
  );

  test(
    'Given a file that starts with a line across, and has another below, '
    'when its blocks are read, '
    'then both are lines across, and nothing is read as its settings.',
    () {
      expect(said(markdownBlocksOf('---\n\nAhoy.\n\n---\n')), [
        '1-1 break',
        '3-3 p Ahoy.',
        '5-5 break',
      ]);
    },
  );

  test(
    'Given a paragraph with signs HTML escapes, a picture and a link, '
    'when it is read, '
    'then its words are as written, and the picture and the link keep where they lead.',
    () {
      final paragraph =
          markdownBlocksOf(
                'Is 3 < 4 & "5"?\nSee ![the "old" pier](pier.png) and [the chart](chart.md#tides).\n',
              ).single
              as MarkdownParagraph;
      final elements = paragraph.node.children!.whereType<md.Element>();
      Map<String, String> of(String tag) =>
          elements.singleWhere((element) => element.tag == tag).attributes;

      expect(
        paragraph.node.textContent,
        'Is 3 < 4 & "5"?\nSee  and the chart.',
      );
      expect(of('img'), {'src': 'pier.png', 'alt': 'the "old" pier'});
      expect(of('a'), {'href': 'chart.md#tides'});
    },
  );

  test(
    'Given a paragraph that is a picture on the web, named The pier, '
    'when it is read, '
    "then it says the picture's address.",
    () {
      final paragraph =
          markdownBlocksOf(
                '![The pier](https://example.com/pier.png)\n',
              ).single
              as MarkdownParagraph;

      expect(
        (
          alone: paragraph.picture?.words,
          words: wordRunsOf(paragraph.node.children!).single.words,
        ),
        (
          alone: 'https://example.com/pier.png',
          words: 'https://example.com/pier.png',
        ),
      );
    },
  );

  group(
    'Given a file with a picture alone in its paragraph, one alone in an item, one that is a link, two in a paragraph and one among words,',
    () {
      const file = '''
![The pier at dawn](img/pier.png "Pier")

- ![](img/old%20pier.png?raw=true)

[![Tides](/img/tides.svg)](charts.md#tides)

![Bow](bow.png) ![Stern](stern.png)

Moor at ![the *old* pier](pier.png) first.
''';

      test(
        'when its blocks are read, '
        'then each picture alone says its lines, its address, its words or its file\'s name, and where its link leads.',
        () {
          expect(
            [
              for (final block in markdownBlocksOf(file))
                if (block case MarkdownParagraph(:final lines, :final picture?))
                  (
                    lines.first,
                    picture.address,
                    picture.words,
                    picture.link,
                  ),
            ],
            [
              (1, 'img/pier.png', 'The pier at dawn', null),
              (3, 'img/old%20pier.png?raw=true', 'old pier.png', null),
              (5, '/img/tides.svg', 'Tides', 'charts.md#tides'),
            ],
          );
        },
      );

      test(
        'when the words of its last paragraph are read, '
        'then the picture is a run of its words, at its address, between the others.',
        () {
          final last = markdownBlocksOf(file).last as MarkdownParagraph;

          final runs = wordRunsOf(last.node.children!);

          expect(
            [for (final run in runs) (run.words, run.marks.picture)],
            [
              ('Moor at ', null),
              ('the old pier', 'pier.png'),
              (' first.', null),
            ],
          );
        },
      );
    },
  );

  test(
    'Given a paragraph with a picture of no words that is a link, among words in bold, '
    'when its words are read, '
    'then the picture is its file\'s name, in bold, with its address and its link\'s.',
    () {
      final paragraph =
          markdownBlocksOf(
                '**See [![](img/slack%20water.png)](charts.md) now**\n',
              ).single
              as MarkdownParagraph;

      final runs = wordRunsOf(paragraph.node.children!);

      expect(
        [
          for (final LineRun(:words, :marks) in runs)
            (words, marks.bold, marks.picture, marks.link),
        ],
        [
          ('See ', true, null, null),
          ('slack water.png', true, 'img/slack%20water.png', 'charts.md'),
          (' now', true, null, null),
        ],
      );
    },
  );

  test(
    'Given a file with nothing on its lines, '
    'when its blocks are read, '
    'then there are none.',
    () {
      expect(markdownBlocksOf('\n  \n\n'), isEmpty);
    },
  );

  group(
    'Given an .mdx with settings, imports, a list and code in tabs, and a tip,',
    () {
      test(
        'when its blocks are read, '
        'then what a page can\'t draw stands as written, and the Markdown in the tabs and in the tip is drawn.',
        () {
          expect(said(markdownBlocksOf(mooring, mdx: true)), [
            '1-4 written frontMatter',
            '6-7 written module',
            '9-9 h1 Mooring',
            '11-11 written component',
            '12-12 written component',
            '13-13 p Drop the sails first.',
            '15-15 1. p Bow line',
            '16-16 2. p Stern line',
            '17-17 written component',
            '18-18 written component',
            '21-21 code tide stop',
            '24-24 written component',
            '25-25 written component',
            '27-27 written directive',
            '28-28 p Easiest at slack water.',
            '29-29 written directive',
          ]);
        },
      );

      test(
        'when its blocks are read on a thread of their own, '
        'then they come back as they are read here.',
        () async {
          final apart = await Isolate.run(
            () => markdownBlocksOf(mooring, mdx: true),
          );

          expect(said(apart), said(markdownBlocksOf(mooring, mdx: true)));
        },
      );

      test(
        'when its blocks are read, '
        'then every line with words on it stands in one, but the code\'s fences.',
        () {
          final held = {
            for (final block in markdownBlocksOf(mooring, mdx: true))
              for (
                var line = block.lines.first;
                line <= block.lines.last;
                line++
              )
                line,
          };

          expect(
            [
              for (final (at, line) in LineSplitter.split(mooring).indexed)
                if (line.trim().isNotEmpty && !held.contains(at + 1)) line,
            ],
            ['```bash', '```'],
          );
        },
      );
    },
  );

  test(
    'Given an .mdx with a remark, a component on four lines whose values hold brackets and quotes, one that holds a word, and one that words follow, '
    'when its blocks are read, '
    'then the last is a paragraph, and the rest stand as written.',
    () {
      const file = '''
{/* We don't draw this. */}

<Card
  title="It's > here"
  onClick={() => open({ at: 4 })}
/>

<Badge>new</Badge>

<Badge>new</Badge> since spring.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 written component',
        '3-6 written component',
        '8-8 written component',
        '10-10 p <Badge>new</Badge> since spring.',
      ]);
    },
  );

  test(
    'Given an .mdx with a paragraph of a component then Markdown that ends in a tag, and one between two components, '
    'when its blocks are read, '
    'then both are paragraphs.',
    () {
      const file = '''
<Badge /> **Read** <em>this</em>

<Badge>new</Badge> or <Badge>old</Badge>
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 p <Badge /> Read <em>this</em>',
        '3-3 p <Badge>new</Badge> or <Badge>old</Badge>',
      ]);
    },
  );

  test(
    'Given an .mdx whose lines hold two components\' starts, and their ends, round a paragraph, '
    'when its blocks are read, '
    'then both lines stand as written, and the paragraph is drawn.',
    () {
      const file = '''
<Tabs><TabItem value="sail">

Drop the *sails*.

</TabItem></Tabs>
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 written component',
        '3-3 p Drop the sails.',
        '5-5 written component',
      ]);
    },
  );

  test(
    'Given an .mdx whose component\'s value has a comment that holds a brace, '
    'when its blocks are read, '
    'then its tag stands on its four lines, and the Markdown it holds is drawn.',
    () {
      const file = '''
<Card value={{
  enabled: true, // } comment
  name: 'Pier',
}}>

The *pier* is open.

</Card>
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-4 written component',
        '6-6 p The pier is open.',
        '8-8 written component',
      ]);
    },
  );

  test(
    'Given an .mdx whose component\'s value is an array over several lines, '
    'when its blocks are read, '
    'then its tag stands on its lines, and the paragraph below it is drawn.',
    () {
      const file = '''
<Tabs
  values={[
    { label: 'npm', value: 'npm' },
    { label: 'Yarn', value: 'yarn' },
  ]}
>

Pick *one*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-6 written component',
        '8-8 p Pick one.',
      ]);
    },
  );

  test(
    'Given an .mdx whose component\'s tag never ends, '
    'when its blocks are read, '
    'then its lines up to the next blank one stand as written, and the rest is drawn.',
    () {
      const file = '''
<Card value={{
  berth: 4,

## Tides

High at *four*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-2 written component',
        '4-4 h2 Tides',
        '6-6 p High at four.',
      ]);
    },
  );

  test(
    'Given an .mdx whose component\'s value is a template with a blank line, '
    'when its blocks are read, '
    'then its tag stands on all its lines, and the paragraph below it is drawn.',
    () {
      const file = '''
<Card body={`
Moor here.

Then go.
`} />

High at *four*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-5 written component',
        '7-7 p High at four.',
      ]);
    },
  );

  test(
    'Given an .mdx with two imports and a paragraph below them, '
    'when its blocks are read, '
    'then the imports stand as written, and the paragraph is drawn.',
    () {
      const file = '''
import Tabs from '@theme/Tabs';
import TabItem from '@theme/TabItem';

Pick *one*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-2 written module',
        '4-4 p Pick one.',
      ]);
    },
  );

  test(
    'Given an .mdx whose import has a blank line in its braces, '
    'when its blocks are read, '
    'then the import stands whole, and the paragraph below it is drawn.',
    () {
      const file = '''
import {
  Tabs,

  TabItem,
} from './tabs';

Pick *one*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-5 written module',
        '7-7 p Pick one.',
      ]);
    },
  );

  test(
    'Given an .mdx whose export is an array with a blank line, '
    'when its blocks are read, '
    'then the export stands whole, and the paragraph below it is drawn.',
    () {
      const file = '''
export const berths = [
  'four',

  'five',
];

Pick *one*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-5 written module',
        '7-7 p Pick one.',
      ]);
    },
  );

  test(
    'Given an .mdx whose last lines are an exported array with a blank line, '
    'when its blocks are read, '
    'then the export stands whole.',
    () {
      const file = '''
Pick *one*.

export const berths = [
  'four',

  'five',
];
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 p Pick one.',
        '3-7 written module',
      ]);
    },
  );

  test(
    'Given an .mdx whose import\'s brace never closes, '
    'when its blocks are read, '
    'then its lines up to the next blank one stand as written, and the rest is drawn.',
    () {
      const file = '''
import {
  Tabs,

Pick *one*.
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-2 written module',
        '4-4 p Pick one.',
      ]);
    },
  );

  test(
    'Given an .mdx with a paragraph in a TabItem of Tabs, no blank line among them, '
    'when its blocks are read, '
    'then each tag stands on its line as written, and the paragraph is drawn.',
    () {
      const file = '''
<Tabs>
<TabItem value="npm">
Run *this*.
</TabItem>
</Tabs>
''';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 written component',
        '2-2 written component',
        '3-3 p Run this.',
        '4-4 written component',
        '5-5 written component',
      ]);
    },
  );

  test(
    'Given a file with a list in a :::tip, '
    'when its blocks are read, '
    'then the tip\'s two lines stand as written, and the list\'s items are drawn.',
    () {
      const file = '''
:::tip
- Go at *slack water*
- Tie up twice
:::
''';

      expect(said(markdownBlocksOf(file)), [
        '1-1 written directive',
        '2-2 • p Go at slack water',
        '3-3 • p Tie up twice',
        '4-4 written directive',
      ]);
    },
  );

  test(
    'Given an .mdx whose list\'s item holds a component, its words two tabs deep, '
    'when its blocks are read, '
    'then those words are a paragraph on their line, in the item.',
    () {
      const file = '- <Panel>\n\t\tx\n  </Panel>\n';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 • written component',
        '2-2 • p x',
        '3-3 • written component',
      ]);
    },
  );

  test(
    'Given an .mdx whose list\'s item holds a component with a list, its first item six spaces deep and that one\'s own item two tabs, '
    'when its blocks are read, '
    'then each item stands on its line, the second in the first.',
    () {
      const file = '- <Panel>\n      - Fenders\n\t\t- Lines\n  </Panel>\n';

      expect(said(markdownBlocksOf(file, mdx: true)), [
        '1-1 • written component',
        '2-2 • • p Fenders',
        '3-3 • • • p Lines',
        '4-4 • written component',
      ]);
    },
  );
}
