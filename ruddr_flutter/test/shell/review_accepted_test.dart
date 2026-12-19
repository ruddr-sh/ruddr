import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/captures.dart' show captureWindow, paintWindow;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_details.dart' show wordsMarkedOn;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_code_test.dart'
    show firstWrote, pickAccepted, pickBox, pickFirst, pickerAbove, pickerShown;
import 'review_folded_test.dart' show benchReview;

// A checked change, as the first design's (review.md, round 4's *A check on
// each change*; A150): its removed lines fold away and its final code stays,
// its text faded on a soft gray band, a green check in its box's place; show
// diff, at its first line's end, brings its diff back, faded too, until hide
// diff. One that only removes lines folds them into one row, `3 removed lines,
// reviewed`.

/// The picker's first change's second added line, and the line above its
/// change, which it leaves as it was.
const secondWrote = '    return ModelList(models, picked: picked);';
const models11 = '    final models = ref.watch(modelsProvider);';

/// The band an accepted change's added lines stand on, in the code's
/// theme.
Color bandIn(WidgetTester tester) =>
    acceptedBand(Palette.of(tester.element(reviewCode)));

/// [ground], a diff's, as a reviewed change's shown diff keeps it.
Color reviewedOf(Color ground) =>
    ground.withValues(alpha: ground.a * ReviewLineRow.reviewedGround);

/// The review of the branch "bench" whose file [path] has one change, t1,
/// taking out the lines [removed] between its first line, [before], and
/// [after], nothing marked.
FakeBackend removingReview(
  String path, {
  required String before,
  required List<String> removed,
  required String after,
}) => benchReview([
  ReviewFile(
    path: path,
    changes: [
      ReviewChange(
        id: 't1',
        commits: const [ReviewPage.second],
        lines: [
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 1,
            newLine: 1,
            text: before,
          ),
          for (final (at, line) in removed.indexed)
            ReviewLine(
              kind: ReviewLineKind.removed,
              oldLine: 2 + at,
              text: line,
            ),
          ReviewLine(
            kind: ReviewLineKind.context,
            oldLine: 2 + removed.length,
            newLine: 2,
            text: after,
          ),
        ],
      ),
    ],
  ),
]);

/// The review of the branch "bench" whose file lib/bench.dart has one
/// change, c1, marked, turning its first line [from] into [to], with the
/// line [after] under it, when given, as it was.
FakeBackend replacingReview(String from, String to, {String? after}) =>
    benchReview(
      [
        ReviewFile(
          path: 'lib/bench.dart',
          changes: [
            ReviewChange(
              id: 'c1',
              lines: [
                ReviewLine(
                  kind: ReviewLineKind.removed,
                  oldLine: 1,
                  text: from,
                ),
                ReviewLine(kind: ReviewLineKind.added, newLine: 1, text: to),
                if (after != null)
                  ReviewLine(
                    kind: ReviewLineKind.context,
                    oldLine: 2,
                    newLine: 2,
                    text: after,
                  ),
              ],
            ),
          ],
        ),
      ],
      marked: {'c1'},
    );

/// Opens, given the window, [replacingReview]'s review turning [from] into
/// a line of x's that fills two of the code's rows whole, [after] under it:
/// told as a new head once the code is laid out, as its width says how long
/// that is.
Future<void> openFillingTwoRows(
  WidgetTester tester, {
  required String from,
  required String after,
}) async {
  final backend = replacingReview(from, "'short';", after: after);
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  final columns = tester.widget<ReviewCode>(reviewCode).layout.wrap.columns;
  backend.tellReview(
    replacingReview(
      from,
      "'${'x' * (2 * columns - 3)}';",
      after: after,
    ).reviewOf(ReviewPage.id)!,
  );
  await letPageSettle(tester);
}

/// The row of a reviewed change that only removes lines.
Finder get removedRow => inReviewCode(find.byType(ReviewRemovedRow));

void main() {
  readsSemantics();

  group("Given the picker's review given the window, none of its 3 changes marked,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets(
      "when the box on the picker's first change is clicked, "
      'then its added lines stand on the band, their text faded, the line around them as it was.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        final band = bandIn(tester);
        expect(
          [
            for (final line in [pickFirst, firstWrote, secondWrote])
              (
                ground: groundOn(tester, line),
                light: lineOpacityOf(tester, line),
              ),
          ],
          [
            (ground: null, light: 1.0),
            (ground: band, light: ReviewLineRow.reviewedLight),
            (ground: band, light: ReviewLineRow.reviewedLight),
          ],
        );
      },
    );

    testWidgets(
      "when the box on the picker's first change is clicked, "
      'then its added lines mark none of the words they change, its diff folded away.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        expect(
          [
            wordsMarkedOn(tester, firstWrote),
            wordsMarkedOn(tester, secondWrote),
          ],
          [<String>[], <String>[]],
        );
      },
    );

    testWidgets(
      "when the box on the picker's first change is clicked and the window is painted, "
      'then its faded added lines are painted where they stand, their words under those of the line above them.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(boxOn(pickBox));
        await letPageSettle(tester);

        final painted = await paintWindow(tester);

        final above = inkStartOn(tester, painted, models11);
        expect([
          inkStartOn(tester, painted, firstWrote) - above,
          inkStartOn(tester, painted, secondWrote) - above,
        ], everyElement(closeTo(0, 1.5)));
      },
    );

    testWidgets("when the box on the picker's first change is clicked, "
        'then the green check takes its place, on its first added line.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      expect(boxShown(tester, firstWrote), 'green check');
    });

    testWidgets(
      "when the box on the picker's first change is clicked and its motion is midway, "
      "then its first added line's ground is on its way from its diff's to the band.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final diff = groundOn(tester, firstWrote);

        await tester.tap(boxOn(pickBox));
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          groundOn(tester, firstWrote),
          allOf(isNotNull, isNot(anyOf(equals(diff), equals(bandIn(tester))))),
        );
      },
    );

    testWidgets(
      "when the box on the picker's first change is clicked and its motion is midway, "
      'then the green check on its first added line is filling in, neither gone nor whole.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(pickBox));
        await tester.pump();
        await tester.pump(midMotion);

        expect(checkFillIn(tester, boxOn(firstWrote)), inExclusiveRange(0, 1));
      },
    );
  });

  group("Given the picker's review given the window, its first change marked,", () {
    late FakeBackend backend;

    setUp(
      () => backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: {'c1'})),
      ),
    );

    testWidgets(
      'when show diff is clicked, '
      'then its changed lines stand on their diff grounds, faded, their text still faded.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final palette = Palette.of(tester.element(reviewCode));

        await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
        await letPageSettle(tester);

        expect(
          [
            for (final line in [pickBox, firstWrote])
              (
                ground: groundOn(tester, line),
                light: lineOpacityOf(tester, line),
              ),
          ],
          [
            (
              ground: reviewedOf(removedGround(palette)),
              light: ReviewLineRow.reviewedLight,
            ),
            (
              ground: reviewedOf(addedGround(palette)),
              light: ReviewLineRow.reviewedLight,
            ),
          ],
        );
      },
    );

    testWidgets(
      'when its green check is clicked and its motion is midway, '
      "then the box on its removed line is coming back, its check neither whole nor gone.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn(firstWrote));
        await tester.pump();
        await tester.pump(midMotion);

        expect(checkFillIn(tester, boxOn(pickBox)), inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when show diff is clicked, '
      'then its green check stands on its removed line, its first changed line.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
        await letPageSettle(tester);

        expect(boxShown(tester, pickBox), 'green check');
      },
    );

    testWidgets(
      'when show diff, then hide diff are clicked, '
      'then its removed line folds away again and its added lines stand on the band.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
        await letPageSettle(tester);

        await tester.tap(inReviewCode(find.bySemanticsLabel('hide diff')));
        await letPageSettle(tester);

        expect(
          (
            shown: codeShown(tester).take(6).join('\n'),
            ground: groundOn(tester, firstWrote),
          ),
          (
            shown: [pickerAbove, ...pickAccepted].join('\n'),
            ground: bandIn(tester),
          ),
        );
      },
    );

    testWidgets(
      'when show diff is clicked and its motion is midway, '
      'then its removed line is opening in place, its added lines gliding down.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final from = tester.getTopLeft(codeLine(firstWrote)).dy;

        await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(codeLine(firstWrote)).dy;
        await letPageSettle(tester);
        final to = tester.getTopLeft(codeLine(firstWrote)).dy;

        expect(midway, inExclusiveRange(from, to));
      },
    );

    testWidgets(
      'when show diff, then hide diff are clicked and its motion is midway, '
      'then its removed line is folding away, its added lines gliding up.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
        await letPageSettle(tester);
        final from = tester.getTopLeft(codeLine(firstWrote)).dy;

        await tester.tap(inReviewCode(find.bySemanticsLabel('hide diff')));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(codeLine(firstWrote)).dy;
        await letPageSettle(tester);
        final to = tester.getTopLeft(codeLine(firstWrote)).dy;

        expect(midway, inExclusiveRange(to, from));
      },
    );
  });

  testWidgets(
    "Given the picker's review given the window, its first change marked, and reduced motion, "
    'when show diff is clicked, '
    'then the next frame shows its diff again, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );
      await openReviewExpanded(tester);

      await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
      await tester.pump();
      await tester.pump();

      expect(
        (shown: codeShown(tester).take(7).join('\n'), moving: moving(tester)),
        (
          shown: [
            ...pickerShown.take(3),
            '12 −     return ModelList(models); hide diff',
            ...pickerShown.skip(4).take(3),
          ].join('\n'),
          moving: false,
        ),
      );
    },
  );

  group(
    'Given the review of the branch "bench", nothing marked, whose file lib/trim.dart takes out its 3 lines log(1), log(2) and log(3) between void trim() { and },',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = removingReview(
          'lib/trim.dart',
          before: 'void trim() {',
          removed: ['  log(1);', '  log(2);', '  log(3);'],
          after: '}',
        ),
      );

      testWidgets(
        'when its box is clicked, '
        'then its 3 removed lines fold into one row, 3 removed lines, reviewed, with show diff, the lines around them staying.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(boxOn('  log(1);'));
          await letPageSettle(tester);

          expect(codeShown(tester), [
            '1 void trim() {',
            '3 removed lines, reviewed show diff',
            '2 }',
          ]);
        },
      );

      testWidgets('when its box is clicked, '
          'then its row has the green check in its box\'s place.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(boxOn('  log(1);'));
        await letPageSettle(tester);

        expect(
          checkShownIn(
            tester,
            find.descendant(
              of: removedRow,
              matching: find.bySemanticsLabel('Reviewed'),
            ),
          ),
          'green check',
        );
      });

      testWidgets(
        'when its box, then show diff on its row are clicked, '
        'then its 3 removed lines come back, hide diff at the first one\'s end.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(boxOn('  log(1);'));
          await letPageSettle(tester);

          await tester.tap(
            find.descendant(
              of: removedRow,
              matching: find.bySemanticsLabel('show diff'),
            ),
          );
          await letPageSettle(tester);

          expect(codeShown(tester), [
            '1 void trim() {',
            '2 −   log(1); hide diff',
            '3 −   log(2);',
            '4 −   log(3);',
            '2 }',
          ]);
        },
      );

      testWidgets(
        'when its box is clicked and its motion is midway, '
        'then its row is fading in over its first removed line, the line under them rising.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final from = tester.getTopLeft(codeLine('}')).dy;

          await tester.tap(boxOn('  log(1);'));
          await tester.pump();
          await tester.pump(midMotion);
          final over = tester.widget<FadeTransition>(
            find
                .ancestor(of: removedRow, matching: find.byType(FadeTransition))
                .first,
          );
          final midway = (
            over: over.opacity.value,
            top: tester.getTopLeft(codeLine('}')).dy,
          );
          await letPageSettle(tester);
          final to = tester.getTopLeft(codeLine('}')).dy;

          expect(
            (
              over: midway.over > 0 && midway.over < 1,
              rising: midway.top > to && midway.top < from,
            ),
            (over: true, rising: true),
          );
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" whose file lib/bench.dart has one change, marked, turning final value = first; into a line that fills two of the code\'s rows whole, with } under it,',
    () {
      testWidgets('when it opens, '
          'then show diff stands on a row under it, in reach of a click.', (
        tester,
      ) async {
        await openFillingTwoRows(
          tester,
          from: 'final value = first;',
          after: '}',
        );

        expect(
          inReviewCode(find.text('show diff')).hitTestable(),
          findsOneWidget,
        );
      });

      testWidgets(
        'when show diff is clicked, '
        "then on the glide's first frame } stands where it stood, its row leaving inside the glide.",
        (tester) async {
          await openFillingTwoRows(
            tester,
            from: 'final value = first;',
            after: '}',
          );
          final before = tester.getTopLeft(codeLine('}')).dy;

          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          await tester.pump();

          expect(tester.getTopLeft(codeLine('}')).dy, before);
        },
      );

      testWidgets(
        'when show diff, then hide diff are clicked, '
        "then on the glide's first frame } stands where it stood, show diff's row coming inside the glide.",
        (tester) async {
          await openFillingTwoRows(
            tester,
            from: 'final value = first;',
            after: '}',
          );
          await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
          await letPageSettle(tester);
          final before = tester.getTopLeft(codeLine('}')).dy;

          await tester.tap(inReviewCode(find.bySemanticsLabel('hide diff')));
          await tester.pump();

          expect(tester.getTopLeft(codeLine('}')).dy, before);
        },
      );
    },
  );

  group(
    'Given the review of the branch "bench" whose file lib/bench.dart has one change, marked, turning final value = first; into a line longer than the code is wide,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = replacingReview(
          'final value = first;',
          'final value = ${List.filled(200, 'part').join(' + ')};',
        ),
      );

      testWidgets(
        'when Wrap long lines is turned off and the code is scrolled all the way across, '
        'then show diff, past its end, is in reach of a click.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReview(find.bySemanticsLabel('Wrap long lines')));
          await letPageSettle(tester);

          final across = tester
              .state<ScrollableState>(
                inReviewCode(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is Scrollable &&
                        widget.axisDirection == AxisDirection.right,
                  ),
                ),
              )
              .position;
          across.jumpTo(across.maxScrollExtent);
          await letPageSettle(tester);

          expect(
            inReviewCode(find.text('show diff')).hitTestable(),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its 3 changes marked, "
    'when the light theme is on, the box on its first change is clicked and the window is captured, '
    "then the capture shows its final code on the band, show diff at its first added line's end.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted.light');

      expect(codeShown(tester).take(6), [pickerAbove, ...pickAccepted]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its first change marked, "
    'when the light theme is on, show diff is clicked and the window is captured, '
    "then the capture shows its diff faded, hide diff at its removed line's end.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted-diff.light');

      expect(
        codeShown(tester)[3],
        '12 −     return ModelList(models); hide diff',
      );
    },
  );

  testWidgets(
    'Given the review of the branch "bench", nothing marked, whose file lib/trim.dart takes out its 3 lines log(1), log(2) and log(3), '
    'when the light theme is on, its box is clicked and the window is captured, '
    'then the capture shows them in one row, 3 removed lines, reviewed.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        removingReview(
          'lib/trim.dart',
          before: 'void trim() {',
          removed: ['  log(1);', '  log(2);', '  log(3);'],
          after: '}',
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(boxOn('  log(1);'));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted-removed.light');

      expect(codeShown(tester)[1], '3 removed lines, reviewed show diff');
    },
  );

  testWidgets(
    "Given the picker's review given the window, none of its 3 changes marked, "
    'when the dark theme is on, the box on its first change is clicked and the window is captured, '
    "then the capture shows its final code on the band, show diff at its first added line's end.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewExpanded(tester);
      await tester.tap(boxOn(pickBox));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted.dark');

      expect(codeShown(tester).take(6), [pickerAbove, ...pickAccepted]);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its first change marked, "
    'when the dark theme is on, show diff is clicked and the window is captured, '
    "then the capture shows its diff faded, hide diff at its removed line's end.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(inReviewCode(find.bySemanticsLabel('show diff')));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted-diff.dark');

      expect(
        codeShown(tester)[3],
        '12 −     return ModelList(models); hide diff',
      );
    },
  );

  testWidgets(
    'Given the review of the branch "bench", nothing marked, whose file lib/trim.dart takes out its 3 lines log(1), log(2) and log(3), '
    'when the dark theme is on, its box is clicked and the window is captured, '
    'then the capture shows them in one row, 3 removed lines, reviewed.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        removingReview(
          'lib/trim.dart',
          before: 'void trim() {',
          removed: ['  log(1);', '  log(2);', '  log(3);'],
          after: '}',
        ),
      );
      await openReviewExpanded(tester);
      await tester.tap(boxOn('  log(1);'));
      await letPageSettle(tester);

      await captureWindow(tester, 'review-accepted-removed.dark');

      expect(codeShown(tester)[1], '3 removed lines, reviewed show diff');
    },
  );
}
