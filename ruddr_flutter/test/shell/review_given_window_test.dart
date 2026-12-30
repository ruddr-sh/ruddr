import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PagePane;
import 'package:ruddr_flutter/src/shell/side_widths.dart' show SideWidths;

import '../support/builds.dart';
import '../support/code_cursor.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/side_lines.dart' show leaveWide;
import '../support/threads.dart' show iconNamed;
import 'projects_rail_test.dart' show showView;
import 'review_fold_test.dart' show allOfTheFold, theFold;
import 'code_sideways_test.dart' show acrossIn, reviewOfAdded, swipe;
import 'code_wrap_test.dart' show wrapButton;
import 'review_notes_test.dart' show n1Card;
import 'review_outdated_test.dart' show clickRowInThreads;
import 'side_panel_test.dart' show bodyOf, panelOf;

// Expand gives the window the review that stood docked beside its chat, and
// Collapse docks it again, never another built for either (A353): the panel
// grows from its place and returns to it (motion.md, *Side panel*), its
// code, folds and selection where they stood, and the rest of its chat's
// panel as it was under it (A210).

/// The picker's lines 28 and 30, of those its fold holds.
const _line28 = "  // The picker's line 28.";
const _line30 = "  // The picker's line 30.";

/// Line [n] of a file made up, longer than a docked panel is wide, so that
/// it goes on in rows of its own there and in none in the window.
String _longLine(int n) =>
    '// Line $n says a good deal more than a docked panel is wide, so that '
    'it goes on in rows of its own there.';

/// Design pages' review of a file of [lines] such lines, all added.
FakeBackend _longLines(int lines) => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    files: [
      ReviewFile(
        path: 'lib/long_lines.dart',
        status: ReviewFileStatus.added,
        changes: [
          ReviewChange(
            id: 'w1',
            newStart: 1,
            newCount: lines,
            commits: const [ReviewPage.second],
            lines: [
              for (var n = 1; n <= lines; n++)
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: n,
                  text: _longLine(n),
                  commit: ReviewPage.second,
                ),
            ],
          ),
        ],
      ),
    ],
  ),
);

/// Your note on the long list's line 40, as its head has it.
final _noteOnLine40 = PageEntry(
  kind: PageEntryKind.note,
  at: DateTime(2026, 11, 6, 13, 50),
  id: 'n1',
  note: 'n1',
  words: 'Split the list?',
  path: '${LongReview.longList}:40',
  text: LongReview.listLine(40),
  address: ReviewPage.second,
);

/// The first line of the code in sight.
String _firstInSight(WidgetTester tester) =>
    linesInSight(tester, reviewCode).first;

/// Clicks the panel's [button], Expand or Collapse, and waits out what it
/// moves.
Future<void> _click(WidgetTester tester, String button) async {
  await tester.tap(iconNamed(button));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given the review docked beside Design pages in a window 500 high, its fold of 26 lines opened, the code scrolled down into it, and "er\'s li" of line 30 selected,',
    () {
      Future<void> openSelected(WidgetTester tester) async {
        await startWithReview(
          tester,
          ReviewPage.backend(),
          size: const Size(1280, 500),
        );
        await openReviewDocked(tester);
        await tester.tap(allOfTheFold);
        await letPageSettle(tester);
        await scrollNotches(tester, tester.getCenter(reviewCode), 10);
        await dragWords(
          tester,
          reviewCode,
          text: _line30,
          word: "picker's",
          toText: _line30,
          toWord: 'line',
        );
      }

      testWidgets('when Expand is clicked, '
          'then the review that stood docked has the window.', (tester) async {
        await openSelected(tester);
        final docked = tester.state(theReview);

        await _click(tester, 'Expand');

        expect(
          (
            same: identical(tester.state(theReview), docked),
            panel: panelOf(tester),
          ),
          (same: true, panel: bodyOf(tester)),
        );
      });

      testWidgets(
        'when Expand is clicked, '
        'then its code stands at the same line, its fold open, the same words selected.',
        (tester) async {
          await openSelected(tester);
          final first = _firstInSight(tester);

          await _click(tester, 'Expand');

          expect(
            (
              first: _firstInSight(tester),
              folds: theFold.evaluate().length,
              selected: selectedIn(tester, reviewCode),
            ),
            (first: first, folds: 0, selected: "er's li"),
          );
        },
      );

      testWidgets('when Expand and then Collapse are clicked, '
          'then the review that had the window stands docked where it stood.', (
        tester,
      ) async {
        await openSelected(tester);
        final docked = panelOf(tester);

        await _click(tester, 'Expand');
        final given = tester.state(theReview);
        await _click(tester, 'Collapse');

        expect(
          (
            same: identical(tester.state(theReview), given),
            at: panelOf(tester),
          ),
          (same: true, at: docked),
        );
      });

      testWidgets(
        'when Expand is clicked, the code scrolled 3 notches up, line 28 selected from its The to its 28, and Collapse clicked, '
        'then its code stands at the line it stood at before Collapse, its fold open, line 28\'s words selected.',
        (tester) async {
          await openSelected(tester);

          await _click(tester, 'Expand');
          await scrollNotches(tester, tester.getCenter(reviewCode), -3);
          await dragWords(
            tester,
            reviewCode,
            text: _line28,
            word: 'The',
            toText: _line28,
            toWord: '28.',
          );
          final stood = (
            first: _firstInSight(tester),
            selected: selectedIn(tester, reviewCode),
          );
          await _click(tester, 'Collapse');

          expect(
            (
              first: _firstInSight(tester),
              folds: theFold.evaluate().length,
              selected: selectedIn(tester, reviewCode),
              anew: stood.selected != "er's li",
            ),
            (
              first: stood.first,
              folds: 0,
              selected: stood.selected,
              anew: true,
            ),
          );
        },
      );
    },
  );

  group(
    'Given the review docked beside Design pages, its 200 lines each in rows of their own there, scrolled down to line 23,',
    () {
      Future<void> openAtLine23(WidgetTester tester) async {
        await startWithReview(tester, _longLines(200));
        await openReviewDocked(tester);
        await scrollNotches(tester, tester.getCenter(reviewCode), 40);
      }

      testWidgets('when Expand is clicked, '
          'then the code still starts at line 23, its lines in one row each.', (
        tester,
      ) async {
        await openAtLine23(tester);

        await _click(tester, 'Expand');

        expect(_firstInSight(tester), _longLine(23));
      });

      testWidgets('when Expand is clicked, the code scrolled 10 notches down, '
          'and Collapse clicked, '
          'then the code starts at the line it started at before Collapse.', (
        tester,
      ) async {
        await openAtLine23(tester);

        await _click(tester, 'Expand');
        await scrollNotches(tester, tester.getCenter(reviewCode), 10);
        final first = _firstInSight(tester);
        await _click(tester, 'Collapse');

        expect(
          (first: _firstInSight(tester), moved: first != _longLine(23)),
          (first: first, moved: true),
        );
      });
    },
  );

  group('Given the review docked beside Design pages,', () {
    testWidgets('when Expand is clicked, '
        'then midway its panel is growing from its place to the window.', (
      tester,
    ) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      final docked = panelOf(tester);

      await tester.tap(iconNamed('Expand'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(panelOf(tester).right, bodyOf(tester).right);
      expect(
        panelOf(tester).width,
        inExclusiveRange(docked.width, bodyOf(tester).width),
      );
    });

    testWidgets(
      'when Expand is clicked, '
      'then its code builds in none of the frames its panel grows in after the first, which lays it out as it rests.',
      (tester) async {
        await startWithReview(tester, ReviewPage.backend());
        await openReviewDocked(tester);

        await tester.tap(iconNamed('Expand'));
        await tester.pump();
        final builds = await buildsOf<ReviewCode>(
          () => eachFrame(tester, motionLimit, () {}),
        );

        expect(builds, 0);
      },
    );

    testWidgets("when Expand and then ‹ Back to Design pages are clicked, "
        'then the review stands docked beside its chat again.', (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      final docked = (review: tester.state(theReview), at: panelOf(tester));

      await _click(tester, 'Expand');
      await _click(tester, 'Back to Design pages');

      expect((review: tester.state(theReview), at: panelOf(tester)), docked);
    });
  });

  group(
    'Given the review docked beside Design pages and then given the window by Expand,',
    () {
      testWidgets('when Collapse is clicked, '
          'then midway its panel is shrinking from the window to its place.', (
        tester,
      ) async {
        await startWithReview(tester, ReviewPage.backend());
        await openReviewDocked(tester);
        final docked = panelOf(tester);
        await _click(tester, 'Expand');

        await tester.tap(iconNamed('Collapse'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(panelOf(tester).right, bodyOf(tester).right);
        expect(
          panelOf(tester).width,
          inExclusiveRange(docked.width, bodyOf(tester).width),
        );
      });

      testWidgets('when its ✕ is clicked, '
          'then midway it is sliding out whole, as wide as the window.', (
        tester,
      ) async {
        await startWithReview(tester, ReviewPage.backend());
        await openReviewDocked(tester);
        await _click(tester, 'Expand');
        final body = bodyOf(tester);

        await tester.tap(iconNamed('Close the panel'));
        await tester.pump();
        await tester.pump(midMotion);

        expect(panelOf(tester).width, body.width);
        expect(panelOf(tester).left, inExclusiveRange(body.left, body.right));
      });

      testWidgets('when its ✕ and then Chats are clicked, '
          'then the same review stands docked beside Design pages.', (
        tester,
      ) async {
        await startWithReview(tester, ReviewPage.backend());
        await openReviewDocked(tester);
        final docked = (review: tester.state(theReview), at: panelOf(tester));
        await _click(tester, 'Expand');

        await _click(tester, 'Close the panel');
        await showView(tester, 'Chats');

        expect((review: tester.state(theReview), at: panelOf(tester)), docked);
      });
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, your note's thread open under its lines 42 to 43, "
    'when Expand is clicked, '
    "then midway the thread's words stand as far into its card as they stood docked.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
        ),
      );
      await openReviewDocked(tester);
      double wordsIn() =>
          tester
              .getTopLeft(inReviewCode(find.text(ReviewPage.reply.words!)))
              .dx -
          tester.getTopLeft(n1Card).dx;
      final docked = wordsIn();

      await tester.tap(iconNamed('Expand'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(wordsIn(), docked);
    },
  );

  testWidgets(
    "Given Design pages' panel holding the decisions page under Pages and the review under Code, "
    "when Expand, Collapse and the chat's Pages are clicked, "
    'then the page shows in the pane it stood in, nothing of it made anew (A210).',
    (tester) async {
      await startWithPage(
        tester,
        FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          pages: [PagesPage.page, ReviewPage.row],
          pageViews: {
            PagesPage.id: PagesPage.v1Bare,
            ReviewPage.id: ReviewPage.viewOf(),
          },
          pageFiles: PagesPage.files,
          reviews: {ReviewPage.id: ReviewPage.reviewOf()},
        ),
        FakePageWeb(),
      );
      await openPageIn(tester);
      final pane = tester.state(find.byType(PagePane));
      await openReviewDocked(tester);

      await _click(tester, 'Expand');
      await _click(tester, 'Collapse');
      await goThrough(tester, PanelKind.pages);

      expect(identical(tester.state(find.byType(PagePane)), pane), isTrue);
    },
  );

  // Expand and Collapse go nowhere the review went before, and keep where
  // it stands across, the same review in both; and nothing behind it in
  // its chat's panel builds for the window (A353, round 2).
  testWidgets(
    "Given the review docked beside Design pages, your note on the long list's line 40 picked in its Threads, "
    'and the code scrolled 45 notches past it, '
    'when Expand is clicked, '
    'then the code stands at the line it was reading, not at the note.',
    (tester) async {
      await startWithReview(
        tester,
        LongReview.backend(view: ReviewPage.viewOf([_noteOnLine40])),
      );
      await openReviewDocked(tester);
      await showReviewList(tester);
      await clickRowInThreads(tester, 'Line 40  long_list.dart');
      await scrollNotches(tester, tester.getCenter(reviewCode), 45);
      final reading = _firstInSight(tester);

      await _click(tester, 'Expand');

      expect(
        (
          first: _firstInSight(tester),
          note: linesInSight(
            tester,
            reviewCode,
          ).contains(LongReview.listLine(40)),
        ),
        (first: reading, note: false),
      );
    },
  );

  testWidgets(
    'Given the review docked 472 wide in a window 1680 wide, its lines wider than its code there and narrower than the window, '
    'and Wrap clicked off, the code scrolled 80 across, '
    'when Expand and then Collapse are clicked, '
    'then the code stands as far across as it stood.',
    (tester) async {
      await startWithReview(
        tester,
        reviewOfAdded('lib/list.dart', [
          for (var row = 1; row <= 120; row++)
            '// $row ${List.filled(12, 'position').join(' ')}',
        ]),
        size: const Size(1680, 800),
      );
      leaveWide(tester, SideWidths.drawnPanel);
      await openReviewDocked(tester);
      await tester.tap(inReview(wrapButton));
      await letPageSettle(tester);
      await swipe(tester, reviewCode, const Offset(80, 0));
      final across = acrossIn(tester, reviewCode).place.at;

      await _click(tester, 'Expand');
      final whole = acrossIn(tester, reviewCode).scrolls;
      await _click(tester, 'Collapse');

      expect(
        (whole: whole, at: acrossIn(tester, reviewCode).place.at),
        (whole: false, at: across),
      );
    },
  );

  testWidgets(
    'Given the review docked 472 wide in a window 1680 by 800, a file of 24 lines of 17 words each, wrapping there into more rows than the code holds and into fewer in the window, '
    'and the code scrolled 14 notches down, '
    'when Expand and then Collapse are clicked, '
    'then the first line in sight is the one that was.',
    (tester) async {
      await startWithReview(
        tester,
        reviewOfAdded('lib/messages.dart', [
          for (var row = 1; row <= 24; row++)
            '// Row $row ${List.filled(17, 'message').join(' ')}',
        ]),
        size: const Size(1680, 800),
      );
      leaveWide(tester, SideWidths.drawnPanel);
      await openReviewDocked(tester);
      await scrollNotches(tester, tester.getCenter(reviewCode), 14);
      final first = linesInSight(tester, reviewCode).first;

      await _click(tester, 'Expand');
      final layout = codeLayoutIn(tester, reviewCode);
      final fits = layout.extent <= codeScrollOf(tester).viewportDimension;
      await _click(tester, 'Collapse');

      expect(
        (
          fromTop: first.startsWith('// Row 1 '),
          fits: fits,
          first: linesInSight(tester, reviewCode).first,
        ),
        (fromTop: false, fits: true, first: first),
      );
    },
  );

  testWidgets(
    'Given the review docked 472 wide in a window 1680 by 800, a file of 24 lines of 17 words each, '
    'and its view\'s top standing 0.6 of the way down the code\'s 6th row, a line in three rows there, '
    'when Expand and then Collapse are clicked, '
    'then that row stands at the top as far down as it stood, in the window too.',
    (tester) async {
      await startWithReview(
        tester,
        reviewOfAdded('lib/messages.dart', [
          for (var row = 1; row <= 24; row++)
            '// Row $row ${List.filled(17, 'message').join(' ')}',
        ]),
        size: const Size(1680, 800),
      );
      leaveWide(tester, SideWidths.drawnPanel);
      await openReviewDocked(tester);
      final layout = codeLayoutIn(tester, reviewCode);
      const row = 6;
      final start = layout.offsetOf(row);
      final tall = layout.offsetOf(row + 1) - start;
      final rows = tall / layout.metrics.line;
      codeScrollOf(tester).jumpTo(start + tall * 0.6);
      await tester.pump();
      final docked = codeScrollOf(tester).pixels;

      await _click(tester, 'Expand');
      final expanded = layout.rowAt(codeScrollOf(tester).pixels);
      await _click(tester, 'Collapse');

      expect(
        (
          rows: rows,
          expanded: expanded,
          collapsed: layout.rowAt(codeScrollOf(tester).pixels),
          stands: (codeScrollOf(tester).pixels - docked).abs() < 0.01,
        ),
        (rows: 3, expanded: row, collapsed: row, stands: true),
      );
    },
  );

  testWidgets(
    "Given Design pages' panel holding the decisions page under Pages and the review docked under Code, "
    'when Expand is clicked, '
    'then the page behind the review builds nothing.',
    (tester) async {
      await startWithPage(
        tester,
        FakeBackend(
          chats: DecisionsPage.chats,
          projects: Projects.all,
          pages: [PagesPage.page, ReviewPage.row],
          pageViews: {
            PagesPage.id: PagesPage.v1Bare,
            ReviewPage.id: ReviewPage.viewOf(),
          },
          pageFiles: PagesPage.files,
          reviews: {ReviewPage.id: ReviewPage.reviewOf()},
        ),
        FakePageWeb(),
      );
      await openPageIn(tester);
      await openReviewDocked(tester);

      final builds = await rebuildsOf<PagePane>(() => _click(tester, 'Expand'));

      expect(builds, 0);
    },
  );
}
