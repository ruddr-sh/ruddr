import 'dart:async';

import 'package:flutter/widgets.dart' show RichText, Semantics;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, ReviewCommit, ReviewFileCode;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show wholeFileLabel;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/buttons.dart' show pressedFace, toggleFaceOf;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// The lines between two changes of a file stand folded, as how many; a
// click opens them in their place, read from the review's head (A101;
// S117's `reviews.lines`), numbered as the lines around them, growing open
// as a fold does (motion.md). Every run of a file's lines folds the same
// way, above its first change, between two and below its last, a click
// opening 20 more toward the change or all of them, and under its last
// line its end; Whole file opens every fold (A273; review.md, *Round 5*'s
// *The code*; page 72's #code-b and #code-c).

/// The fold of the picker's lines at [at] its changes, of those the code
/// shows.
Finder foldAt(CodeFoldAt at) => inReviewCode(
  find.byWidgetPredicate(
    (widget) =>
        widget is ReviewFoldRow &&
        widget.fold is CodeFold &&
        (widget.fold as CodeFold).at == at,
  ),
);

/// The fold between the picker's two changes.
Finder get theFold => foldAt(CodeFoldAt.between);

/// The button of the fold [fold] finds that screen readers find as
/// [label], as "All 26 lines" or "9 lines, up": its words, and which way
/// it opens.
Finder buttonOf(Finder fold, String label) => find.descendant(
  of: fold,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Semantics &&
        (widget.properties.button ?? false) &&
        widget.properties.label == label,
  ),
);

/// The fold's button that opens all of its 26 lines.
Finder get allOfTheFold => buttonOf(theFold, 'All 26 lines');

/// The picker at its head with 30 lines more under its second change,
/// made up, each saying its number: its 75 lines.
final pickerLonger = [
  ...ReviewPage.pickerAtHead,
  for (var number = 46; number <= 75; number++)
    "  // The picker's line $number.",
];

/// The picker's line 15, the first the fold holds, and its line 40, the
/// last.
String get line15 => ReviewPage.pickerAtHead[14];
String get line40 => ReviewPage.pickerAtHead[39];

/// What each button of the fold [fold] finds says, as its words and
/// which way it opens: "9 lines, up", "20 lines, down", "All 26 lines".
List<String> buttonsOf(WidgetTester tester, Finder fold) => [
  for (final element
      in find
          .descendant(
            of: fold,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is Semantics && (widget.properties.button ?? false),
            ),
          )
          .evaluate())
    (element.widget as Semantics).properties.label!,
];

/// The picker's lines [first] to [last] at its head as the code shows
/// them, numbered, from [text].
List<String> linesOf(List<String> text, int first, int last) => [
  for (var number = first; number <= last; number++)
    '$number ${text[number - 1]}',
];

/// The rows the code shows from the one reading [from], as many as [count].
List<String> shownFrom(WidgetTester tester, String from, int count) {
  final shown = codeShown(tester);
  final at = shown.indexOf(from);
  return shown.sublist(at, at + count);
}

void main() {
  readsSemantics();

  group(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when the fold's All 26 lines is clicked, "
        "then the server is asked for the picker's lines 15 to 40 at its head.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          expect(backend.reviewLinesRead, ['${ReviewPage.picker} head 15–40']);
        },
      );

      testWidgets(
        "when the fold's All 26 lines is clicked, "
        'then its lines stand in its place, numbered as the lines around them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          final shown = codeShown(tester);
          expect(shown.sublist(6, 9), [
            '14   }',
            '15 $line15',
            '16 ${ReviewPage.pickerAtHead[15]}',
          ]);
          expect(shown.sublist(32, 35), [
            '40 $line40',
            '41   void pick(Model model) {',
            '42 +     if (model == state) return;',
          ]);
          expect(theFold, findsNothing);
        },
      );

      testWidgets(
        "when the fold's All 26 lines is clicked, "
        'then midway its lines are growing open, cut short of their height.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          await tester.tap(allOfTheFold);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );
          await letPageSettle(tester);
          final after = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          expect(midway.dy, inExclusiveRange(before.dy, after.dy));
        },
      );

      testWidgets("when the fold's All 26 lines is clicked, "
          "then within motion.md's limit its lines stand open.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(allOfTheFold);
        await tester.pump();
        await tester.pump();
        await tester.pump(motionLimit);
        final within = tester.getTopLeft(
          codeLine('  void pick(Model model) {'),
        );
        await letPageSettle(tester);

        expect(
          within,
          tester.getTopLeft(codeLine('  void pick(Model model) {')),
        );
      });
    },
  );

  group(
    "Given the review given a full-HD window, the 26 lines between the picker's changes opened,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when the third commit lands, and the fold's All 26 lines is clicked again, "
        'then its lines are read again, and stand in its place.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          backend.tellReview(ReviewPage.atThird());
          await letPageSettle(tester);
          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          expect(backend.reviewLinesRead, [
            '${ReviewPage.picker} head 15–40',
            '${ReviewPage.picker} head 15–40',
          ]);
          expect(inReviewCode(find.text(line15)), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and reduced motion, '
    "when the fold's All 26 lines is clicked, "
    'then the frame its lines come in shows them whole, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend(), size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(allOfTheFold);
      await tester.pump();
      await tester.pump();

      expect(
        (
          line15: inReviewCode(find.text(line15)).evaluate().length,
          moving: moving(tester),
        ),
        (line15: 1, moving: false),
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        "when the fold's All 26 lines is clicked, "
        'then its lines stand open in its place, none of them read from the server.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          expect(
            (
              read: backend.reviewLinesRead.length,
              line15: inReviewCode(find.text(line15)).evaluate().length,
              line40: inReviewCode(find.text(line40)).evaluate().length,
            ),
            (read: 0, line15: 1, line40: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server slow to read them,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      /// Holds the server's reads of lines until it completes, made in the
      /// tester's zone, where it can come while the test runs.
      Completer<void> holdReads() {
        final read = Completer<void>();
        backend.reviewLinesHeld = read.future;
        addTearDown(() => read.isCompleted ? null : read.complete());
        return read;
      }

      testWidgets("when the fold's All 26 lines is clicked and the wait holds, "
          'then the fold says it reads its 26 lines.', (tester) async {
        holdReads();
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(allOfTheFold);
        await tester.pump();
        await tester.pump(onItsWayAfter);

        expect(inReviewCode(find.text('Reading 26 lines…')), findsOneWidget);
      });

      testWidgets(
        "when the fold's All 26 lines is clicked, clicked again while its lines are read, and they come, "
        'then they stand open in its place.',
        (tester) async {
          final read = holdReads();
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(allOfTheFold);
          await tester.pump();
          await tester.tap(allOfTheFold);
          await tester.pump();
          read.complete();
          await letPageSettle(tester);

          expect(inReviewCode(find.text(line15)), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its 26 lines between its changes folded, and a server that doesn't answer their read in 20 s,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend()
          ..reviewLinesFailure = TimeoutException(
            'Not answered',
            const Duration(seconds: 20),
          ),
      );

      testWidgets("when the fold's All 26 lines is clicked, "
          "then it says it couldn't read its 26 lines, and why.", (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(allOfTheFold);
        await letPageSettle(tester);

        expect(
          (
            failed: inReviewCode(
              find.text("Couldn't read 26 lines"),
            ).evaluate().length,
            why: inReviewCode(
              find.text("The server didn't answer in 20 s"),
            ).evaluate().length,
          ),
          (failed: 1, why: 1),
        );
      });

      testWidgets(
        "when the fold's All 26 lines is clicked, the server then answers, and the line saying it couldn't read them is clicked, "
        'then its lines stand open in its place.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(allOfTheFold);
          await letPageSettle(tester);
          backend.reviewLinesFailure = null;

          await tester.tap(inReviewCode(find.text("Couldn't read 26 lines")));
          await letPageSettle(tester);

          expect(inReviewCode(find.text(line15)), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, 30 lines more under its second change, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          files: {
            (ReviewPage.id, ReviewPage.picker, CodeSide.head): pickerLonger,
          },
        )..sendsTexts = true,
      );

      testWidgets(
        'when the review opens, '
        "then the fold above the first change opens its 9 lines up, the one between 20 lines down, 20 lines up or all 26, and the one under the second 20 lines down or all 30 (page 93's #code-e).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(
            (
              above: buttonsOf(tester, foldAt(CodeFoldAt.above)).join(' / '),
              between: buttonsOf(
                tester,
                foldAt(CodeFoldAt.between),
              ).join(' / '),
              below: buttonsOf(tester, foldAt(CodeFoldAt.below)).join(' / '),
            ),
            (
              above: '9 lines, up',
              between: '20 lines, down / 20 lines, up / All 26 lines',
              below: '20 lines, down / All 30 lines',
            ),
          );
        },
      );

      testWidgets("when the fold above the first change's 9 lines is clicked, "
          'then lines 1 to 9 stand above line 10, numbered as it is.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);

        await tester.tap(buttonOf(foldAt(CodeFoldAt.above), '9 lines, up'));
        await letPageSettle(tester);

        expect(codeShown(tester).take(10), linesOf(pickerLonger, 1, 10));
      });

      testWidgets(
        "when the fold between the changes' 20 lines down is clicked, "
        'then lines 15 to 34 stand under line 14, over the fold of the 6 lines left, which opens them all at once.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(
            find.descendant(
              of: theFold,
              matching: find.bySemanticsLabel('20 lines, down'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (
              lines: shownFrom(tester, '14   }', 21).join('\n'),
              fold: buttonsOf(tester, theFold).join(' / '),
            ),
            (
              lines: ['14   }', ...linesOf(pickerLonger, 15, 34)].join('\n'),
              fold: '6 lines',
            ),
          );
        },
      );

      testWidgets(
        "when the fold between the changes' 20 lines up is clicked, "
        'then lines 21 to 40 stand over line 41, under the fold of the 6 lines left.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(
            find.descendant(
              of: theFold,
              matching: find.bySemanticsLabel('20 lines, up'),
            ),
          );
          await letPageSettle(tester);

          expect(shownFrom(tester, '6 lines', 22), [
            '6 lines',
            ...linesOf(pickerLonger, 21, 40),
            '41   void pick(Model model) {',
          ]);
        },
      );

      testWidgets(
        "when the fold between the changes' 20 lines down is clicked, then its 6 lines left, "
        'then lines 15 to 40 stand between lines 14 and 41, with no fold left between them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(
            find.descendant(
              of: theFold,
              matching: find.bySemanticsLabel('20 lines, down'),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(buttonOf(theFold, '6 lines'));
          await letPageSettle(tester);

          expect(
            (
              lines: shownFrom(tester, '14   }', 28).join('\n'),
              fold: theFold.evaluate().length,
            ),
            (
              lines: [
                '14   }',
                ...linesOf(pickerLonger, 15, 40),
                '41   void pick(Model model) {',
              ].join('\n'),
              fold: 0,
            ),
          );
        },
      );

      testWidgets(
        "when the fold under the second change's 20 lines down is clicked, "
        'then lines 46 to 65 stand under line 45, over the fold of the 10 lines left.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(
            find.descendant(
              of: foldAt(CodeFoldAt.below),
              matching: find.bySemanticsLabel('20 lines, down'),
            ),
          );
          await letPageSettle(tester);

          expect(shownFrom(tester, '45   }', 22), [
            '45   }',
            ...linesOf(pickerLonger, 46, 65),
            '10 lines',
          ]);
        },
      );

      testWidgets(
        "when the fold under the second change's All 30 lines is clicked, "
        'then lines 46 to 75 stand under line 45, and the end of picker.dart under them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(buttonOf(foldAt(CodeFoldAt.below), 'All 30 lines'));
          await letPageSettle(tester);

          expect(
            (
              lines: shownFrom(tester, '45   }', 31).join('\n'),
              end:
                  tester.getTopLeft(codeFileEnd(ReviewPage.picker)).dy >=
                  tester.getBottomLeft(codeLine(pickerLonger[74])).dy,
            ),
            (
              lines: ['45   }', ...linesOf(pickerLonger, 46, 75)].join('\n'),
              end: true,
            ),
          );
        },
      );

      testWidgets(
        "when the fold between the changes' 20 lines down is clicked, "
        'then midway its lines are growing open under line 14, line 41 between where it stood and where it comes to rest.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          await tester.tap(
            find.descendant(
              of: theFold,
              matching: find.bySemanticsLabel('20 lines, down'),
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );
          await letPageSettle(tester);
          final after = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          expect(midway.dy, inExclusiveRange(before.dy, after.dy));
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its last line its second change's, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        'when the review opens, '
        'then right under line 45 stands the end of picker.dart, and no fold stands under the second change.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);

          await openReviewExpanded(tester);

          expect(
            (
              end:
                  tester.getTopLeft(codeFileEnd(ReviewPage.picker)).dy >=
                  tester.getBottomLeft(codeLine('  }').last).dy,
              below: foldAt(CodeFoldAt.below).evaluate().length,
            ),
            (end: true, below: 0),
          );
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, 30 lines more under its second change, its changes 2, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          files: {
            (ReviewPage.id, ReviewPage.picker, CodeSide.head): pickerLonger,
          },
        )..sendsTexts = true,
      );

      testWidgets(
        'when Whole file is clicked, '
        "then the picker stands from its line 1, every line to line 45 in its order, its changes still on their lines, no fold between them (page 72's #code-c).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            codeShown(tester).take(46).join('\n'),
            [
              ...linesOf(pickerLonger, 1, 11),
              '12 −     return ModelList(models);',
              '12 +     final picked = ref.watch(pickedProvider);',
              '13 +     return ModelList(models, picked: picked);',
              ...linesOf(pickerLonger, 14, 41),
              '42 +     if (model == state) return;',
              '43 +     state = model;',
              ...linesOf(pickerLonger, 44, 45),
            ].join('\n'),
          );
        },
      );

      testWidgets(
        'when Whole file is clicked and the code taken to its foot, '
        "then lines 46 to 75 stand under line 45, and the end of picker.dart under them (page 72's #code-c).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await takeCodeToFoot(tester);

          expect(
            (
              lines: shownFrom(tester, '45   }', 31).join('\n'),
              end:
                  tester.getTopLeft(codeFileEnd(ReviewPage.picker)).dy >=
                  tester.getBottomLeft(codeLine(pickerLonger[74])).dy,
            ),
            (
              lines: ['45   }', ...linesOf(pickerLonger, 46, 75)].join('\n'),
              end: true,
            ),
          );
        },
      );

      testWidgets('when Whole file is clicked, '
          'then the pill still counts its 2 changes, as it did.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        final counted = pillOf(tester);

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          (ofTwo: counted.endsWith('of 2'), after: pillOf(tester)),
          (ofTwo: true, after: counted),
        );
      });

      testWidgets('when Whole file is clicked twice, '
          'then the picker stands as it stood, its folds folded again.', (
        tester,
      ) async {
        await startWithReview(tester, backend, size: wideWindow);
        await openReviewExpanded(tester);
        final stood = codeShown(tester);
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(codeShown(tester), stood);
      });

      testWidgets(
        'when Whole file is clicked, '
        'then midway its lines are growing open, line 41 between where it stood and where it comes to rest.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          await tester.tap(wholeFileButton);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );
          await letPageSettle(tester);
          final after = tester.getTopLeft(
            codeLine('  void pick(Model model) {'),
          );

          expect(midway.dy, inExclusiveRange(before.dy, after.dy));
        },
      );
    },
  );

  group(
    "Given the review given a full-HD window, its second commit landed since your review, touching the picker and its test, the picker's last line its second change's, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        )..sendsTexts = true,
      );

      testWidgets(
        'when Since your review is clicked, '
        "then the end of picker.dart says nothing in its room, and picker_test.dart's head stands right under that room (review-eof/p1 A).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          final end = tester.getRect(codeFileEnd(ReviewPage.picker));
          expect(
            (
              words: find
                  .descendant(
                    of: codeFileEnd(ReviewPage.picker),
                    matching: find.byType(RichText),
                  )
                  .evaluate()
                  .length,
              endOf: inReviewCode(
                find.textContaining('End of'),
              ).evaluate().length,
              room: end.height > 0,
              head: tester.getTopLeft(fileHeadAt(ReviewPage.pickerTest)).dy,
            ),
            (words: 0, endOf: 0, room: true, head: end.bottom),
          );
        },
      );
    },
  );

  // Where the code's head is narrow, Changes or Whole file is one button,
  // as Wrap is: Whole file, in the accent's ink while the file shows whole
  // (review.md, *Changes or Whole file*).
  // Whole file reads what the review doesn't hold of the file, its text
  group(
    "Given the review docked beside its chat, its code's head under 640 wide, the picker shown, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        'when its Whole file toggle is clicked, '
        'then the picker shows whole, no fold standing, and the toggle stands pressed (page 93, rule 24).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              folds: foldsStanding.evaluate().length,
              face: toggleFaceOf(tester, wholeFileButton),
            ),
            (
              folds: 0,
              face: pressedFace(Palette.of(tester.element(reviewCode))),
            ),
          );
        },
      );

      testWidgets(
        'when its Whole file toggle is clicked twice, '
        'then the picker stands as it stood, its folds folded again, and the toggle drawn as it was.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          final stood = codeShown(tester).join('\n');
          final face = toggleFaceOf(tester, wholeFileButton);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              shown: codeShown(tester).join('\n'),
              face: toggleFaceOf(tester, wholeFileButton),
            ),
            (shown: stood, face: face),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, its code\'s head 640 wide or more, the picker shown, '
    'when the review opens, '
    'then its head holds Whole file as its icon toggle, and no Changes or Whole file tab (page 93, rule 24).',
    (tester) async {
      await startWithReview(tester, ReviewPage.backend(), size: wideWindow);

      await openReviewExpanded(tester);

      expect(
        (
          changes: inReview(find.text('Changes')).evaluate().length,
          whole: inReview(find.text(wholeFileLabel)).evaluate().length,
          toggle: wholeFileButton.evaluate().length,
        ),
        (changes: 0, whole: 0, toggle: 1),
      );
    },
  );

  // not come: its folds' lines and those under its last change to its end,
  // as a fold opened does (S117; review.md, *Round 5*'s *Changes or Whole
  // file*).
  // file*).
  group(
    "Given the review given a full-HD window, the picker shown, 30 lines more under its second change, its changes 2, and a server that gives no texts by their blobs, only the lines a fold reads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          files: {
            (ReviewPage.id, ReviewPage.picker, CodeSide.head): pickerLonger,
          },
        ),
      );

      testWidgets(
        'when Whole file is clicked, '
        "then the picker stands from its line 1, every line to line 45 in its order, its changes still on their lines, no fold between them.",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            codeShown(tester).take(46).join('\n'),
            [
              ...linesOf(pickerLonger, 1, 11),
              '12 −     return ModelList(models);',
              '12 +     final picked = ref.watch(pickedProvider);',
              '13 +     return ModelList(models, picked: picked);',
              ...linesOf(pickerLonger, 14, 41),
              '42 +     if (model == state) return;',
              '43 +     state = model;',
              ...linesOf(pickerLonger, 44, 45),
            ].join('\n'),
          );
        },
      );

      testWidgets(
        'when Whole file is clicked and the code taken to its foot, '
        'then lines 46 to 75 stand under line 45, and the end of picker.dart under them.',
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await takeCodeToFoot(tester);

          expect(
            (
              lines: shownFrom(tester, '45   }', 31).join('\n'),
              end:
                  tester.getTopLeft(codeFileEnd(ReviewPage.picker)).dy >=
                  tester.getBottomLeft(codeLine(pickerLonger[74])).dy,
            ),
            (
              lines: ['45   }', ...linesOf(pickerLonger, 46, 75)].join('\n'),
              end: true,
            ),
          );
        },
      );

      testWidgets(
        "when the fold's 20 lines down is clicked, Whole file is clicked while those 20 lines are on their way, and they then come, "
        'then the fold between its changes is gone, its 26 lines standing between them.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.reviewLinesHeldAt['${ReviewPage.picker} head 15–34'] =
              held.future;
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          await tester.tap(
            find.descendant(
              of: theFold,
              matching: find.bySemanticsLabel('20 lines, down'),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          held.complete();
          await letPageSettle(tester);

          expect(
            (
              fold: theFold.evaluate().length,
              lines: shownFrom(
                tester,
                linesOf(pickerLonger, 14, 14).single,
                27,
              ).join('\n'),
            ),
            (fold: 0, lines: linesOf(pickerLonger, 14, 40).join('\n')),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the review given a full-HD window, the picker shown, its second commit holding its second change, Since your review showing that commit, '
    'and a server that gives no texts by their blobs, only the lines a fold reads, '
    'when Since your review is picked, and then Whole file, '
    "then the picker's line 12 at its head stands, its first change's, which the lens doesn't show as a change.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(since: const [ReviewPage.second]),
          commits: [
            ReviewPage.firstCommit,
            ReviewCommit(
              sha: ReviewPage.second,
              subject: 'fix: Keep the picked model once',
              author: 'app-implementer',
              at: ReviewPage.secondCommit.at,
              files: const [ReviewPage.picker, ReviewPage.pickerTest],
              changes: const ['c2', 'c3'],
              parents: const [ReviewPage.first],
            ),
          ],
        ),
        files: {
          (ReviewPage.id, ReviewPage.picker, CodeSide.head): pickerLonger,
        },
      );
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);
      await tester.tap(sinceLens);
      await letPageSettle(tester);

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(codeLine(pickerLonger[11]), findsOneWidget);
    },
  );

  testWidgets(
    "Given the review given a full-HD window, the picker shown, its changes 2, a server that gives no texts by their blobs, and that refuses every read of its lines, saying \"git can't read it\", "
    'when Whole file is clicked, '
    "then the fold over its first change says it couldn't read its 9 lines, the fold between its changes its 26, and the picker's end that it couldn't read its code, each saying why.",
    (tester) async {
      final backend = ReviewPage.backend()
        ..reviewLinesFailure = const Refused("git can't read it", passes: true);
      await startWithReview(tester, backend, size: wideWindow);
      await openReviewExpanded(tester);

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        (
          above: find
              .descendant(
                of: foldAt(CodeFoldAt.above),
                matching: find.text("Couldn't read 9 lines"),
              )
              .evaluate()
              .length,
          between: find
              .descendant(
                of: theFold,
                matching: find.text("Couldn't read 26 lines"),
              )
              .evaluate()
              .length,
          end: inReviewCode(
            find.text("Couldn't read its code"),
          ).evaluate().length,
          why: inReviewCode(find.text("git can't read it")).evaluate().length,
        ),
        (above: 1, between: 1, end: 1, why: 3),
      );
    },
  );

  group(
    "Given the review given a full-HD window, the picker shown, its line 20 reading \"final others = ref.watch(modelsProvider);\", a server that gives its files' texts by their blobs, and its language's code for every line of it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          files: {
            (ReviewPage.id, ReviewPage.picker, CodeSide.head): [
              for (final (at, line) in ReviewPage.pickerAtHead.indexed)
                at == 19 ? othersLine : line,
            ],
          },
        )..sendsTexts = true,
      );

      testWidgets(
        "when the fold's All 26 lines is clicked, "
        "then line 20's ref, watch and modelsProvider draw in the colours line 11's do (round 5: every line's colours from one place).",
        (tester) async {
          await startWithReview(tester, backend, size: wideWindow);
          await openReviewExpanded(tester);
          final review = backend.reviewOf(ReviewPage.id)!;
          backend.tellReview(
            review.withCode(
              ReviewPage.picker,
              ReviewFileCode(
                head: {
                  ...ReviewPage.pickerCode.head,
                  20: ReviewPage.pickerCode.head[11]!,
                },
                base: ReviewPage.pickerCode.base,
                symbols: ReviewPage.pickerCode.symbols,
              ),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(allOfTheFold);
          await letPageSettle(tester);

          final models = codeTextOf(
            '    final models = ref.watch(modelsProvider);',
          );
          final others = codeTextOf(othersLine);
          expect(
            [
              for (final word in ['ref', 'watch', 'modelsProvider'])
                colourOf(tester, others, word),
            ],
            [
              for (final word in ['ref', 'watch', 'modelsProvider'])
                colourOf(tester, models, word),
            ],
          );
        },
      );
    },
  );
}

/// Line 20 of the picker in the colours test, as long as line 11 and
/// naming the same things.
const othersLine = '    final others = ref.watch(modelsProvider);';
