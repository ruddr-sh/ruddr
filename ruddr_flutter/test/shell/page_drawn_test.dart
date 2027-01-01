import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/shell/read_selection.dart'
    show noteWordsLabel;

import '../support/app.dart' show mouseIn;
import '../support/keys.dart' show pressKey;
import '../support/pages.dart' show letPageSettle;
import '../support/read_page.dart';
import '../support/selection.dart' show inBar;

// A Markdown page as the app draws it where you read it ([DrawnSurface]; docs.md,
// *You type into the page*; A756): what it tells of your presses, and what it does
// with what the app asks of a page's view.

/// A harbor's page of its tides.
const _tides = '''
# Tides

High water comes twelve minutes later each day.

- Read the gauge
- Sound the bar

## Moorings

The harbor master keeps the [list](berths.md) and the [chart](https://tides.example/chart).
''';

const _highWater = 'High water comes twelve minutes later each day.';
const _keeps = 'The harbor master keeps the list and the chart.';

const _main = 'html > body:nth-child(2) > main:nth-child(1)';

/// A page of 120 berths, each a paragraph, with a heading over berth 100.
final _berths = [
  for (var n = 1; n <= 120; n++) ...[if (n == 100) '## The far quay', berth(n)],
].join('\n\n');

void main() {
  testWidgets("Given a page's paragraph, "
      'when it is clicked with Ctrl held, '
      'then a note on it is asked for, by its place and its words.', (
    tester,
  ) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await clickRead(
      tester,
      _highWater,
      'twelve',
      held: LogicalKeyboardKey.controlLeft,
    );

    final note = told.whereType<PageNoteClick>().single;
    expect(note.path, '$_main > p:nth-child(2)');
    expect(note.text, _highWater);
    expect(note.words, isNull);
  });

  testWidgets("Given a page's paragraph, "
      'when it is clicked with Ctrl held, '
      'then the note asked for stands round its words.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);
    final words = tester.getRect(textOfRead(_highWater));

    await clickRead(
      tester,
      _highWater,
      'twelve',
      held: LogicalKeyboardKey.controlLeft,
    );

    expect(
      told.whereType<PageNoteClick>().single.rect,
      rectMoreOrLessEquals(words, epsilon: .5),
    );
  });

  testWidgets("Given a page's paragraph, "
      'when it is clicked with no key held, '
      'then no note is asked for.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await clickRead(tester, _highWater, 'twelve');

    expect(told.whereType<PageNoteClick>(), isEmpty);
  });

  testWidgets("Given a page's paragraph, two of its words selected, "
      'when the bar over them is asked for a note, '
      'then a note on those words is asked for, by where they start in it.', (
    tester,
  ) async {
    final (surface: _, :told) = await readPage(tester, _tides);
    await dragRead(tester, block: _highWater, from: 'twelve', to: 'minutes');

    await tester.tap(inBar(noteWordsLabel));
    await letPageSettle(tester);

    final note = told.whereType<PageNoteClick>().single;
    expect(note.path, '$_main > p:nth-child(2)');
    expect(note.words, const QuotedWords(text: 'twelve minutes', start: 17));
  });

  testWidgets("Given a page's list, words of its two items selected, "
      'when the bar over them is asked for a note, '
      'then a note on them in the list that holds both is asked for.', (
    tester,
  ) async {
    final (surface: _, :told) = await readPage(tester, _tides);
    await dragRead(
      tester,
      block: 'Read the gauge',
      from: 'gauge',
      toBlock: 'Sound the bar',
      to: 'Sound',
    );

    await tester.tap(inBar(noteWordsLabel));
    await letPageSettle(tester);

    final note = told.whereType<PageNoteClick>().single;
    expect(note.path, '$_main > ul:nth-child(3)');
    expect(note.words, const QuotedWords(text: 'gauge Sound', start: 9));
  });

  group("Given a page of a file of Files', whose notes are on its lines,", () {
    testWidgets('when an item of its list is clicked with Ctrl held, '
        "then a note on that item's line is asked for.", (tester) async {
      final (surface: _, :told) = await readPage(tester, _tides, onLines: true);

      await clickRead(
        tester,
        'Sound the bar',
        'Sound',
        held: LogicalKeyboardKey.controlLeft,
      );

      expect(told.whereType<PageNoteClick>().single.lines, (first: 6, last: 6));
    });

    testWidgets('when words from its paragraph to its first item are noted, '
        'then a note on the lines of both, and those between, is asked for.', (
      tester,
    ) async {
      final (surface: _, :told) = await readPage(tester, _tides, onLines: true);
      await dragRead(
        tester,
        block: _highWater,
        from: 'later',
        toBlock: 'Read the gauge',
        to: 'Read',
      );

      await tester.tap(inBar(noteWordsLabel));
      await letPageSettle(tester);

      final note = told.whereType<PageNoteClick>().single;
      expect(note.lines, (first: 3, last: 5));
      expect(note.words, isNull);
    });

    testWidgets('when a link to a file beside it is clicked, '
        'then Files is asked for the file, as the link names it.', (
      tester,
    ) async {
      final (surface: _, :told) = await readPage(tester, _tides, onLines: true);

      await clickRead(tester, _keeps, 'list');

      expect(told.whereType<PageFileLink>().single.address, 'berths.md');
    });
  });

  testWidgets("Given a page's link to the web, "
      'when it is clicked, '
      'then it is asked to open beside the page.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await clickRead(tester, _keeps, 'chart');

    expect(
      told.whereType<PageLink>().single.link,
      SiteLink(Uri.parse('https://tides.example/chart'), LinkWay.front),
    );
  });

  testWidgets("Given a page's link to the web, "
      'when it is clicked with Shift held, '
      'then it is asked to open as a Glance.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await clickRead(
      tester,
      _keeps,
      'chart',
      held: LogicalKeyboardKey.shiftLeft,
    );

    expect(
      told.whereType<PageLink>().single.link,
      SiteLink(Uri.parse('https://tides.example/chart'), LinkWay.glance),
    );
  });

  testWidgets("Given a page's link to the web, "
      'when it is clicked with the wheel, '
      'then it is asked to open behind.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await middleClickRead(tester, _keeps, 'chart');

    expect(
      told.whereType<PageLink>().single.link,
      SiteLink(Uri.parse('https://tides.example/chart'), LinkWay.behind),
    );
  });

  testWidgets("Given a page's link to the web, "
      'when it is clicked with Ctrl held, '
      'then its paragraph is noted, and nothing opens.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides);

    await clickRead(
      tester,
      _keeps,
      'chart',
      held: LogicalKeyboardKey.controlLeft,
    );

    expect([for (final event in told) event.runtimeType], [PageNoteClick]);
  });

  testWidgets('Given a page on the phone, '
      'when a finger is held on its paragraph, '
      'then a note on it is asked for.', (tester) async {
    final (surface: _, :told) = await readPage(tester, _tides, width: 400);

    await tester.longPress(textOfRead(_highWater));
    await letPageSettle(tester);

    expect(told.whereType<PageNoteClick>().single.text, _highWater);
  });

  testWidgets('Given a page with a question pinned to its first paragraph, '
      'when its next version has nothing in it, '
      'then the question is found nowhere on it.', (tester) async {
    final (:surface, told: _) = await readPage(tester, _berths);
    const pinned = PageLayer(
      questions: [LayerQuestion(id: 'd1', on: 'p')],
      follows: true,
    );
    final before = await surface.layer(pinned);

    await surface.shows('');
    final after = await surface.layer(pinned);
    await letPageSettle(tester);

    expect(
      (before: before.questionsOn['d1'], after: after.questionsOn['d1']),
      (before: berth(1), after: null),
    );
  });

  group(
    'Given a page of 120 berths, with your notes on the 2nd and on one that is gone,',
    () {
      late ReadPage page;

      Future<LayerFound> follow(WidgetTester tester) async {
        page = await readPage(tester, _berths);
        final found = await page.surface.layer(
          PageLayer(
            notes: [
              LayerNote(
                id: 'n1',
                path: '$_main > p:nth-child(2)',
                text: berth(2),
              ),
              const LayerNote(
                id: 'n2',
                path: '$_main > pre:nth-child(300)',
                text: 'No boat stays past October.',
              ),
            ],
            follows: true,
          ),
        );
        await letPageSettle(tester);
        return found;
      }

      testWidgets('when they are put on it, '
          'then the first is found on its paragraph, and the other is not.', (
        tester,
      ) async {
        final found = await follow(tester);

        expect(found.notes, {'n1': 1, 'n2': null});
      });

      testWidgets('when it is scrolled 30 px down, '
          'then the first is told to stand where its paragraph is drawn.', (
        tester,
      ) async {
        await follow(tester);

        await page.surface.scrollTo(30);
        await letPageSettle(tester);

        final places = page.told.whereType<PagePlaces>().last;
        expect(places.y, 30);
        expect(
          places.notes['n1'],
          rectMoreOrLessEquals(
            tester.getRect(textOfRead(berth(2))),
            epsilon: .5,
          ),
        );
        expect(places.notes['n2'], isNull);
      });
    },
  );

  testWidgets("Given a page's paragraph, "
      'when what you have open is on it, '
      'then the ring stands round it.', (tester) async {
    final (:surface, told: _) = await readPage(tester, _tides);

    await surface.layer(
      const PageLayer(
        ring: (path: '$_main > p:nth-child(2)', text: _highWater),
      ),
    );
    await letPageSettle(tester);

    expect(ringedOnRead(tester), _highWater);
  });

  testWidgets(
    "Given a page whose paragraph and whose list's second item changed since you last looked, "
    'when it shows, '
    'then both are outlined.',
    (tester) async {
      final (:surface, told: _) = await readPage(tester, _tides);

      await surface.layer(
        const PageLayer(
          changes: [
            'html>body:nth-child(2)>main:nth-child(1)>p:nth-child(2)',
            'html>body:nth-child(2)>main:nth-child(1)>ul:nth-child(3)>li:nth-child(2)',
          ],
        ),
      );
      await letPageSettle(tester);

      expect(changedOnRead(tester), '$_highWater Sound the bar');
    },
  );

  testWidgets('Given a page, the mouse on its paragraph, '
      'when it is told that Ctrl is held, and then that it is let go, '
      'then the paragraph is outlined for as long as it is held.', (
    tester,
  ) async {
    final (:surface, told: _) = await readPage(tester, _tides);
    final mouse = await mouseIn(tester);
    await mouse.moveTo(tester.getCenter(textOfRead(_highWater)));

    await surface.ctrl(true);
    await letPageSettle(tester);
    final held = notableOnRead(tester);
    await surface.ctrl(false);
    await letPageSettle(tester);

    expect(
      (held: held, letGo: notableOnRead(tester)),
      (held: _highWater, letGo: ''),
    );
  });

  testWidgets(
    'Given a page of 120 berths, a question on its first heading of the second level, '
    'when the question is put on it, '
    'then it is found there, called by that heading.',
    (tester) async {
      final (:surface, told: _) = await readPage(tester, _berths);

      final found = await surface.layer(
        const PageLayer(
          questions: [LayerQuestion(id: '7', on: 'main > h2:nth-of-type(1)')],
        ),
      );

      expect(found.questions, {'7': 99});
      expect(found.questionsOn['7'], contains('The far quay'));
    },
  );

  group('Given a page of 120 berths, read from its top,', () {
    testWidgets('when it is taken to berth 90, '
        "then berth 90 stands in the middle of its window.", (tester) async {
      final (:surface, told: _) = await readPage(tester, _berths);

      await _asked(
        tester,
        surface.go(null, path: '$_main > p:nth-child(90)', text: berth(90)),
      );

      expect(
        tester.getCenter(textOfRead(berth(90))).dy,
        moreOrLessEquals(350, epsilon: 1),
      );
    });

    testWidgets(
      'when it is taken to berth 90 with a sheet over the lower half of its window, '
      'then berth 90 stands in the middle of the half above the sheet.',
      (tester) async {
        final (:surface, told: _) = await readPage(tester, _berths);

        await _asked(
          tester,
          surface.go(
            null,
            path: '$_main > p:nth-child(90)',
            text: berth(90),
            covered: .5,
          ),
        );

        expect(
          tester.getCenter(textOfRead(berth(90))).dy,
          moreOrLessEquals(175, epsilon: 1),
        );
      },
    );

    testWidgets(
      'when the block on line 179 is asked to stand 40 px down its window, '
      'then berth 90, which is on that line, stands there.',
      (tester) async {
        final (:surface, told: _) = await readPage(tester, _berths);

        await _asked(
          tester,
          surface.standBlock((first: 179, last: 179), at: 40),
        );

        expect(
          tester.getTopLeft(textOfRead(berth(90))).dy,
          moreOrLessEquals(40, epsilon: 1),
        );
      },
    );

    testWidgets('when it is scrolled until berth 60 stands first, '
        "then the block you read is berth 60's, where it stands.", (
      tester,
    ) async {
      final (:surface, told: _) = await readPage(tester, _berths);
      await surface.standBlock((first: 119, last: 119), at: 0);
      await letPageSettle(tester);

      final read = await surface.blockRead();

      expect(read?.lines, (first: 119, last: 119));
      expect(read?.at, moreOrLessEquals(0, epsilon: 1));
    });

    testWidgets(
      'when it is scrolled to its end, '
      'then its last berth stands inside the window, with its room under it.',
      (tester) async {
        final (:surface, told: _) = await readPage(tester, _berths);

        await _asked(tester, surface.scrollTo(100000));

        expect(tester.getRect(textOfRead(berth(120))).bottom, lessThan(700));
      },
    );
  });

  group('Given a page of 120 berths, clicked,', () {
    testWidgets('when End is pressed, '
        'then its last berth is in sight.', (tester) async {
      await readPage(tester, berthsTo(120));
      await clickRead(tester, berth(1), 'boat');

      await pressKey(tester, LogicalKeyboardKey.end);
      await letPageSettle(tester);

      expect(isReadInSight(tester, berth(120)), isTrue);
    });

    testWidgets('when End is pressed, then Home, '
        'then it is at its top again.', (tester) async {
      await readPage(tester, berthsTo(120));
      await clickRead(tester, berth(1), 'boat');
      await pressKey(tester, LogicalKeyboardKey.end);
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.home);
      await letPageSettle(tester);

      expect(depthOfRead(tester), 0);
    });

    testWidgets(
      'when Space is pressed, '
      'then it goes on by less than its view, the last berths read in sight still.',
      (tester) async {
        await readPage(tester, berthsTo(120), height: 700);
        await clickRead(tester, berth(1), 'boat');

        await pressKey(tester, LogicalKeyboardKey.space);
        await letPageSettle(tester);

        expect(depthOfRead(tester), inExclusiveRange(350, 700));
      },
    );
  });

  testWidgets('Given a page that opens with HTML, '
      'when it shows, '
      'then the HTML stands as its text.', (tester) async {
    await readPage(tester, '<div align="center">\n  <b>Harbor</b>\n</div>\n');

    expect(readBlock('<div align="center">'), findsOneWidget);
    expect(readBlock('  <b>Harbor</b>'), findsOneWidget);
  });

  testWidgets(
    'Given a page with math among its words and on a line of its own, '
    'when it shows, '
    'then the math stands as its text.',
    (tester) async {
      const among = r'High is $h = a_1 + b_1$ at the wall.';
      const alone = r'$$h = \sum_{i=1}^{n} a_i \cos(w_i t)$$';

      await readPage(tester, '$among\n\n$alone\n');

      expect(readBlock(among), findsOneWidget);
      expect(readBlock(alone), findsOneWidget);
    },
  );
}

/// Waits for what the page was [asked], and out what that moves.
Future<void> _asked(WidgetTester tester, Future<void> asked) async {
  await letPageSettle(tester);
  await asked;
  await letPageSettle(tester);
}
