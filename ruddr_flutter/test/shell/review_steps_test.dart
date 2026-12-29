import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/side_widths.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/app.dart' show FakeFrame;
import '../support/buttons.dart';
import '../support/code_cursor.dart' show caretIn;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show eachFrame, midMotion, motionLimit;
import '../support/pages.dart';
import '../support/review_details.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// Between changes (A360; review.md, *Round 6*'s *Between changes*; page
// 93, rules 11, 12 and 24): ↑ and ↓ in the path bar step through every
// change of the file, reviewed ones too, each landing under the bar, the
// ring on its box saying that you're on it, or the cursor for a reviewed one
// (L723), the pill keeping to the changes left; Whole file is an icon
// toggle beside Wrap, pressed while the file shows whole, and
// keeps the line under the bar where it was, both ways.

/// The line of the stops' file numbered [n].
String stopsLine(int n) => StopsReview.line(n);

void main() {
  readsSemantics();

  group('Given the review given a full-HD window, lib/stops.dart shown, its 33 changes each adding a line every 30 lines from line 12, '
      'and its third, adding line 72, reviewed,', () {
    late FakeBackend backend;

    setUp(() => backend = StopsReview.backend(marked: {'s3'}));

    testWidgets('when ↓ is clicked, '
        "then line 41, the second change's first, stands under the bar.", (
      tester,
    ) async {
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(nextChange);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(41))).dy,
        moreOrLessEquals(underTheBar(tester)),
      );
    });

    testWidgets(
      'when ↓ is clicked twice, '
      "then line 71, the reviewed third change's first, stands under the bar.",
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);
        await tester.tap(nextChange);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(codeLine(stopsLine(71))).dy,
          moreOrLessEquals(underTheBar(tester)),
        );
      },
    );

    testWidgets(
      'when ↓ is clicked twice, then ↑, '
      "then line 41, the second change's first, stands under the bar again.",
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);
        await tester.tap(nextChange);
        await letPageSettle(tester);
        await tester.tap(previousChange);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(codeLine(stopsLine(41))).dy,
          moreOrLessEquals(underTheBar(tester)),
        );
      },
    );

    testWidgets(
      'when ↓ is clicked, '
      "then line 42, the line the second change adds, is in front of you, on the one ground at every frame (L723).",
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        final drawn = await groundsAsFramesPass(
          tester,
          [stopsLine(42)],
          frames: 24,
          step: Motion.full.short ~/ 4,
        );

        expect(
          (front: lineRowOf(tester, stopsLine(42)).front, drawn: drawn.single),
          (front: true, drawn: (grounds: 1, flash: 0.0)),
        );
      },
    );

    testWidgets(
      'when ↓ is clicked twice, '
      "then the cursor stands on line 71, the reviewed third change's first, which isn't in front of you (L723).",
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);
        await tester.tap(nextChange);
        await letPageSettle(tester);

        expect(
          (
            cursor: caretIn(tester, reviewCode),
            front: lineRowOf(tester, stopsLine(71)).front,
          ),
          (cursor: (line: stopsLine(71), offset: 0), front: false),
        );
      },
    );

    testWidgets(
      'when ↓ is clicked, then the pill\'s ›, '
      'then the pill stands on the third of the 32 changes left, the reviewed one passed by.',
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(nextChange);
        await letPageSettle(tester);
        await tester.tap(inReview(find.bySemanticsLabel('The change after')));
        await letPageSettle(tester);

        expect(pillOf(tester), '3 of 32');
      },
    );

    testWidgets(
      'when the review opens, '
      'then ↑ has nothing to do, its first change in front of you, and ↓ has.',
      (tester) async {
        await startWithReview(tester, backend, size: wideWindow);

        await openReviewExpanded(tester);

        expect(
          (
            up:
                tester.widget<IconButtonGhost>(previousChange).onPressed !=
                null,
            down: tester.widget<IconButtonGhost>(nextChange).onPressed != null,
          ),
          (up: false, down: true),
        );
      },
    );
  });

  group(
    'Given the review given a full-HD window, lib/stops.dart shown, its 33 changes each adding a line every 30 lines from line 12, '
    "and line 401, its 14th change's first, scrolled under the bar,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend());

      testWidgets('when Whole file is clicked, '
          'then line 401 stands where it stood, under the bar.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await putUnderTheBar(tester, stopsLine(401));
        final stood = tester.getTopLeft(codeLine(stopsLine(401))).dy;

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(codeLine(stopsLine(401))).dy,
          moreOrLessEquals(stood),
        );
      });

      testWidgets('when Whole file is clicked, '
          'then midway as its folds open, line 401 stands where it stood.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await putUnderTheBar(tester, stopsLine(401));
        final stood = tester.getTopLeft(codeLine(stopsLine(401))).dy;

        await tester.tap(wholeFileButton);
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(codeLine(stopsLine(401))).dy,
          moreOrLessEquals(stood),
        );
      });

      testWidgets(
        'when Whole file is clicked twice, '
        'then line 401 stands where it stood, under the bar, its changes alone again.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await putUnderTheBar(tester, stopsLine(401));
          final stood = tester.getTopLeft(codeLine(stopsLine(401))).dy;
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              still:
                  (tester.getTopLeft(codeLine(stopsLine(401))).dy - stood)
                      .abs() <
                  .01,
              folded: foldHolding(tester, 420).evaluate().length,
            ),
            (still: true, folded: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review given a full-HD window, lib/stops.dart shown whole, '
    'and its line 420, between its 14th and 15th changes, scrolled under the bar,',
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend());

      testWidgets('when Whole file is clicked again, '
          'then the fold that holds line 420 stands where line 420 stood.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);
        await putUnderTheBar(tester, stopsLine(420));
        final stood = tester.getTopLeft(codeLine(stopsLine(420))).dy;

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(foldHolding(tester, 420)).dy,
          moreOrLessEquals(stood),
        );
      });
    },
  );
  // At the file's top too, the room above its first row counted (A367):
  // what stands at the code's top stays where it stood as Whole file opens
  // and folds back, as it does further down.
  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown at its top, the fold holding its first lines first, '
    'when Whole file is clicked, '
    'then line 1 stands where that fold stood.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      final stood = tester.getTopLeft(foldHolding(tester, 1)).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(1))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole at its top, line 1 first, '
    'when Whole file is clicked again, '
    'then the fold holding line 1 stands where line 1 stood.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(codeLine(stopsLine(1))).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(foldHolding(tester, 1)).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown, scrolled 3 px down, into the room above the fold holding its first lines, '
    'when Whole file is clicked, '
    'then line 1 stands where that fold stood.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      codeScrollOf(tester).jumpTo(3);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(foldHolding(tester, 1)).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(1))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole, scrolled 3 px down, into the room above line 1, '
    'when Whole file is clicked again, '
    'then the fold holding line 1 stands where line 1 stood.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      codeScrollOf(tester).jumpTo(3);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(codeLine(stopsLine(1))).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(foldHolding(tester, 1)).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  // A landing at the file's top puts its row where one further down does
  // (A367): ↓ under the bar, j a third down the code's view.
  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole at its top, '
    'when ↓ is clicked, '
    "then line 41, its second change's first, stands under the bar.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      await tester.tap(nextChange);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(41))).dy,
        moreOrLessEquals(underTheBar(tester)),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole at its top, '
    'when j is pressed, '
    "then line 41, its second change's first, stands a third down the code's view.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.keyJ);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(41))).dy -
            tester.getTopLeft(reviewCodeView).dy,
        moreOrLessEquals(codeScrollOf(tester).viewportDimension / 3),
      );
    },
  );

  testWidgets(
    "Given the review given a full-HD window, and lib/stops.dart shown whole, line 401, its 14th change's first, clicked under the bar, "
    'when j is pressed, '
    "then line 431, its 15th change's first, stands a third down the code's view.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      await putUnderTheBar(tester, stopsLine(401));
      await tester.tap(codeLine(stopsLine(401)));
      await letPageSettle(tester);

      await pressKey(tester, LogicalKeyboardKey.keyJ);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(431))).dy -
            tester.getTopLeft(reviewCodeView).dy,
        moreOrLessEquals(codeScrollOf(tester).viewportDimension / 3),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, lib/stops.dart shown, its 33 changes each adding a line every 30 lines from line 12, '
    'and its first 31 changes reviewed, which leaves its 32nd, adding line 942, in front of you, '
    'when ↓ is clicked, '
    "then line 971, its last change's first, stands under the bar, though the file ends 29 lines under it.",
    (tester) async {
      await startWithReview(
        tester,
        StopsReview.backend(marked: {for (var at = 1; at <= 31; at++) 's$at'}),
        size: wideWindow,
      );
      await openReviewExpanded(tester);

      await tester.tap(nextChange);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(stopsLine(971))).dy,
        moreOrLessEquals(underTheBar(tester)),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, lib/stops.dart shown, its second change one that removes a line, '
    'and that change reviewed, standing as one row, '
    'when ↓ is clicked, '
    'then that row stands under the bar.',
    (tester) async {
      const gone = ReviewChange(
        id: 'gone',
        oldStart: 41,
        oldCount: 1,
        newStart: 40,
        commits: [ReviewPage.second],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.removed,
            oldLine: 41,
            text: '  // A stop gone.',
          ),
        ],
      );
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: StopsReview.review(
            changes: [
              StopsReview.stop(1),
              gone,
              for (var at = 3; at <= StopsReview.added.length; at++)
                StopsReview.stop(at),
            ],
            marked: {'gone'},
          ),
        ),
        size: wideWindow,
      );
      await openReviewExpanded(tester);

      await tester.tap(nextChange);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(reviewedRemovedRow).dy,
        moreOrLessEquals(underTheBar(tester)),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, lib/stops.dart shown whole, '
    "and its line 940, between its 31st and 32nd changes 60 lines from the file's end, scrolled under the bar, "
    'when Whole file is clicked again, '
    'then the fold that holds line 940 stands where line 940 stood, though too little code stands under it to fill the view.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      await putUnderTheBar(tester, stopsLine(940));
      final stood = tester.getTopLeft(codeLine(stopsLine(940))).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(foldHolding(tester, 940)).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown, its changes alone, '
    'when Whole file is clicked, '
    'then its toggle stands pressed, on the raised ground, its icon in ink, its tip saying it shows only the changes, where it said it shows the whole file.',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      final unpressed = (
        face: toggleFaceOf(tester, wholeFileButton),
        tip: tester.widget<IconButtonGhost>(wholeFileButton).tip,
      );

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      final pressed = pressedFace(Palette.of(tester.element(reviewCode)));
      expect(
        (
          pressedBefore: unpressed.face == pressed,
          tipBefore: unpressed.tip,
          face: toggleFaceOf(tester, wholeFileButton),
          tip: tester.widget<IconButtonGhost>(wholeFileButton).tip,
        ),
        (
          pressedBefore: false,
          tipBefore: 'Show the whole file',
          face: pressed,
          tip: 'Show only the changes',
        ),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole, '
    'when Whole file is clicked again, '
    "then its toggle's ground fades from the raised one as it lets go, never taking the accent's.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final raised = Palette.of(tester.element(reviewCode)).hoverRaised;

      await tester.tap(wholeFileButton);
      final grounds = await eachFrame(
        tester,
        motionLimit,
        () => toggleFaceOf(tester, wholeFileButton).ground,
      );

      expect(
        (
          frames: grounds.isNotEmpty,
          others: grounds
              .where(
                // To the screen's 8 bits, as the lerp between two of the
                // same colour rounds.
                (ground) =>
                    ground.a > 0 &&
                    ground.withValues(alpha: 1).toARGB32() !=
                        raised.withValues(alpha: 1).toARGB32(),
              )
              .length,
        ),
        (frames: true, others: 0),
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, its lines wrapping, '
    'when lib/stops.dart shows, '
    'then Wrap stands pressed, on the raised ground, its icon in ink, never in the accent (page 93, rule 24).',
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        toggleFaceOf(tester, reviewWrap),
        pressedFace(Palette.of(tester.element(reviewCode))),
      );
    },
  );

  // Every landing lands where it says, a file's last change too, in the
  // room past the code's end, as tall as its view less a line, as VS
  // Code's scroll past the last line (A360's question).
  group(
    'Given the review given a window 1920 by 1400, lib/stops.dart shown, its 33 changes each adding a line every 30 lines from line 12, '
    'and all but its first and its last reviewed,',
    () {
      const tallWindow = Size(1920, 1400);
      late FakeBackend backend;

      setUp(
        () => backend = StopsReview.backend(
          marked: {for (var at = 2; at <= 32; at++) 's$at'},
        ),
      );

      testWidgets(
        "when the pill's › is clicked, "
        "then line 971, its last change's first, stands a third down the code's view, over blank space past the file's end.",
        (tester) async {
          await startWithReview(tester, backend, size: tallWindow);
          await openReviewExpanded(tester);

          await tester.tap(inReview(find.bySemanticsLabel('The change after')));
          await letPageSettle(tester);

          final position = codeScrollOf(tester);
          final down =
              tester.getTopLeft(codeLine(stopsLine(971))).dy -
              tester.getTopLeft(reviewCodeView).dy;
          final extent = codeLayoutIn(tester, reviewCode).extent;
          expect(
            (
              third: (down - position.viewportDimension / 3).abs() < .01,
              blank: extent - position.pixels < position.viewportDimension,
            ),
            (third: true, blank: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, and lib/stops.dart shown whole, '
    'when the code is scrolled as far down as it goes, '
    "then its last line, line 1,000, stands at its view's top, the room past it blank, as VS Code's scroll past the last line.",
    (tester) async {
      await startWithReview(tester, StopsReview.backend(), size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      final position = codeScrollOf(tester);
      do {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
      } while (position.pixels < position.maxScrollExtent);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(codeLine(StopsReview.line(1000))).dy -
            tester.getTopLeft(reviewCodeView).dy,
        moreOrLessEquals(0),
      );
    },
  );

  // Where the code's head is narrow, ↑ and ↓ go first, Whole file, Wrap,
  // the pill and j, k staying: they stand where the head keeps the
  // action's words, 400 wide or more (A360's question). The panel's width
  // is the window's, under the desktop's zoom: 428 leaves the head 399 and
  // a fraction, 429 400 and a fraction, read to the whole pixel.
  testWidgets(
    "Given lib/stops.dart under review, and its chat's panel 428 wide, which leaves its code's head 399 wide, "
    'when the review opens docked in it, '
    'then its head holds no ↑ or ↓, and nothing in it overflows.',
    (tester) async {
      await startWithReview(
        tester,
        StopsReview.backend(),
        frame: FakeFrame(sideWidths: const SideWidths(panel: 428)),
      );

      await openReviewDocked(tester);

      expect(
        (
          head: tester.getSize(codeHeadRow).width.floor(),
          steps:
              previousChange.evaluate().length + nextChange.evaluate().length,
          overflow: tester.takeException(),
        ),
        (head: 399, steps: 0, overflow: null),
      );
    },
  );

  testWidgets(
    "Given lib/stops.dart under review, and its chat's panel 429 wide, which leaves its code's head 400 wide, "
    'when the review opens docked in it, '
    'then its head holds ↑ and ↓, and nothing in it overflows.',
    (tester) async {
      await startWithReview(
        tester,
        StopsReview.backend(),
        frame: FakeFrame(sideWidths: const SideWidths(panel: 429)),
      );

      await openReviewDocked(tester);

      expect(
        (
          head: tester.getSize(codeHeadRow).width.floor(),
          steps:
              previousChange.evaluate().length + nextChange.evaluate().length,
          overflow: tester.takeException(),
        ),
        (head: 400, steps: 2, overflow: null),
      );
    },
  );
}
