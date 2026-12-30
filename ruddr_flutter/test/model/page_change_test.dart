import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_change.dart';

import '../support/markdown_review.dart';

// A Markdown file's change as its page holds it (A705; review.md, *A Markdown
// file reads as its page*): the blocks its change touches, off the lines git
// says went and came; one most of whose words stay once, with what went and what
// came; the rest the old over the new. Each part as [partsOf] says it.

void main() {
  test(
    'Given a paragraph between a heading and another paragraph, '
    'when one word of it changes, '
    'then it stands once, the word that went before the one that came, and the rest stands as it did.',
    () {
      final page = pageOf(
        was: '# Backups\n\nA copy is kept every night.\n\nIt stays here.\n',
        now: '# Backups\n\nA copy is kept every hour.\n\nIt stays here.\n',
      );

      expect(partsOf(page!), [
        '= Backups',
        '± A copy is kept every [-night-] {+hour+}.',
        '= It stays here.',
      ]);
    },
  );

  test('Given a paragraph of four words, '
      'when two of them change, half its words staying, '
      'then it stands once.', () {
    final page = pageOf(was: 'one two three four\n', now: 'one two five six\n');

    expect(partsOf(page!), ['± one two [-three four-] {+five six+}']);
  });

  test('Given a paragraph of four words, '
      'when three of them change, fewer than half its words staying, '
      'then the old one stands over the new one.', () {
    final page = pageOf(
      was: 'one two three four\n',
      now: 'one five six seven\n',
    );

    expect(partsOf(page!), ['− one two three four', '+ one five six seven']);
  });

  test('Given a heading, '
      'when it becomes a paragraph of the same words, '
      'then the old one stands over the new one.', () {
    final page = pageOf(was: '## Restore a copy\n', now: 'Restore a copy\n');

    expect(partsOf(page!), ['− Restore a copy', '+ Restore a copy']);
  });

  test('Given a list of three items, '
      'when a word of the first changes, the second goes and one comes at its end, '
      'then each item stands for itself, in the list\'s order.', () {
    final page = pageOf(
      was: '- Stop the server now\n- Copy the file over\n- Start it again\n',
      now: '- Stop the server first\n- Start it again\n- Tell the others\n',
    );

    expect(partsOf(page!), [
      '± Stop the server [-now-] {+first+}',
      '− Copy the file over',
      '= Start it again',
      '+ Tell the others',
    ]);
  });

  test('Given a table of two rows, '
      'when a cell of the second changes, '
      'then that row stands once, the change in its cell.', () {
    final page = pageOf(
      was:
          '| Copy | Kept |\n|---|---|\n| Nightly | a week |\n| Weekly | a month |\n',
      now:
          '| Copy | Kept |\n|---|---|\n| Nightly | a week |\n| Weekly | a year |\n',
    );

    expect(partsOf(page!), [
      '= Copy | Kept',
      '= Nightly | a week',
      '± Weekly | a [-month-] {+year+}',
    ]);
  });

  test('Given a code block of two lines, '
      'when its second is rewritten, '
      'then the old line stands over the new one in the one code block.', () {
    final page = pageOf(
      was: '```sh\nkestrel stop\ncp old.db kestrel.db\n```\n',
      now: '```sh\nkestrel stop\nkestrel restore --latest\n```\n',
    );

    expect(
      (parts: partsOf(page!).join('\n'), codeBlocks: page.cards.length),
      (
        parts: [
          '= kestrel stop',
          '− cp old.db kestrel.db',
          '+ kestrel restore --latest',
        ].join('\n'),
        codeBlocks: 1,
      ),
    );
  });

  test(
    'Given three list items and a code block of three lines, '
    'when all of them are rewritten, '
    'then the old list, the new list, the old code and the new code each say their sign once, but the code one for both.',
    () {
      final page = pageOf(
        was: '- One old thing\n- Two old things\n\n```\nold a\nold b\n```\n',
        now: '- Mine\n- Yours\n\n```\nnew x\nnew y\n```\n',
      );

      expect(
        [
          for (final part in page!.parts)
            '${part.sign?.sign ?? ' '} ${part.block.words.first.text}',
        ],
        [
          '− One old thing',
          '  Two old things',
          '+ Mine',
          '  Yours',
          '± old a',
          '  old b',
          '  new x',
          '  new y',
        ],
      );
    },
  );

  test(
    'Given a file with front matter over a paragraph, '
    'when a line of its front matter alone changes, '
    'then that line went and came, a line each, and the paragraph stands.',
    () {
      final page = pageOf(
        was: '---\ntitle: Backups\norder: 1\n---\n\nA copy is kept.\n',
        now: '---\ntitle: Backups\norder: 2\n---\n\nA copy is kept.\n',
      );

      expect(partsOf(page!), [
        '= line 1',
        '= line 2',
        '− line 3',
        '+ line 3',
        '= line 4',
        '= A copy is kept.',
      ]);
    },
  );

  test('Given a file that came, '
      'when its page is read, '
      'then every block of it is new.', () {
    final page = pageOf(was: null, now: '# Backups\n\nA copy is kept.\n');

    expect(partsOf(page!), ['+ Backups', '+ A copy is kept.']);
  });

  test('Given a file that went, '
      'when its page is read, '
      'then every block of it is gone.', () {
    final page = pageOf(was: '# Backups\n\nA copy is kept.\n', now: null);

    expect(partsOf(page!), ['− Backups', '− A copy is kept.']);
  });

  test('Given a file of blank lines alone, '
      'when its page is read, '
      'then it has none.', () {
    final page = pageOf(was: null, now: '\n\n');

    expect(page, isNull);
  });

  test(
    "Given a paragraph with a link, "
    "when the link's address alone changes, "
    'then its words stand once, the old address and the new one after them.',
    () {
      final page = pageOf(
        was: 'Read [the guide](old.md) before it.\n',
        now: 'Read [the guide](new.md) before it.\n',
      );

      expect(partsOf(page!), [
        '± Read the guide [-old.md-] {+new.md+} before it.',
      ]);
    },
  );

  test('Given a paragraph of prose, '
      'when a picture named by the same words takes its place, '
      'then the prose is gone, and the picture new.', () {
    final page = pageOf(
      was: 'The deployment screen\n',
      now: '![The deployment screen](screen.png)\n',
    );

    expect(partsOf(page!), [
      '− The deployment screen',
      '+ The deployment screen',
    ]);
  });

  test(
    'Given a picture among the words of a paragraph, '
    "when the picture's address alone changes, "
    'then its name stands once, the old address and the new one after it.',
    () {
      final page = pageOf(
        was: 'Moor at ![the pier](old.png) first.\n',
        now: 'Moor at ![the pier](new.png) first.\n',
      );

      expect(partsOf(page!), [
        '± Moor at the pier [-old.png-] {+new.png+} first.',
      ]);
    },
  );

  test(
    'Given a picture among the words of a paragraph, '
    'when a word that names it changes, '
    'then its name stands with the old word and the new one, and the picture once after it.',
    () {
      final page = pageOf(
        was: 'Moor at ![the old pier](pier.png) first.\n',
        now: 'Moor at ![the new pier](pier.png) first.\n',
      );

      expect(partsOf(page!), ['± Moor at the [-old-] {+new+} pier ▣ first.']);
    },
  );

  test(
    'Given a picture among the words of a paragraph, '
    'when all its name changes, '
    'then the old name stands before the new one, and the picture once after them.',
    () {
      final page = pageOf(
        was: 'Moor at ![quay](pier.png) before the tide turns.\n',
        now: 'Moor at ![pier](pier.png) before the tide turns.\n',
      );

      expect(partsOf(page!), [
        '± Moor at [-quay-] {+pier+} ▣ before the tide turns.',
      ]);
    },
  );

  test('Given a picture among the words of a paragraph, '
      'when a word that names it changes, and its address, '
      'then the old address and the new one stand after its name.', () {
    final page = pageOf(
      was: 'Moor at ![the old pier](old.png) first.\n',
      now: 'Moor at ![the new pier](new.png) first.\n',
    );

    expect(partsOf(page!), [
      '± Moor at the [-old-] {+new+} pier [-old.png-] {+new.png+} first.',
    ]);
  });

  group('Given a file that defines its two links at its foot,', () {
    const foot = '[chart]: chart.md\n[ci]: https://ci.example\n';
    const file = 'See the [chart] and the [build][ci].\n\n$foot';

    test('when it is read by itself, '
        'then its page has its paragraph alone.', () {
      final page = PageChange.whole(file);

      expect(partsOf(page!), ['= See the chart and the build.']);
    });

    test('when its paragraph changes, '
        'then the definitions are nowhere on its page.', () {
      final page = pageOf(was: file, now: file.replaceFirst('See', 'Read'));

      expect(partsOf(page!), ['± [-See-] {+Read+} the chart and the build.']);
    });

    test('when one of them changes, '
        'then that one alone stands, the old over the new.', () {
      final page = pageOf(
        was: file,
        now: file.replaceFirst('https://ci.example', 'https://build.example'),
      );

      expect(partsOf(page!), [
        '= See the chart and the build.',
        '− line 4',
        '+ line 4',
      ]);
    });

    test('when it is read by itself, '
        'then its paragraph answers for their lines.', () {
      final page = PageChange.whole(file);

      expect(page!.parts.single.nowLines, (first: 1, last: 4));
    });
  });

  test('Given a file that defines a link over its one paragraph, '
      'when it is read by itself, '
      'then the paragraph answers for the lines over it.', () {
    final page = PageChange.whole('[chart]: chart.md\n\nSee the [chart].\n');

    expect(page!.parts.single.nowLines, (first: 1, last: 3));
  });

  test('Given a file with a footnote, '
      'when it is read by itself, '
      "then the footnote's words stand on its page.", () {
    final page = PageChange.whole('An old chart.[^1]\n\n[^1]: Of 1912.\n');

    expect([for (final part in page!.parts) part.block.written], [false, true]);
  });

  test(
    "Given a page's rows, two of them links' definitions, one of which came, "
    'when what they say is looked for, '
    'then the one that came is found, and not the other.',
    () {
      final rows = pageRowsOf(
        'Read on.\n\n[chart]: harbor.md\n[tides]: harbor-tides.md\n',
      );

      final found = foundIn(rows, 'harbor', came: {4});

      expect([for (final each in found) each.row.line], [4]);
    },
  );

  test('Given a paragraph, '
      'when a word of it is made bold, '
      'then the word went and came.', () {
    final page = pageOf(
      was: 'A restore signs every device out.\n',
      now: 'A restore signs **every** device out.\n',
    );

    expect(partsOf(page!), [
      '± A restore signs [-every-] {+every+} device out.',
    ]);
  });

  test('Given a paragraph on two lines, '
      'when its words stay and its lines break elsewhere, '
      'then it stands once, edited, none of its words marked.', () {
    final page = pageOf(
      was: 'A copy is kept\nevery night here.\n',
      now: 'A copy is\nkept every night here.\n',
    );

    expect(partsOf(page!), ['± A copy is kept every night here.']);
  });

  test(
    'Given two paragraphs with a blank line between, '
    'when the blank line alone goes, joining them, '
    'then the one paragraph stands with what joined it as new, and what stood apart as gone.',
    () {
      final page = pageOf(
        was: 'one two three four\n\nfive six\n',
        now: 'one two three four\nfive six\n',
      );

      expect(partsOf(page!), [
        '± one two three four {+five six+}',
        '− five six',
      ]);
    },
  );

  test('Given two paragraphs with two blank lines between, '
      'when one of the blank lines goes, '
      'then both stand as they did, in the change.', () {
    final page = pageOf(
      was: 'A copy is kept.\n\n\nIt stays here.\n',
      now: 'A copy is kept.\n\nIt stays here.\n',
    );

    expect(
      (
        parts: partsOf(page!).join('\n'),
        changes: page.parts.map((part) => part.changes.single).join(' '),
      ),
      (parts: '= A copy is kept.\n= It stays here.', changes: '0 0'),
    );
  });

  test('Given a paragraph on two lines, '
      'when a blank line comes between them, '
      'then what stays of it stands once, and what is apart now is new.', () {
    final page = pageOf(
      was: 'one two three four\nfive six\n',
      now: 'one two three four\n\nfive six\n',
    );

    expect(partsOf(page!), ['± one two three four [-five six-]', '+ five six']);
  });

  test("Given an .mdx file with a component's tags around a paragraph, "
      'when a word of the paragraph changes, '
      'then the tags stand as their lines and the paragraph as its words.', () {
    final page = pageOf(
      was: '<Note>\n\nA copy is kept every night.\n\n</Note>\n',
      now: '<Note>\n\nA copy is kept every hour.\n\n</Note>\n',
      mdx: true,
    );

    expect(partsOf(page!), [
      '= line 1',
      '± A copy is kept every [-night-] {+hour+}.',
      '= line 5',
    ]);
  });

  test(
    'Given a file whose blank lines, fences and table rule stand between its blocks, '
    'when its page is read, '
    'then each of its lines is some one part\'s to answer for, in order.',
    () {
      const text =
          '# Backups\n\n\nA copy.\n\n```sh\nstop\n```\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n';
      final page = pageOf(was: null, now: text);

      expect(
        [
          for (final part in page!.parts)
            for (
              var line = part.nowLines!.first;
              line <= part.nowLines!.last;
              line++
            )
              line,
        ],
        [for (var line = 1; line <= 13; line++) line],
      );
    },
  );

  group('Given a paragraph with a word changed, bold and in a link,', () {
    late PageChange page;

    setUp(() {
      page = pageOf(
        was: 'Read **the old** [guide](a.md) first.\n',
        now: 'Read **the new** [guide](a.md) first.\n',
      )!;
    });

    test(
      'when its pieces are read, '
      'then each that stands says where it starts in the text at its own end.',
      () {
        final part = page.parts.single;
        final texts = {
          PageWord.went: part.was!.words.single.text,
          PageWord.came: part.now!.words.single.text,
          PageWord.stays: part.now!.words.single.text,
        };

        expect([
          for (final (:word, :run, :at) in part.pieces.single)
            if (at != null)
              texts[word]!.substring(at, at + run.words.length) == run.words,
        ], everyElement(isTrue));
      },
    );
  });
}
