import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/keys.dart';
import '../support/threads.dart' show iconNamed, restOn;

// Docked beside the chat, at a panel's width, a review shows its list
// alone, a pick opening its code there, ‹ or Escape going back to the list
// (A101; round 2's docked state); each change of layout moves as motion.md
// says: the list and the code cross-fade, and the margin slides in beside
// the code.

/// The picker's row in the list, its first line, and its line 42.
Finder get pickerRow => inReviewList(find.text('picker.dart'));
const pickFirst = '  Widget build(BuildContext context, WidgetRef ref) {';
const line42 = '    if (model == state) return;';

/// The code's ‹, back to the list.
Finder get backToList => inReview(
  find.byWidgetPredicate(
    (widget) => widget is BackButtonGhost && widget.label == 'Back to the list',
  ),
);

/// The review's margin, beside its code.
Finder get reviewMargin =>
    inReview(find.bySemanticsLabel(RegExp("^The page's margin")));

/// Clicks line 42 with Ctrl held, which starts a note on it, and pumps the
/// frame that starts what that moves.
Future<void> startNoteOn42(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text(line42)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  group('Given the review docked beside the chat, nothing picked,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when it opens, '
        'then its list stands alone, with no code.', (tester) async {
      await startWithReview(tester, backend);

      await openReviewDocked(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: reviewCode.evaluate().length,
        ),
        (list: 1, code: 0),
      );
    });

    testWidgets('when the picker is clicked, '
        'then its code takes the list’s place, with ‹ back to it.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(pickerRow);
      await letPageSettle(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: codeLine(pickFirst).evaluate().length,
          back: backToList.evaluate().length,
        ),
        (list: 0, code: 1, back: 1),
      );
    });

    testWidgets(
      "when the picker is clicked, a note started on line 42, and the pointer rests on the pill's ✓, "
      'then its tip says Mark and go to the next, naming Space.',
      (tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await tester.tap(pickerRow);
        await letPageSettle(tester);
        // The margin beside the code leaves the pill too narrow for words.
        await startNoteOn42(tester);
        await letPageSettle(tester);
        final mark = inReview(iconNamed('Mark and go to the next'));

        await restOn(tester, mark);

        expect(
          tipSays(mark, 'Mark and go to the next', keys: 'Space'),
          findsOneWidget,
        );
      },
    );

    testWidgets('when the picker is clicked, '
        'then midway its code is fading in over the list fading out.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(pickerRow);
      await tester.pump();
      await tester.pump(midMotion);

      expect(opacityOf(tester, reviewList), inExclusiveRange(0, 1));
      expect(opacityOf(tester, reviewCode), inExclusiveRange(0, 1));
    });

    testWidgets('when the picker is clicked, '
        "then within motion.md's limit the code stands alone.", (tester) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(pickerRow);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          list: reviewList.evaluate().length,
          code: opacityOf(tester, reviewCode),
        ),
        (list: 0, code: 1.0),
      );
    });
  });

  testWidgets(
    'Given the review docked beside the chat, nothing picked, and reduced motion, '
    'when the picker is clicked, '
    'then the next frame shows its code alone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);

      await tester.tap(pickerRow);
      await tester.pump();
      await tester.pump();

      expect(
        (
          list: reviewList.evaluate().length,
          code: opacityOf(tester, reviewCode),
          moving: moving(tester),
        ),
        (list: 0, code: 1.0, moving: false),
      );
    },
  );

  group("Given the review docked beside the chat, the picker's code open,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    Future<void> show(WidgetTester tester) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      await tester.tap(pickerRow);
      await letPageSettle(tester);
    }

    testWidgets('when ‹ is clicked, '
        'then the list comes back, the code gone.', (tester) async {
      await show(tester);

      await tester.tap(backToList);
      await letPageSettle(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: reviewCode.evaluate().length,
        ),
        (list: 1, code: 0),
      );
    });

    testWidgets('when Escape is pressed, '
        'then the list comes back, the code gone.', (tester) async {
      await show(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: reviewCode.evaluate().length,
        ),
        (list: 1, code: 0),
      );
    });

    testWidgets('when line 42 is clicked with Ctrl held, '
        'then midway the margin is sliding in from the panel’s end.', (
      tester,
    ) async {
      await show(tester);
      final panel = tester.getRect(theReview);

      await startNoteOn42(tester);
      await tester.pump(midMotion);
      final midway = tester.getRect(reviewMargin).left;
      await letPageSettle(tester);

      expect(
        midway,
        inExclusiveRange(tester.getRect(reviewMargin).left, panel.right),
      );
    });

    testWidgets(
      'when line 42 is clicked with Ctrl held, '
      "then within motion.md's limit the margin stands where it comes to rest, at the panel’s end.",
      (tester) async {
        await show(tester);
        final panel = tester.getRect(theReview);

        await startNoteOn42(tester);
        await tester.pump(motionLimit);

        expect(
          tester.getRect(reviewMargin).right,
          moreOrLessEquals(panel.right),
        );
      },
    );
  });

  testWidgets(
    "Given the review docked beside the chat, the picker's code open, and reduced motion, "
    'when line 42 is clicked with Ctrl held, '
    'then the next frame shows the margin at the panel’s end, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);
      await tester.tap(pickerRow);
      await letPageSettle(tester);
      final panel = tester.getRect(theReview);

      await startNoteOn42(tester);
      await tester.pump();

      expect(tester.getRect(reviewMargin).right, moreOrLessEquals(panel.right));
      expect(moving(tester), isFalse);
    },
  );
}
