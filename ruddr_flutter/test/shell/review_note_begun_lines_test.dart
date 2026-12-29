import 'dart:convert' show jsonEncode;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/review.dart' show Review;
import 'package:ruddr_flutter/src/shell/kept_boxes.dart' show noteOn;

import '../support/begun_in_review.dart';
import '../support/cut_off.dart' show SendsOnDevice, closeWindow, cutOffStart;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_card_test.dart' show boxInCode;
import 'review_note_card_test.dart'
    show clickInNewNote, newNoteWords, writeInNewNote;
import 'review_notes_test.dart' show ctrlClick;
import 'review_outdated_test.dart' show standsRightUnder;

// A note begun on a review's lines keeps its place by their words, as one on
// a file does (A639; A617): the review moves on while Ruddr is closed, and
// the note's box opens again on those lines, or says that they changed.

const words = 'Why here?';

void main() {
  readsSemantics();

  late FakeBackend backend;
  late SendsOnDevice sends;

  setUp(() {
    backend = ReviewPage.backend(review: pickerAtSecond);
    sends = SendsOnDevice();
  });

  /// Begins the note on the line reading [line], and closes Ruddr.
  Future<void> beginOn(WidgetTester tester, String line) async {
    await openRuddrOnReview(tester, backend, sends);
    await ctrlClick(tester, line);
    await writeInNewNote(tester, words);
    await tester.pump(const Duration(seconds: 1));
    await closeWindow(tester);
  }

  /// Has the review read [since], and opens Ruddr on it again.
  Future<void> openAgainOn(WidgetTester tester, Review since) async {
    backend.tellReview(since);
    await openRuddrOnReview(tester, backend, sends);
    await settle(tester);
  }

  group(
    "Given a note begun on the line 42 that the picker's second commit put in, and Ruddr closed,",
    () {
      testWidgets(
        'when a third commit writes three lines over it, and Ruddr is opened again, '
        'then its box stands under that line, 45 now, with your words.',
        (tester) async {
          await beginOn(tester, addedLine42);

          await openAgainOn(tester, threeOverThePick);

          expect(
            (
              under: standsRightUnder(tester, boxInCode, addedLine42),
              says: saidOn(tester, boxInCode),
              words: newNoteWords(tester),
            ),
            (under: true, says: 'picker.dart 45', words: words),
          );
        },
      );

      testWidgets(
        'when a third commit writes three lines over it, Ruddr is opened again, and the note is sent, '
        'then the server has it on line 42 at the second commit, as you read it.',
        (tester) async {
          await beginOn(tester, addedLine42);

          await openAgainOn(tester, threeOverThePick);
          await clickInNewNote(tester, 'Add note');

          expect(
            [
              for (final (_, entry) in backend.pageNotes)
                (entry.path, entry.address, entry.words),
            ],
            [('${ReviewPage.picker}:42', ReviewPage.second, words)],
          );
        },
      );

      testWidgets(
        'when a third commit writes that line anew, and Ruddr is opened again, '
        "then its box says it's outdated, with your words.",
        (tester) async {
          await beginOn(tester, addedLine42);

          await openAgainOn(tester, line42Rewritten);

          expect(
            (says: saidOn(tester, boxInCode), words: newNoteWords(tester)),
            (says: 'picker.dart 42 · outdated', words: words),
          );
        },
      );

      testWidgets(
        "when a third commit writes three lines over it, Ruddr is opened again, and the picker's text comes after its lines, "
        'then its box is in the code once the text is, under that line.',
        (tester) async {
          await beginOn(tester, addedLine42);

          await openAgainOn(tester, textsToCome(threeOverThePick));
          final before = boxInCode.evaluate().length;
          backend.tellReview(threeOverThePick);
          await settle(tester);

          expect(
            (
              before: before,
              under: standsRightUnder(tester, boxInCode, addedLine42),
            ),
            (before: 0, under: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 12 that its first commit took out, and Ruddr closed, "
    'when main takes two lines at its top, the branch is rebased on it, and Ruddr is opened again, '
    'then its box stands under the line taken out, 14 now.',
    (tester) async {
      await beginOn(tester, removedLine12);

      await openAgainOn(tester, rebasedOnTwoLines);

      expect(
        (
          under: standsRightUnder(tester, boxInCode, removedLine12),
          says: saidOn(tester, boxInCode),
        ),
        (under: true, says: 'picker.dart 14'),
      );
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 44, which no commit changed, and Ruddr closed, "
    'when a third commit writes three lines over it, and Ruddr is opened again, '
    'then its box stands under that line, 47 now.',
    (tester) async {
      await beginOn(tester, unchangedLine44);

      await openAgainOn(tester, threeOverThePick);

      expect(
        (
          under: standsRightUnder(tester, boxInCode, unchangedLine44),
          says: saidOn(tester, boxInCode),
        ),
        (under: true, says: 'picker.dart 47'),
      );
    },
  );

  testWidgets(
    "Given a note begun on the picker's line 42 before its text came, which then came, and Ruddr closed, "
    'when a third commit writes three lines over it, and Ruddr is opened again, '
    'then its box stands under that line, 45 now.',
    (tester) async {
      backend.tellReview(textsToCome(pickerAtSecond));
      await openRuddrOnReview(tester, backend, sends);
      await ctrlClick(tester, addedLine42);
      await writeInNewNote(tester, words);
      backend.tellReview(pickerAtSecond);
      await settle(tester);
      await tester.pump(const Duration(seconds: 1));
      await closeWindow(tester);

      await openAgainOn(tester, threeOverThePick);

      expect(
        (
          under: standsRightUnder(tester, boxInCode, addedLine42),
          says: saidOn(tester, boxInCode),
        ),
        (under: true, says: 'picker.dart 45'),
      );
    },
  );

  testWidgets(
    "Given a note that a version before this kept on the picker's line 42 by its number alone, and a third commit that wrote three lines over it, "
    'when Ruddr is opened, '
    'then its box opens on line 42, with your words.',
    (tester) async {
      backend.boxDrafts.write(
        DraftPlace.page(ReviewPage.id),
        BoxDraft(
          text: words,
          extra: jsonEncode({
            noteOn: {
              'file': ReviewPage.picker,
              'first': 42,
              'last': 42,
              'side': 'head',
              'at': ReviewPage.second,
            },
          }),
        ),
      );

      await openAgainOn(tester, threeOverThePick);

      expect(
        (says: saidOn(tester, boxInCode), words: newNoteWords(tester)),
        (says: 'picker.dart 42', words: words),
      );
    },
  );

  group(
    "Given a note begun on the picker's line 42 in History, on its second commit,",
    () {
      setUp(() {
        backend = ReviewPage.backend(
          review: pickerAtSecond,
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        );
      });

      Future<void> beginInHistory(WidgetTester tester) async {
        await openHistoryExpanded(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await tester.tap(historyFileRow(ReviewPage.picker));
        await letPageSettle(tester);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
        await tester.tap(historyLine(addedLine42));
        await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
        await letPageSettle(tester);
        await writeInNewNote(tester, words);
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets(
        'when Ruddr is closed, a third commit writes three lines over it, and Ruddr is opened again, '
        "then its box stands under that line in the review's code, 45 now.",
        (tester) async {
          await beginInHistory(tester);
          await closeWindow(tester);

          await openAgainOn(tester, threeOverThePick);

          expect(
            (
              under: standsRightUnder(tester, boxInCode, addedLine42),
              says: saidOn(tester, boxInCode),
            ),
            (under: true, says: 'picker.dart 45'),
          );
        },
      );

      testWidgets(
        'when a third commit writes three lines over it, and is let in, '
        'then its box stands under line 42 still, as that commit has it.',
        (tester) async {
          await beginInHistory(tester);

          backend.tellReview(threeOverThePick);
          await settle(tester);
          await tester.tap(commitWaits);
          await settle(tester);

          final box = inHistory(find.bySemanticsLabel(RegExp('^A new note')));
          expect(
            (
              under:
                  tester.getRect(historyLine(addedLine42)).bottom <=
                      tester.getRect(box).top &&
                  tester.getRect(box).bottom <=
                      tester.getRect(historyLine('    state = model;')).top,
              says: saidOn(tester, box),
            ),
            (under: true, says: 'picker.dart 42'),
          );
        },
      );
    },
  );
}
