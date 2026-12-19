import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewFile;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show NotePlus, addedGround;
import 'package:ruddr_flutter/src/shell/review_pane.dart' show wholeFileLabel;

import '../support/app.dart' show mouseIn;
import '../support/buttons.dart' show paletteOf;
import '../support/code_cursor.dart' show clickWord;
import '../support/motion.dart';
import '../support/pages.dart' hide noteButton;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart'
    show historyCode, historyFileRow, openHistoryExpanded;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_itself_test.dart' show boxInList, noteButton;
import 'review_notes_test.dart'
    show
        addedLine12,
        ctrlClick,
        dragGutter,
        line42,
        line44,
        newNote,
        noteBackend,
        numberOf;

// A line under the pointer (A358; review.md, *Round 6*'s *Under the
// pointer*; page 93's `#code-d`, rules 6 and 7, and `#note-e`, rule 19):
// it takes a faint ground at once, an added or a removed one keeping its
// own; its + stands in its gutter, a click on it starting a note on the
// line and a drag from it widening it as it goes, within its change, the
// number's click and drag staying as they were; with a new note's card
// open, Shift and a click on another line of its change widen it to there,
// in History too, and on any other line leave it where it stands.

/// The picker's line 41, which opens its pick, around its second change.
const line41 = '  void pick(Model model) {';

/// The picker's line 30, between its changes, which its whole file shows.
const line30 = "  // The picker's line 30.";

/// The picker's line 11, which its first change shows above the lines it
/// changed.
const line11 = '    final models = ref.watch(modelsProvider);';

/// The picker's line 13, which its second commit wrote.
const line13 = '    return ModelList(models, picked: picked);';

/// Rests [mouse] on the gutter's number of the code's line reading [text],
/// left of where its + stands.
Future<void> restOnLine(
  WidgetTester tester,
  TestGesture mouse,
  String text,
) async {
  await mouse.moveTo(numberOf(tester, text));
  await tester.pump();
}

/// Rests [mouse] on the code's line reading [from], presses its +, drags
/// it straight down to the line reading [to], lets go, and waits out what
/// that moves.
Future<void> dragFromPlus(
  WidgetTester tester,
  TestGesture mouse,
  String from,
  String to,
) async {
  await restOnLine(tester, mouse, from);
  final plus = tester.getCenter(notePlusOn(from));
  await mouse.moveTo(plus);
  await tester.pump();
  await mouse.down(plus);
  await mouse.moveTo(Offset(plus.dx, tester.getCenter(codeLine(to)).dy));
  await tester.pump();
  await mouse.up();
  await letPageSettle(tester);
}

/// Whether the new note's box is on [lines], as its head names them.
bool noteOn(String lines) =>
    find
        .descendant(of: newNote, matching: find.text('On “$lines”'))
        .evaluate()
        .length ==
    1;

void main() {
  readsSemantics();

  group("Given the picker's review given the window, no note on it yet,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when the mouse rests on line 44, around its changes, '
        'then line 44 stands on the ground under the pointer.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line44);

      expect(
        groundOn(tester, line44),
        paletteOf(tester, codeLine(line44)).codeInks.hovered,
      );
    });

    testWidgets('when the mouse rests on line 44 and then on line 41, '
        'then line 44 stands on no ground again.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line44);
      await restOnLine(tester, mouse, line41);

      expect(groundOn(tester, line44), isNull);
    });

    testWidgets('when the mouse rests on the added line 42, '
        'then line 42 keeps its added ground.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line42);

      expect(
        groundOn(tester, line42),
        addedGround(paletteOf(tester, codeLine(line42))),
      );
    });

    testWidgets('when the mouse rests on line 41 and then on line 44, '
        "then line 44's + shows in its gutter, and no other line's.", (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line41);
      await restOnLine(tester, mouse, line44);

      expect(
        (
          shown: notePluses.evaluate().length,
          on44: notePlusOn(line44).evaluate().length,
        ),
        (shown: 1, on44: 1),
      );
    });

    testWidgets('when the mouse rests on line 44 and its + is clicked, '
        'then a new note opens on line 44.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line44);
      await mouse.moveTo(tester.getCenter(notePlusOn(line44)));
      await tester.pump();
      await mouse.down(tester.getCenter(notePlusOn(line44)));
      await mouse.up();
      await letPageSettle(tester);

      expect(noteOn('picker.dart 44'), isTrue);
    });

    testWidgets("when the mouse drags from line 42's + down to line 44, "
        'then a new note opens on lines 42 to 44, its head saying so.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);

      await dragFromPlus(tester, mouse, line42, line44);

      expect(noteOn('picker.dart 42–44'), isTrue);
    });

    testWidgets(
      "when the mouse drags from line 11's + down to line 42, of the picker's other change, "
      "then a new note opens on lines 11 to 14, as far as its line's change goes.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);

        await dragFromPlus(tester, mouse, line11, line42);

        expect(noteOn('picker.dart 11–14'), isTrue);
      },
    );

    testWidgets(
      "when line 11's number is dragged down the gutter to line 42, of the picker's other change, "
      "then a new note opens on lines 11 to 42, as the number's drag takes them.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await dragGutter(tester, line11, line42);

        expect(noteOn('picker.dart 11–42'), isTrue);
      },
    );

    testWidgets(
      "when line 42's + is pressed, and the next commit takes its change away before the mouse lets go on line 12, "
      'then no new note opens.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await restOnLine(tester, mouse, line42);
        final plus = tester.getCenter(notePlusOn(line42));
        await mouse.moveTo(plus);
        await tester.pump();

        await mouse.down(plus);
        await tester.pump();
        backend.tellReview(
          ReviewPage.atThird(
            files: const [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [ReviewPage.pickChange],
              ),
            ],
          ),
        );
        await letPageSettle(tester);
        await mouse.moveTo(numberOf(tester, addedLine12));
        await tester.pump();
        await mouse.up();
        await letPageSettle(tester);

        expect(newNote, findsNothing);
      },
    );

    testWidgets("when the mouse moves from line 44's number onto its +, "
        'then the + grows a step each frame until it stands raised.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      final mouse = await mouseIn(tester);
      await restOnLine(tester, mouse, line44);

      await mouse.moveTo(tester.getCenter(notePlusOn(line44)));
      await tester.pump();
      final grows = [
        notePlusScale(tester),
        ...await eachFrame(tester, motionLimit, () => notePlusScale(tester)),
      ];

      expect(grows, stepsEachFrameTo(NotePlus.raised));
    });
  });

  group(
    "Given the picker's review given the window, the system's animations off,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when the mouse moves from line 44's number onto its +, "
          'then the + stands raised at once.', (tester) async {
        setReducedMotion(tester);
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final mouse = await mouseIn(tester);
        await restOnLine(tester, mouse, line44);

        await mouse.moveTo(tester.getCenter(notePlusOn(line44)));
        await tester.pump();

        expect(notePlusScale(tester), NotePlus.raised);
      });
    },
  );

  group(
    "Given the picker's review given the window, a new note begun on its line 12 by a click with Ctrl held,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        'when line 14, the last of the same change, is clicked with Shift held, '
        "then the note's card stands on lines 12 to 14.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, addedLine12);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tap(codeLineAt(ReviewPage.picker, 14));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(noteOn('picker.dart 12–14'), isTrue);
        },
      );

      testWidgets(
        "when line 42, of the picker's other change, is clicked with Shift held, "
        "then the note's card stays open on line 12.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, addedLine12);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tap(codeLine(line42));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(noteOn('picker.dart 12'), isTrue);
        },
      );

      testWidgets(
        "when line 42's number, of the picker's other change, is clicked with Shift held, "
        "then the note's card stays open on line 12.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, addedLine12);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tapAt(numberOf(tester, line42));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(noteOn('picker.dart 12'), isTrue);
        },
      );

      testWidgets("when line 42, of the picker's other change, is clicked, "
          "then the note's card closes, as a click outside it does (A213).", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await ctrlClick(tester, addedLine12);

        await tester.tap(codeLine(line42));
        await letPageSettle(tester);

        expect(
          (
            notes: newNote.evaluate().length,
            line42: codeLine(line42).evaluate().length,
          ),
          (notes: 0, line42: 1),
        );
      });
    },
  );

  group(
    "Given the picker's review given the window, your note on its lines 42 to 43, and a new note begun on its line 12 by a click with Ctrl held,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets('when line 42, under your note, is clicked with Shift held, '
          "then the new note's card stays open on line 12.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await ctrlClick(tester, addedLine12);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(codeLine(line42));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await letPageSettle(tester);

        expect(noteOn('picker.dart 12'), isTrue);
      });
    },
  );

  group(
    "Given the picker's review given the window, your note on its lines 42 to 43, and a new note begun on the review itself by Note on its bar,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend());

      testWidgets('when line 42, under your note, is clicked with Shift held, '
          'then the new note stays open on the review itself.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(noteButton);
        await letPageSettle(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(codeLine(line42));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: boxInList,
            matching: find.text('On “the review”'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        "when line 42's number, under your note, is clicked with Shift held, "
        'then the new note stays open on the review itself.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(noteButton);
          await letPageSettle(tester);

          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.tapAt(numberOf(tester, line42));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await letPageSettle(tester);

          expect(
            find.descendant(
              of: boxInList,
              matching: find.text('On “the review”'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group("Given the picker's review given the window, shown whole,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when the mouse rests on line 30, between its changes, '
        'then line 30 stands on the ground under the pointer.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReview(find.bySemanticsLabel(wholeFileLabel)));
      await letPageSettle(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line30);

      expect(
        groundOn(tester, line30),
        paletteOf(tester, codeLine(line30)).codeInks.hovered,
      );
    });

    testWidgets('when the mouse rests on line 30 and its + is clicked, '
        'then a new note opens on line 30.', (tester) async {
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await tester.tap(inReview(find.bySemanticsLabel(wholeFileLabel)));
      await letPageSettle(tester);
      final mouse = await mouseIn(tester);

      await restOnLine(tester, mouse, line30);
      await mouse.moveTo(tester.getCenter(notePlusOn(line30)));
      await tester.pump();
      await mouse.down(tester.getCenter(notePlusOn(line30)));
      await mouse.up();
      await letPageSettle(tester);

      expect(noteOn('picker.dart 30'), isTrue);
    });

    testWidgets(
      "when the mouse drags from line 12's + down to line 30, between its changes, "
      "then a new note opens on lines 12 to 14, as far as its line's change goes.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReview(find.bySemanticsLabel(wholeFileLabel)));
        await letPageSettle(tester);
        final mouse = await mouseIn(tester);

        await dragFromPlus(tester, mouse, addedLine12, line30);

        expect(noteOn('picker.dart 12–14'), isTrue);
      },
    );

    testWidgets(
      'when a new note is begun on line 12 by a click with Ctrl held, and line 14, the last of the same change, is clicked with Shift held, '
      "then the note's card stands on lines 12 to 14.",
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inReview(find.bySemanticsLabel(wholeFileLabel)));
        await letPageSettle(tester);

        await ctrlClick(tester, addedLine12);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.tap(codeLineAt(ReviewPage.picker, 14));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await letPageSettle(tester);

        expect(noteOn('picker.dart 12–14'), isTrue);
      },
    );
  });

  testWidgets(
    "Given the picker's review given a window 1920 by 1400, shown whole, a new note begun on its line 12 by a click with Ctrl held, "
    "when line 42, of the picker's other change, is clicked with Shift held, "
    "then the note's card stays open on line 12.",
    (tester) async {
      await startWithReview(
        tester,
        ReviewPage.backend(),
        size: const Size(1920, 1400),
      );
      await openReviewExpanded(tester);
      await tester.tap(inReview(find.bySemanticsLabel(wholeFileLabel)));
      await letPageSettle(tester);
      await ctrlClick(tester, addedLine12);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(codeLine(line42));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await letPageSettle(tester);

      expect(noteOn('picker.dart 12'), isTrue);
    },
  );

  testWidgets(
    "Given the picker's review given the window, git reading what its second commit alone changed and its files' texts at the first commit and at it, History open on that commit's picker.dart, "
    'when a click puts the cursor on its line 13, c begins a note there, and its line 14, the last of the same change, is clicked with Shift held, '
    "then the note's card stands on lines 13 to 14 (review.md, *Round 5*'s *Commits*: History's code takes notes as the review's does).",
    (tester) async {
      await openHistoryExpanded(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);

      await clickWord(tester, historyCode, line13, 'ModelList');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await letPageSettle(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(codeLineAt(ReviewPage.picker, 14, code: historyCode));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await letPageSettle(tester);

      expect(noteOn('picker.dart 13–14'), isTrue);
    },
  );
}
