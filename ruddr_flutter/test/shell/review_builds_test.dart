import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show WaitsFor;
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeThreadBox;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show PageBar;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart' show ReviewList;
import 'package:ruddr_flutter/src/shell/review_pane.dart';
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/builds.dart';
import '../support/code_cursor.dart' show scrollNotches;
import '../support/motion.dart' show settle;
import '../support/review_details.dart' show flashOn;
import '../support/system.dart' show setReducedMotion;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import 'rail_glide_test.dart' show writeLines;
import 'review_card_test.dart' show commitWaits, pushedTo44;
import 'review_code_test.dart' show pickBox;
import 'review_fold_test.dart' show allOfTheFold;
import 'review_language_test.dart' show line42, openPicker;
import 'review_notes_test.dart' show line43, n1Card, noteBackend;
import 'review_outdated_test.dart'
    show clickRowInThreads, line41, short, showThreads;

// The review's code builds for a change, never for a frame of its motion
// (A133; the review's speed page, causes 3, 7 and 8): a fold growing open,
// a definition growing under its line and a reviewed change folding into
// its divider move their own rows' heights alone, and a scroll builds
// nothing that stands.

void main() {
  testWidgets(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, '
    "when the fold's All 26 lines is clicked and its lines come, "
    'then the review builds for none of the frames its lines grow open in.',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(allOfTheFold);
      await tester.pump();
      await tester.pump();
      final builds = await buildsOf<ReviewPane>(() => letPageSettle(tester));

      expect(builds, 0);
    },
  );

  testWidgets(
    'Given the review given the window, the picker picked, its code read by its language, '
    'when model on line 42 is clicked with Ctrl held, '
    'then the review builds once as its definition opens, and for none of the frames it grows in.',
    (tester) async {
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      final builds = await buildsOf<ReviewPane>(
        () => ctrlClickWord(tester, line42, 'model'),
      );

      expect(builds, 1);
    },
  );

  testWidgets('Given the review given the window, nothing marked yet, '
      "when the first change's box is clicked and its mark comes, "
      'then the review builds for none of the frames its change folds in.', (
    tester,
  ) async {
    await startWithReview(tester, ReviewPage.backend());
    await openReviewExpanded(tester);

    await tester.tap(boxOn(pickBox));
    await tester.pump();
    final builds = await buildsOf<ReviewPane>(() => letPageSettle(tester));

    expect(builds, 0);
  });

  testWidgets(
    'Given the review given a full-HD window, the picker picked, its two changes not marked yet, and your note on its lines 42 to 43 folded under them, '
    'when Mark file reviewed is clicked and a frame of its two changes folding passes, '
    "then the code's places move once in it, not once for each change.",
    (tester) async {
      await startWithReview(tester, noteBackend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('picker.dart')));
      await letPageSettle(tester);
      final cards = n1Card.evaluate().length;
      await tester.tap(find.widgetWithText(Button, 'Mark file reviewed'));
      await tester.pump();
      await tester.pump();
      final moved = tester.widget<ReviewCode>(reviewCode).layout.moved;
      var moves = 0;
      void onMoved() => moves++;
      moved.addListener(onMoved);

      await tester.pump(const Duration(milliseconds: 16));
      moved.removeListener(onMoved);
      await letPageSettle(tester);

      expect((cards: cards, moves: moves), (cards: 1, moves: 1));
    },
  );

  group(
    'Given the review given a window 500 high, the picker shown, the 26 lines between its changes opened, and your note on its lines 42 to 43 folded under them,',
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      /// The review open on it, its fold opened, and the code's scroll down.
      Future<ScrollPosition> openItsFold(WidgetTester tester) async {
        await startWithReview(tester, backend, size: const Size(1280, 500));
        await openReviewExpanded(tester);
        await tester.tap(allOfTheFold);
        await letPageSettle(tester);
        return tester
            .state<ScrollableState>(
              find
                  .descendant(
                    of: reviewCode,
                    matching: find.byWidgetPredicate(
                      (widget) =>
                          widget is Scrollable &&
                          widget.axisDirection == AxisDirection.down,
                    ),
                  )
                  .first,
            )
            .position;
      }

      testWidgets('when the code scrolls twenty notches down, '
          'then neither the review nor its code builds for any of them.', (
        tester,
      ) async {
        final scroll = await openItsFold(tester);

        late int code;
        final review = await buildsOf<ReviewPane>(() async {
          code = await buildsOf<ReviewCode>(
            () => scrollNotches(tester, tester.getCenter(reviewCode), 20),
          );
        });

        expect(
          (scrolled: scroll.pixels > 0, review: review, code: code),
          (scrolled: true, review: 0, code: 0),
        );
      });

      testWidgets('when the code scrolls twenty notches down, '
          "then the note's thread stands right under line 43.", (tester) async {
        final scroll = await openItsFold(tester);

        await scrollNotches(tester, tester.getCenter(reviewCode), 20);

        expect(
          (
            scrolled: scroll.pixels > 0,
            // Standing open (review-threads/p1 A), it takes line 44 past
            // the view's foot.
            under:
                tester
                    .getTopLeft(
                      find.ancestor(
                        of: n1Card,
                        matching: find.byType(CodeThreadBox),
                      ),
                    )
                    .dy ==
                tester.getRect(codeLine(line43)).bottom,
          ),
          (scrolled: true, under: true),
        );
      });

      testWidgets(
        'when the code scrolls twenty notches down and Commits is clicked in its list, '
        'then the list shows the commits, and the code stands on the lines it was scrolled to, where it was.',
        (tester) async {
          await openItsFold(tester);
          await scrollNotches(tester, tester.getCenter(reviewCode), 20);
          await letPageSettle(tester);
          final stood = (
            at: codeScrollOf(tester).pixels,
            lines: codeShown(tester).join(' / '),
          );

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          expect(
            (
              commits: inReviewList(find.text('History')).evaluate().length,
              scrolled: stood.at > 0,
              at: codeScrollOf(tester).pixels,
              lines: codeShown(tester).join(' / '),
            ),
            (commits: 1, scrolled: true, at: stood.at, lines: stood.lines),
          );
        },
      );

      testWidgets(
        'when Commits is clicked in its list, '
        'then the list builds, and neither the review, its bar nor its code builds (A321).',
        (tester) async {
          await openItsFold(tester);

          final built = await builtOf<Widget>(() async {
            await tester.tap(inReviewList(find.text('Commits')));
            await letPageSettle(tester);
          });

          expect(
            (
              list: built.whereType<ReviewList>().isNotEmpty,
              review: built.whereType<ReviewPane>().length,
              bar: built.whereType<PageBar>().length,
              code: built.whereType<ReviewCode>().length,
            ),
            (list: true, review: 0, bar: 0, code: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review given a window 480 tall, your note on the picker's line 40 as its first commit left it, which the second pushed down to 41, and its thread open from its row in Threads, "
    "when an agent's third commit pushes its lines down to 44, "
    "then the review's bar says a commit waits, and it alone builds: neither the review, its list nor its code does (A321).",
    (tester) async {
      final backend = ReviewPage.placedBackend(
        ReviewPage.movedNote,
        path: '${ReviewPage.picker}:41',
        files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
      );
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await clickRowInThreads(tester, 'Line 41  picker.dart');

      final built = await builtOf<Widget>(() async {
        backend.tellReview(pushedTo44());
        await settle(tester);
      });

      expect(
        (
          waits: commitWaits.evaluate().length,
          bar: built.whereType<PageBar>().isNotEmpty,
          review: built.whereType<ReviewPane>().length,
          list: built.whereType<ReviewList>().length,
          code: built.whereType<ReviewCode>().length,
        ),
        (waits: 1, bar: true, review: 0, list: 0, code: 0),
      );
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, its list shown on Files, '
    'when Commits is clicked in its list, '
    'then the list builds, showing the commits, and neither the review nor its bar builds (A321).',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await showReviewList(tester);

      final built = await builtOf<Widget>(() async {
        await tester.tap(inReviewList(find.text('Commits')));
        await letPageSettle(tester);
      });

      expect(
        (
          commits: inReviewList(find.text('History')).evaluate().length,
          list: built.whereType<ReviewList>().isNotEmpty,
          review: built.whereType<ReviewPane>().length,
          bar: built.whereType<PageBar>().length,
        ),
        (commits: 1, list: true, review: 0, bar: 0),
      );
    },
  );

  // motion.md, *The review*: going to a change pulses it (review/p4 A;
  // L315), the lines it lands on alone building for their flash (A320).
  testWidgets(
    "Given the review given the window, a file of sixty lines before the picker, your note on the picker's line 40 as its first commit left it, which the second pushed down to 41, and Threads shown, "
    'when its row is clicked in the list, and the frames pass as the code goes there, '
    'then neither the review nor its code builds in any of the frames line 41 flashes in.',
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );
      await openReviewExpanded(tester);
      await showThreads(tester);

      await tester.tap(inReviewList(findWords('Line 41  picker.dart')));
      final frames = <({int pane, int code, double? flash})>[];
      for (var frame = 0; frame < 24; frame++) {
        var code = 0;
        final pane = await buildsOf<ReviewPane>(() async {
          code = await buildsOf<ReviewCode>(
            () => tester.pump(Motion.full.short ~/ 4),
          );
        });
        frames.add((pane: pane, code: code, flash: flashOn(tester, line41)));
      }

      final flashing = frames.where((frame) => (frame.flash ?? 0) > 0);
      expect(
        (
          flashed: flashing.isNotEmpty,
          pane: flashing.fold(0, (all, frame) => all + frame.pane),
          code: flashing.fold(0, (all, frame) => all + frame.code),
        ),
        (flashed: true, pane: 0, code: 0),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, the long picker picked, its 300 lines between its changes folded, '
    "when the fold's All 300 lines is clicked and its lines grow open, "
    'then the code builds no more of its lines than its view holds.',
    (tester) async {
      await startWithReview(tester, LongReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('long_picker.dart')));
      await letPageSettle(tester);
      final holds = linesHeldBy(tester);

      final built = await buildsOf<ReviewLineRow>(() async {
        await tester.tap(
          inReviewCode(find.text('All ${LongReview.folded} lines')),
        );
        await letPageSettle(tester);
      });

      expect(built, lessThanOrEqualTo(holds));
    },
  );

  testWidgets(
    'Given reduced motion, the review given a full-HD window, the long list picked, its 2,000 lines added, and the x10 on its line 10 defined on its line 1,900, '
    "when x10 is clicked with Ctrl held and its definition's Go to it in this diff is clicked, "
    'then line 1,900 stands in view, the code having built no more lines than the view it left and the view it came to hold.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(
        tester,
        LongReview.backend(
          definitions: {
            (
              page: ReviewPage.id,
              path: LongReview.longList,
              side: CodeSide.head,
              line: 10,
              start: 0,
            ): [
              (
                path: LongReview.longList,
                side: CodeSide.head,
                line: 1900,
                start: 0,
                length: LongReview.listLine(1900).length,
                text: LongReview.listLine(1900),
              ),
            ],
          },
        ),
        size: wideWindow,
      );
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('long_list.dart')));
      await letPageSettle(tester);
      await ctrlClickWord(tester, LongReview.listLine(10), 'x10');
      final holds = linesHeldBy(tester);

      final built = await buildsOf<ReviewLineRow>(() async {
        await tester.tap(
          find.descendant(
            of: theDefinition,
            matching: find.bySemanticsLabel('Go to it in this diff'),
          ),
        );
        await letPageSettle(tester);
      });

      expect(
        (
          shown: codeLine(LongReview.listLine(1900)).evaluate().length,
          few: built <= 2 * holds,
        ),
        (shown: 1, few: true),
      );
    },
  );

  testWidgets(
    'Given the review docked beside Design pages, '
    "when Design pages' agent writes three lines 600 ms apart, "
    "then neither the review nor its waits, its own and its code's, build for any of them.",
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      late List<WaitsFor> waits;
      final review = await buildsOf<ReviewPane>(() async {
        waits = await builtOf<WaitsFor>(
          () => writeLines(
            tester,
            backend,
            ReviewPage.chat.id,
            lines: const ['Reading.', 'Testing.', 'Done.'],
            apart: const Duration(milliseconds: 600),
          ),
        );
      });
      final itsWaits = tester.widgetList<WaitsFor>(
        inReview(find.byType(WaitsFor)),
      );

      expect(
        (
          review: review,
          waits: itsWaits.length,
          built: waits
              .where((each) => itsWaits.any((its) => identical(each, its)))
              .length,
        ),
        (review: 0, waits: 2, built: 0),
      );
    },
  );
}

/// How many of the code's lines its view holds, with the room Flutter's
/// lists build ahead of it above and under it: as many as that room spans,
/// and one more for the line cut at each of its ends.
int linesHeldBy(WidgetTester tester) =>
    ((tester.getSize(reviewCode).height +
                2 * RenderAbstractViewport.defaultCacheExtent) /
            codeLineHeight)
        .ceil() +
    1;
