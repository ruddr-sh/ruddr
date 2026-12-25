import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, Review, ReviewFile;
import 'package:ruddr_flutter/src/shell/review_state.dart' show ReviewNoteBox;

import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_card_test.dart' show boxInCode;
import 'review_notes_test.dart' show ctrlClick, standsBetween;
import 'review_outdated_test.dart' show line42;

// A new note's box on lines, once a commit comes in with it open (A513;
// review.md, *The thread you're in holds still*): it stands on its lines
// where they are now, as the app reads them in their file's two texts, the
// server placing a note only once it's sent.

/// The picker, its pick's change from line [first], its text at the head
/// under [blob].
ReviewFile _pickerFrom(int first, {required String blob}) => ReviewFile(
  path: ReviewPage.picker,
  newBlob: blob,
  changes: [
    ReviewPage.pickChange,
    ReviewPage.pushedDown(
      ReviewPage.keepChange,
      first - ReviewPage.keepChange.newStart,
    ),
  ],
);

/// The review at its second commit, and at a third which writes three lines
/// over the picker's pick, each with the picker's text at its head.
Review get _atSecond => ReviewPage.reviewOf(
  files: [_pickerFrom(41, blob: 'at-second')],
).withTexts({'at-second': ReviewPage.pickerAtHead.join('\n')});
Review get _threeOverThePick =>
    ReviewPage.atThird(files: [_pickerFrom(44, blob: 'at-third')]).withTexts({
      'at-third': [
        ...ReviewPage.pickerAtHead.take(40),
        '  /// Picks a model, and keeps it,',
        '  /// unless it is the one',
        '  /// picked already.',
        ...ReviewPage.pickerAtHead.skip(40),
      ].join('\n'),
    });

/// A new note's box on lines [first] to [last] of a file reading [text].
ReviewNoteBox _boxOn(int first, int last, {required List<String> text}) =>
    ReviewNoteBox(
      lines: (
        file: 'berths.dart',
        first: first,
        last: last,
        side: CodeSide.head,
      ),
      at: ReviewPage.second,
      text: text,
    );

void main() {
  readsSemantics();

  test(
    'Given a new note on the lines two and three of one, two, three and four, '
    'when a commit writes zero over one, and half between two and three, '
    'then its lines are 3 to 5, two to three.',
    () {
      final box = _boxOn(2, 3, text: ['one', 'two', 'three', 'four']);

      final lines = box.linesIn([
        'zero',
        'one',
        'two',
        'half',
        'three',
        'four',
      ]);

      expect((lines!.first, lines.last), (3, 5));
    },
  );

  test('Given a new note on the line two of one, two and three, '
      'when a commit rewrites it as deux and deux and a half, '
      'then its line is 3, the last of what stands in its place.', () {
    final box = _boxOn(2, 2, text: ['one', 'two', 'three']);

    final lines = box.linesIn(['one', 'deux', 'deux and a half', 'three']);

    expect((lines!.first, lines.last), (3, 3));
  });

  test('Given a new note on the line two of one, two and three, '
      'when a commit takes it out, '
      'then its line is 1, the one over where it stood.', () {
    final box = _boxOn(2, 2, text: ['one', 'two', 'three']);

    final lines = box.linesIn(['one', 'three']);

    expect((lines!.first, lines.last), (1, 1));
  });

  test('Given a new note on the lines two and three of one, two and three, '
      'when a commit takes out three alone, '
      'then its line is 2, two.', () {
    final box = _boxOn(2, 3, text: ['one', 'two', 'three']);

    final lines = box.linesIn(['one', 'two']);

    expect((lines!.first, lines.last), (2, 2));
  });

  testWidgets(
    "Given the review given the window, line 42 clicked with Ctrl held, Why here? typed in the new note's box, and an agent's third commit, which writes three lines over it, waiting, "
    'when A commit waits is clicked, '
    'then its box stands under the same line, 45 now, with your words, no commit waiting.',
    (tester) async {
      final backend = ReviewPage.backend(review: _atSecond);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      await tester.enterText(
        inReview(find.descendant(of: boxInCode, matching: _field)),
        'Why here?',
      );
      backend.tellReview(_threeOverThePick);
      await settle(tester);

      await tester.tap(commitWaits);
      await settle(tester);

      expect(
        (
          under: standsBetween(
            tester,
            boxInCode,
            above: line42,
            below: '    state = model;',
          ),
          on45: find
              .descendant(
                of: boxInCode,
                matching: find.text('On “picker.dart 45”'),
              )
              .evaluate()
              .length,
          words: find
              .descendant(of: boxInCode, matching: find.text('Why here?'))
              .evaluate()
              .length,
          waits: commitWaits.evaluate().length,
        ),
        (under: true, on45: 1, words: 1, waits: 0),
      );
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, line 42 clicked with Ctrl held, and Why here? typed in the new note's box, "
    "when the list is shown over it, an agent's third commit writes three lines over its line, and the list is folded again, "
    'then its box stands under the same line with your words, no commit waiting.',
    (tester) async {
      final backend = ReviewPage.backend(review: _atSecond);
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await ctrlClick(tester, line42);
      await tester.enterText(
        inReview(find.descendant(of: boxInCode, matching: _field)),
        'Why here?',
      );

      await showReviewList(tester);
      backend.tellReview(_threeOverThePick);
      await settle(tester);
      await tester.tap(listButton);
      await settle(tester);

      expect(
        (
          under: standsBetween(
            tester,
            boxInCode,
            above: line42,
            below: '    state = model;',
          ),
          words: find
              .descendant(of: boxInCode, matching: find.text('Why here?'))
              .evaluate()
              .length,
          waits: commitWaits.evaluate().length,
        ),
        (under: true, words: 1, waits: 0),
      );
    },
  );

  testWidgets(
    "Given the review given the window, line 42 clicked with Ctrl held, and an agent's third commit, which writes three lines over it, let in with its box open, "
    'when Why here? is sent from its box, '
    'then the server keeps the note on line 42 at the second commit, as you wrote it.',
    (tester) async {
      final backend = ReviewPage.backend(review: _atSecond);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await ctrlClick(tester, line42);
      backend.tellReview(_threeOverThePick);
      await settle(tester);
      await tester.tap(commitWaits);
      await settle(tester);

      await tester.enterText(
        inReview(find.descendant(of: boxInCode, matching: _field)),
        'Why here?',
      );
      await tester.pump();
      await tester.tap(
        find.descendant(of: boxInCode, matching: find.text('Add note')),
      );
      await letPageSettle(tester);

      expect(
        [
          for (final (_, entry) in backend.pageNotes)
            (entry.path, entry.address, entry.words),
        ],
        [('${ReviewPage.picker}:42', ReviewPage.second, 'Why here?')],
      );
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, line 42 clicked with Ctrl held, Why here? typed in the new note's box, and an agent's third commit, which takes its file out of the review, let in from A commit waits, "
    'when a force-push takes the branch back to its second commit, '
    'then it comes in at once, and the box stands on its line again with your words.',
    (tester) async {
      final backend = ReviewPage.backend(review: _atSecond);
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await ctrlClick(tester, line42);
      await tester.enterText(
        inReview(find.descendant(of: boxInCode, matching: _field)),
        'Why here?',
      );
      backend.tellReview(ReviewPage.atThird(files: [ReviewPage.helpersFile]));
      await settle(tester);
      await tester.tap(commitWaits);
      await settle(tester);
      final undrawn = boxInCode.evaluate().length;

      backend.tellReview(_atSecond);
      await settle(tester);

      expect(
        (
          boxes: (undrawn, boxInCode.evaluate().length),
          under: standsBetween(
            tester,
            boxInCode,
            above: line42,
            below: '    state = model;',
          ),
          words: find
              .descendant(of: boxInCode, matching: find.text('Why here?'))
              .evaluate()
              .length,
          waits: commitWaits.evaluate().length,
        ),
        (boxes: (0, 1), under: true, words: 1, waits: 0),
      );
    },
  );
}

/// The new note's own field.
Finder get _field => find.byType(EditableText);
