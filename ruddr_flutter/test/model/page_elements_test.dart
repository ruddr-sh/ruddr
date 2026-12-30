import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_change.dart';
import 'package:ruddr_flutter/src/model/page_changes.dart';
import 'package:ruddr_flutter/src/model/page_elements.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';

import '../support/page_typing.dart';

// What a note on a Markdown page is on ([PageElements]; A756): the elements of
// the page the server draws of the file, by the blocks the app draws.

/// The page a harbor keeps of its tides, with each kind of block.
const _tides = '''
# Tides

High water comes **twelve minutes** later each day.

- Read the *gauge*
  - Write down the wind
- Sound the bar

> [!NOTE]
> The chart is two years old.

```dart
int minutes = 12;
int days = 1;
```

| Day | High water |
|---|---|
| Monday | Noon |
| Tuesday | Noon |
''';

const _page = 'html > body:nth-child(2) > main:nth-child(1)';

List<PagePart> _partsOf(String text) =>
    PageChange.read(was: text, now: text, changes: const [])!.parts;

/// The element a note on the part that reads [words] is on.
PageElement _on(String text, String words) {
  final parts = _partsOf(text);
  final at = parts.indexWhere(
    (part) =>
        [for (final each in part.block.words) each.text].join(' ') == words,
  );
  return PageElements(parts).of(at);
}

void main() {
  test("Given a page's paragraph, "
      'when a note goes on it, '
      'then it is on the page\'s second element, by its words.', () {
    final on = _on(_tides, 'High water comes twelve minutes later each day.');

    expect(on.path, '$_page > p:nth-child(2)');
    expect(on.text, 'High water comes twelve minutes later each day.');
  });

  test("Given an item with another list in it, "
      'when a note goes on it, '
      'then it is on the item, the words of that list among its own.', () {
    final on = _on(_tides, 'Read the gauge');

    expect(on.path, '$_page > ul:nth-child(3) > li:nth-child(1)');
    expect(on.text, 'Read the gauge Write down the wind');
  });

  test("Given an item in another item's list, after a word in italics, "
      'when a note goes on it, '
      "then its list is that item's second element.", () {
    expect(
      _on(_tides, 'Write down the wind').path,
      '$_page > ul:nth-child(3) > li:nth-child(1) > ul:nth-child(2) > '
      'li:nth-child(1)',
    );
  });

  test('Given the item after one that holds a list, '
      'when a note goes on it, '
      'then it is on the second of the same list.', () {
    expect(
      _on(_tides, 'Sound the bar').path,
      '$_page > ul:nth-child(3) > li:nth-child(2)',
    );
  });

  test("Given an alert's words, "
      'when a note goes on them, '
      "then they are the quote's second element, after its name.", () {
    expect(
      _on(_tides, 'The chart is two years old.').path,
      '$_page > blockquote:nth-child(4) > p:nth-child(2)',
    );
  });

  test("Given a code block's second line, "
      'when a note goes on it, '
      'then it is on that line of the code.', () {
    expect(
      _on(_tides, 'int days = 1;').path,
      '$_page > pre:nth-child(5) > code:nth-child(1) > span:nth-child(2)',
    );
  });

  test(
    "Given a table's second row under its head, "
    'when a note goes on it, '
    "then it is on the second row of the table's body, its cells' words a space apart.",
    () {
      final on = _on(_tides, 'Tuesday Noon');

      expect(
        on.path,
        '$_page > table:nth-child(6) > tbody:nth-child(2) > tr:nth-child(2)',
      );
      expect(on.text, 'Tuesday Noon');
    },
  );

  group('Given a note on a paragraph, by its place and its words,', () {
    const words = 'High water comes twelve minutes later each day.';
    const path = '$_page > p:nth-child(2)';

    test('when a paragraph is written over it, '
        'then the note stands on it still.', () {
      final parts = _partsOf(
        _tides.replaceFirst('High water', 'A new paragraph.\n\nHigh water'),
      );

      final noted = PageElements(parts).noted(path, words)!;

      expect(parts[noted.element.from].block.words.single.text, words);
    });

    test('when its words are written anew, '
        'then the note stands on what is at its place.', () {
      final parts = _partsOf(
        _tides.replaceFirst('later each day', 'later on each day'),
      );

      final noted = PageElements(parts).noted(path, words)!;

      expect(
        parts[noted.element.from].block.words.single.text,
        'High water comes twelve minutes later on each day.',
      );
    });

    test('when the page has nothing left but its heading, '
        'then the note stands nowhere.', () {
      final parts = _partsOf('# Tides');

      expect(PageElements(parts).noted(path, words), isNull);
    });
  });

  test('Given a note on two words of a paragraph, '
      'when the paragraph goes into an item, more words before it, '
      'then the note stands on those words there.', () {
    final parts = _partsOf(
      '# Tides\n\n- At the wall, high water comes twelve minutes later.\n',
    );

    final noted = PageElements(parts).noted(
      '$_page > p:nth-child(2)',
      'High water comes twelve minutes later each day.',
      words: const QuotedWords(text: 'twelve minutes', start: 17),
    )!;

    final on = parts[noted.element.from].block.words.single.text;
    final (:from, :to) = noted.words!.single.single.single;
    expect(noted.element.tag, 'li');
    expect(on.substring(from, to), 'twelve minutes');
  });

  test('Given two paragraphs of a page, '
      'when a note goes on words from the one into the other, '
      'then it is on what holds both.', () {
    final elements = PageElements(_partsOf('# Tides\n\nHigh.\n\nLow.\n'));

    expect(elements.holding(1, 3).path, _page);
  });

  group("Given a page's list, its second item with another list in it,", () {
    late PageElements elements;

    setUp(
      () => elements = PageElements(
        _partsOf('# Tides\n\n- Gauge\n- Wind\n  - North\n  - South\n\nHigh.\n'),
      ),
    );

    test('when the block on the inner list\'s line is looked for, '
        'then it is the inner item, on its line alone.', () {
      final on = elements.byLines((first: 5, last: 5));

      expect(on?.text, 'North');
      expect(on?.lines, (first: 5, last: 5));
    });

    test(
      'when the block on the outer item\'s line is looked for, '
      "then it is that item, on its own line and those of what it holds.",
      () {
        final on = elements.byLines((first: 4, last: 4));

        expect(on?.text, 'Wind North South');
        expect(on?.lines, (first: 4, last: 6));
      },
    );

    test('when a way leads to a line past its end, '
        'then it lands on the last block before it.', () {
      final on = elements.landingOn((first: 40, last: 41));

      expect(on?.text, 'High.');
    });
  });

  test("Given a page's code block between its fences, "
      "when the block on its first fence's line is looked for, "
      'then it is the whole of the code block, its fences too.', () {
    final elements = PageElements(_partsOf(_tides));

    final on = elements.byLines((first: 12, last: 12));

    expect(on?.tag, 'pre');
    expect(on?.lines, (first: 12, last: 15));
  });

  group('Given a page with two headings of the second level,', () {
    late PageElements elements;

    setUp(
      () => elements = PageElements(
        _partsOf('# Tides\n\n## The wall\n\nHigh.\n\n## The quay\n\nLow.\n'),
      ),
    );

    test('when a link names the second, '
        'then it is found by the name GitHub gives it.', () {
      expect(elements.heading('#the-quay')?.text, 'The quay');
    });

    test("when a question's selector names the second of its tag, "
        'then it is found.', () {
      expect(elements.select('main > h2:nth-of-type(2)')?.text, 'The quay');
    });

    test("when a question's selector names the second element of the page, "
        'then the first heading of the second level is found.', () {
      expect(elements.select('main > :nth-child(2)')?.text, 'The wall');
    });

    test("when a question's selector names a class, which no block has, "
        'then nothing is found.', () {
      expect(elements.select('.quay'), isNull);
    });
  });

  group(
    'Given a page of two paragraphs, the first with a link, and a task done,',
    () {
      late PageElements elements;

      setUp(
        () => elements = PageElements(
          _partsOf(
            '# Tides\n\nSee the [chart](chart.md).\n\nHigh at noon.\n\n'
            '- [x] Gauge\n',
          ),
        ),
      );

      test("when a question's selector names the last paragraph, "
          'then the second is found.', () {
        expect(elements.select('p:last-of-type')?.text, 'High at noon.');
      });

      test("when a question's selector names the link, "
          'then the paragraph that holds it is found.', () {
        expect(elements.select('a[href]')?.text, 'See the chart.');
      });

      test("when a question's selector names the box that is checked, "
          'then its item is found.', () {
        expect(elements.select('input:checked')?.text, 'Gauge');
      });

      test(
        "when a question's selector names the page's third block from its root, "
        'then the second paragraph is found.',
        () {
          final on = elements.select(
            'html > body:nth-child(2) > main:nth-child(1) > p:nth-child(3)',
          );

          expect(on?.text, 'High at noon.');
        },
      );
    },
  );

  group(
    'Given a page of a list with - and one of tasks with * right under it,',
    () {
      late PageElements elements;

      setUp(
        () => elements = PageElements(
          _partsOf('- Gauge\n- Wind\n\n* [x] Bar\n* [ ] Wall\n'),
        ),
      );

      test("when a question's selector names the second list, "
          'then the tasks are found, and none of the first list.', () {
        expect(elements.select('ul:nth-of-type(2)')?.text, 'Bar Wall');
      });

      test("when a question's selector names a list of tasks, "
          'then the tasks are found, and none of the first list.', () {
        expect(elements.select('ul.contains-task-list')?.text, 'Bar Wall');
      });

      test('when a note is made on the first task, '
          'then it is on the first item of the second list.', () {
        expect(
          elements.of(2).path,
          '$_page > ul:nth-child(2) > li:nth-child(1)',
        );
      });
    },
  );

  group('Given a page of a file with nothing in it,', () {
    late PageElements elements;

    setUp(() => elements = PageElements(const []));

    test("when a question's selector names a paragraph, "
        'then nothing is found.', () {
      expect(elements.select('p'), isNull);
    });

    test(
      'when a note on the whole of the page as it read before is looked for, '
      'then it stands on a page that says nothing.',
      () {
        final noted = elements.noted(_page, 'High water comes at noon.');

        expect(noted?.element.text, '');
      },
    );
  });

  test("Given a page's table, "
      "when a question's selector names a cell of its second row, "
      'then that row is found.', () {
    final elements = PageElements(
      _partsOf(
        '| Day | Water |\n|---|---|\n| Monday | High |\n| Tuesday | Low |\n',
      ),
    );

    final on = elements.select('tbody > tr:nth-child(2) > td:last-child');

    expect(on?.text, 'Tuesday Low');
  });

  test(
    'Given a page typed in, whose list of three is read an item at a time, '
    'when what a note on its third item is on is asked for, '
    'then it is the third of the one list, as on the page the server draws.',
    () {
      final typing = typingIn(
        '# Tides¦\n\n- Moor\n- Sound the bar\n- Log it\n',
      );

      final elements = PageElements.typed(typing.rows, typing.page);

      expect(elements.of(3).path, '$_page > ul:nth-child(2) > li:nth-child(3)');
    },
  );

  group('Given notes on words of a paragraph and on its whole,', () {
    late PageElements elements;
    late PageNoted word;
    late PageNoted whole;

    setUp(() {
      elements = PageElements(_partsOf('High water comes at noon.\n\nLow.\n'));
      const path = '$_page > p:nth-child(1)';
      const text = 'High water comes at noon.';
      word = elements.noted(
        path,
        text,
        words: const QuotedWords(text: 'water', start: 5),
      )!;
      whole = elements.noted(path, text)!;
    });

    test('when words round the first are noted, '
        'then the note takes in the first, and not the one on the whole.', () {
      const words = QuotedWords(text: 'High water comes', start: 0);

      final taken = [
        for (final noted in [word, whole])
          elements.takesIn(elements.of(0), words, noted),
      ];

      expect(taken, [true, false]);
    });

    test('when the paragraph is noted, '
        'then the note takes in both.', () {
      final taken = [
        for (final noted in [word, whole])
          elements.takesIn(elements.of(0), null, noted),
      ];

      expect(taken, [true, true]);
    });
  });

  group('Given a page read again after a change,', () {
    PageChanges changes(String older, String newer) =>
        changesOf(renderedMarkdownOf(older), renderedMarkdownOf(newer))!;

    test('when a word of one item of its list changed, '
        'then that item alone is outlined.', () {
      final outline = changes(
        '# Tides\n\n- Gauge\n- Wind\n',
        '# Tides\n\n- Gauge\n- Rain\n',
      ).outline;

      expect(outline, [
        'html>body:nth-child(2)>main:nth-child(1)>ul:nth-child(2)>li:nth-child(2)',
      ]);
    });

    test('when a table came, '
        'then it is outlined once, as a whole.', () {
      final outline = changes(
        '# Tides\n',
        '# Tides\n\n| Day |\n|---|\n| Monday |\n| Tuesday |\n',
      ).outline;

      expect(outline, [
        'html>body:nth-child(2)>main:nth-child(1)>table:nth-child(2)',
      ]);
    });

    test('when a link leads elsewhere, its words the same, '
        'then its paragraph is outlined.', () {
      final outline = changes(
        'See the [chart](a.md).\n',
        'See the [chart](b.md).\n',
      ).outline;

      expect(outline, [
        'html>body:nth-child(2)>main:nth-child(1)>p:nth-child(1)',
      ]);
    });

    test('when nothing changed but a blank line, '
        'then nothing is outlined.', () {
      final outline = changes('High.\n\nLow.\n', 'High.\n\n\nLow.\n').outline;

      expect(outline, isEmpty);
    });
  });
}
