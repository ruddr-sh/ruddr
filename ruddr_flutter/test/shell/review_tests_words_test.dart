import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/theme/palette.dart' show Palette;

import '../support/app.dart' show mouseIn;
import '../support/captures.dart' show desktopDrawing;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// A test's words in the Tests view (A416): whole, on as many lines as they
// take, the row as tall as they stand, its sign, its mark and what it says
// on its first line.

/// The part of the Tests view's row that reads [words] drawing [text]
/// alone, as its sign.
Finder _drawnOn(String words, String text) => find.descendant(
  of: testRow(words),
  matching: find.byWidgetPredicate(
    (widget) => widget is RichText && widget.text.toPlainText() == text,
  ),
);

/// The rails of the Tests view's row that reads [words], one for each group
/// over it, in the theme's line for them.
List<Rect> _railsOf(WidgetTester tester, String words) => [
  for (final rail
      in find
          .descendant(
            of: testRow(words),
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is ColoredBox &&
                  widget.color == Palette.of(tester.element(testsCode)).line2,
            ),
          )
          .evaluate())
    MatrixUtils.transformRect(
      rail.renderObject!.getTransformTo(null),
      Offset.zero & rail.size!,
    ),
];

void main() {
  readsSemantics();

  group(
    'Given a review whose tests say more than a line of the view holds, given the window,',
    () {
      late FakeBackend backend;

      setUp(() => backend = BoardTests.backend());

      testWidgets(
        'when Tests is clicked, '
        'then a new test reads whole, on more lines than one, the row after it under them.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          final stands = testWordsIn(tester, BoardTests.replaced);
          expect(
            (
              whole: stands.whole,
              wraps: stands.lines > 1,
              after:
                  inTestsCode(tester, testRow(BoardTests.late)).top >=
                  stands.words.bottom,
            ),
            (whole: true, wraps: true, after: true),
          );
        },
      );

      testWidgets(
        "when Tests is clicked, "
        "then a new test's sign, its mark and its words' first line stand level, over the words' other lines.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          final first = testWordsIn(tester, BoardTests.replaced).first;
          final sign = inTestsCode(tester, _drawnOn(BoardTests.replaced, '+'));
          final mark = inTestsCode(tester, markOf(BoardTests.replaced));
          expect(
            (
              sign: sign.center.dy > first.top && sign.center.dy < first.bottom,
              mark: mark.center.dy > first.top && mark.center.dy < first.bottom,
            ),
            (sign: true, mark: true),
          );
        },
      );

      testWidgets('when Tests is clicked, '
          "then a new test's rail runs down all of its row.", (tester) async {
        await openTestsExpanded(tester, backend);

        final row = tester.getRect(testRow(BoardTests.replaced));
        final rail = _railsOf(tester, BoardTests.replaced).single;
        expect(rail.top, moreOrLessEquals(row.top));
        expect(rail.bottom, moreOrLessEquals(row.bottom));
      });

      testWidgets(
        'when Tests is clicked, '
        "then every row's words stand as far from its foot as from its top.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          for (final words in [
            BoardTests.given,
            BoardTests.replaced,
            BoardTests.late,
            BoardTests.onTime,
            BoardTests.empty,
            BoardTests.asked,
          ]) {
            final stands = testWordsIn(tester, words);
            expect(
              stands.row.bottom - stands.words.bottom,
              moreOrLessEquals(stands.words.top - stands.row.top, epsilon: .01),
              reason: words,
            );
          }
        },
      );

      testWidgets(
        'when Tests is clicked, '
        "then the reworded test's struck and new words all stand in its row, on more lines than one.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          final stands = testWordsIn(tester, BoardTests.late);
          expect(
            (
              drawn: testRowDrawn(tester, BoardTests.late),
              whole: stands.whole,
              wraps: stands.lines > 1,
            ),
            (
              drawn:
                  '~ when a late tram is asked for, then the board says how '
                  'late it ~runs~ ~and~ ~leaves~ ~the~ ~time~ ~it~ ~was~ '
                  '~due~ ~where~ ~it~ ~stood.~ +runs,+ +crosses+ +out+ '
                  '+the+ +time+ +it+ +was+ +due+ +and+ +shows+ +the+ +one+ '
                  '+it+ +is+ +expected+ +at.+',
              whole: true,
              wraps: true,
            ),
          );
        },
      );

      testWidgets('when Tests is clicked, '
          'then a removed test reads whole, on more lines than one.', (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        final stands = testWordsIn(tester, BoardTests.empty);
        expect(
          (whole: stands.whole, wraps: stands.lines > 1),
          (whole: true, wraps: true),
        );
      });

      testWidgets(
        'when Tests is clicked, '
        'then a group reads whole, on more lines than one, its setup level with the first.',
        (tester) async {
          await openTestsExpanded(tester, backend);

          final stands = testWordsIn(tester, BoardTests.given);
          final setup = inTestsCode(
            tester,
            _drawnOn(BoardTests.given, 'setup +2 −1'),
          );
          expect(
            (
              whole: stands.whole,
              wraps: stands.lines > 1,
              level:
                  setup.center.dy > stands.first.top &&
                  setup.center.dy < stands.first.bottom,
              beside: setup.left >= stands.words.right,
            ),
            (whole: true, wraps: true, level: true, beside: true),
          );
        },
      );

      testWidgets(
        'when Tests and then Sentences are clicked, '
        'then a new test reads its whole sentence, on more lines than its title took.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          final nested = testWordsIn(tester, BoardTests.onTime).lines;

          await tester.tap(inTests(find.text('Sentences')));
          await letPageSettle(tester);

          final stands = testWordsIn(
            tester,
            '${BoardTests.given} ${BoardTests.onTime}',
          );
          expect(
            (whole: stands.whole, taller: stands.lines > nested),
            (whole: true, taller: true),
          );
        },
      );

      testWidgets(
        'when Tests and then Sentences are clicked, '
        "then the reworded test's sentence reads whole, its struck and new words in it.",
        (tester) async {
          await openTestsExpanded(tester, backend);

          await tester.tap(inTests(find.text('Sentences')));
          await letPageSettle(tester);

          const sentence = '${BoardTests.given} ${BoardTests.late}';
          expect(
            (
              whole: testWordsIn(tester, sentence).whole,
              ends: testRowDrawn(tester, sentence).endsWith(
                '~stood.~ +runs,+ +crosses+ +out+ +the+ +time+ +it+ '
                '+was+ +due+ +and+ +shows+ +the+ +one+ +it+ +is+ '
                '+expected+ +at.+',
              ),
            ),
            (whole: true, ends: true),
          );
        },
      );

      testWidgets('when Tests is clicked, '
          "then a file's name reads whole in its head and its folder is cut.", (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);

        final folder = tester.renderObject<RenderParagraph>(
          _drawnOn(
            BoardTests.board,
            BoardTests.board.replaceFirst('board_test.dart', ''),
          ),
        );
        expect(
          (
            name: testWordsIn(tester, BoardTests.board).whole,
            folderCut: folder.didExceedMaxLines,
          ),
          (name: true, folderCut: true),
        );
      });

      testWidgets(
        'when Tests is clicked and the pointer comes onto a new test, '
        'then its words stand where they stood, what it says beside their first line.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          final stood = testWordsIn(tester, BoardTests.replaced);

          final mouse = await mouseIn(tester);
          await mouse.moveTo(tester.getCenter(testRow(BoardTests.replaced)));
          await letPageSettle(tester);

          final stands = testWordsIn(tester, BoardTests.replaced);
          final says = inTestsCode(
            tester,
            _drawnOn(BoardTests.replaced, '2 expects'),
          );
          expect(
            (
              row: stands.row,
              words: stands.words,
              level:
                  says.center.dy > stands.first.top &&
                  says.center.dy < stands.first.bottom,
              beside: says.left >= stands.words.right,
            ),
            (row: stood.row, words: stood.words, level: true, beside: true),
          );
        },
      );

      testWidgets('when Tests is clicked and the window is made narrower, '
          'then a new test reads whole on more lines than it did.', (
        tester,
      ) async {
        await openTestsExpanded(tester, backend);
        final wide = testWordsIn(tester, BoardTests.replaced).lines;

        setWindowSize(tester, const Size(900, 800));
        await letPageSettle(tester);

        final stands = testWordsIn(tester, BoardTests.replaced);
        expect(
          (whole: stands.whole, more: stands.lines > wide),
          (whole: true, more: true),
        );
      });

      testWidgets(
        'when Tests is clicked and the window is made wider, '
        'then a new test reads whole on fewer lines than it did, the row after it up to it.',
        (tester) async {
          await openTestsExpanded(tester, backend);
          final narrow = testWordsIn(tester, BoardTests.replaced).lines;

          setWindowSize(tester, const Size(2560, 800));
          await letPageSettle(tester);

          final stands = testWordsIn(tester, BoardTests.replaced);
          expect(
            (
              whole: stands.whole,
              fewer: stands.lines < narrow,
              after: inTestsCode(tester, testRow(BoardTests.late)).top,
            ),
            (whole: true, fewer: true, after: stands.row.bottom),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a review's forty tests, each saying more than a line of a narrow window, scrolled down in a wide one, "
    'when the window is made narrower, '
    "then the row at the view's top stays there.",
    (tester) async {
      String title(int file, int stop) =>
          'when stop $stop of line $file is asked for as the last tram of the '
          'night leaves it, then it says its name.';
      await startWithReview(
        tester,
        StopsTests.backend(files: 2, stops: 20, title: title),
        size: desktopDrawing,
      );
      await openReviewExpanded(tester);
      await tester.tap(testsListRow);
      await letPageSettle(tester);
      await putTestRowAt(tester, title(1, 12), down: 0);

      setWindowSize(tester, const Size(900, 800));
      await letPageSettle(tester);

      final stands = testWordsIn(tester, title(1, 12));
      expect(stands.lines, greaterThan(1));
      expect(stands.row.top, moreOrLessEquals(0, epsilon: .01));
    },
  );

  group(
    'Given a review whose tests say more than a line of the view holds, on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = BoardTests.backend());

      testWidgets(
        'when Tests is tapped, '
        'then a new test, a reworded one, a removed one and their group read whole, on more lines than one.',
        (tester) async {
          await openTestsOnPhone(tester, backend);

          expect(
            [
              for (final words in [
                BoardTests.given,
                BoardTests.replaced,
                BoardTests.late,
                BoardTests.empty,
              ])
                testWordsIn(tester, words),
            ],
            everyElement(
              isA<({Rect row, Rect words, Rect first, int lines, bool whole})>()
                  .having((stands) => stands.whole, 'whole', isTrue)
                  .having((stands) => stands.lines, 'lines', greaterThan(1)),
            ),
          );
        },
      );

      testWidgets(
        "when Tests is tapped, "
        "then a file's long name reads whole in its head, on more lines than one.",
        (tester) async {
          await openTestsOnPhone(tester, backend);

          final stands = testWordsIn(tester, BoardTests.long);
          expect(
            (whole: stands.whole, wraps: stands.lines > 1),
            (whole: true, wraps: true),
          );
        },
      );

      testWidgets(
        'when Tests and then a new test are tapped, '
        'then its words stand where they stood, what it says on a line under them, over its lines.',
        (tester) async {
          await openTestsOnPhone(tester, backend);
          final stood = testWordsIn(tester, BoardTests.replaced);

          await tester.tap(testRow(BoardTests.replaced));
          await letPageSettle(tester);

          final stands = testWordsIn(tester, BoardTests.replaced);
          final openAt = inTestsCode(tester, openAtOf(BoardTests.replaced));
          expect(
            (
              row: stands.row,
              words: stands.words,
              says: saidOn(tester, BoardTests.replaced).join(' | '),
              under: openAt.top >= stands.words.bottom,
              over:
                  openAt.bottom <=
                  testsLines(tester).first.top + precisionErrorTolerance,
            ),
            (
              row: stood.row,
              words: stood.words,
              says: '2 expects | +4 −0',
              under: true,
              over: true,
            ),
          );
        },
      );

      testWidgets('when Tests is tapped and an open test is tapped, '
          'then what it says has folded away with its lines.', (tester) async {
        await openTestsOnPhone(tester, backend);
        await tester.tap(testRow(BoardTests.replaced));
        await letPageSettle(tester);

        await tester.tap(testRow(BoardTests.replaced));
        await letPageSettle(tester);

        expect(
          (
            says: saidOn(tester, BoardTests.replaced).join(' | '),
            lines: testsLines(tester).length,
          ),
          (says: '', lines: 0),
        );
      });

      testWidgets(
        'when Tests and then a new test are tapped and the motion is midway, '
        'then the row after it stands part of the way its line and its lines take it.',
        (tester) async {
          await openTestsOnPhone(tester, backend);
          final before = tester.getRect(testRow(BoardTests.late)).top;

          await tester.tap(testRow(BoardTests.replaced));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getRect(testRow(BoardTests.late)).top;
          await settle(tester);

          final after = tester.getRect(testRow(BoardTests.late)).top;
          expect(midway, allOf(greaterThan(before), lessThan(after)));
        },
      );
    },
  );

  group("Given a review's 1,000 tests, given the window,", () {
    late FakeBackend backend;

    setUp(() => backend = StopsTests.backend(files: 20, stops: 50));

    testWidgets(
      'when Tests is clicked, '
      'then it measured the words of no more rows than the views around its own hold.',
      (tester) async {
        await openTestsExpanded(tester, backend);

        final layout = codeLayoutIn(tester, testsCode);
        expect(
          layout.linesMeasured,
          allOf(
            greaterThan(0),
            lessThanOrEqualTo(codeWindowLines(tester, testsCode)),
          ),
        );
      },
    );

    testWidgets(
      'when Tests is clicked and scrolled down a view at a time, ten times, '
      'then no scroll measured the words of more rows than the views around its own hold.',
      (tester) async {
        await openTestsExpanded(tester, backend);

        final most = await codeMeasuredByViews(tester, testsCode, 10);

        expect(
          most,
          allOf(
            greaterThan(0),
            lessThanOrEqualTo(codeWindowLines(tester, testsCode)),
          ),
        );
      },
    );
  });
}
