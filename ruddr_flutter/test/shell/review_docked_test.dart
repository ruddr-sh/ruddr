import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;

import '../support/motion.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Docked beside the chat, at a panel's width, a review shows its code, its
// list folded into the list's button at the head's left, which shows it in
// the code's place and folds it again, as a pick or Escape does (A156;
// review.md, *Round 4*, rule 18: "Beside a chat, the list folds and its
// button stays"); each change of layout moves as motion.md says: the list
// and the code cross-fade, and a new note's box opens under its line
// inline, as given the window (A151), the code below gliding down.

/// The picker's test's row in the list, the picker's first line, its lines
/// 42 and 43, and its test's line.
Finder get testRow => inReviewList(find.text('picker_test.dart'));
const pickFirst = '  Widget build(BuildContext context, WidgetRef ref) {';
const line42 = '    if (model == state) return;';
const line43 = '    state = model;';
const testLine = "  test('Given a model picked, …', () {});";

/// The review's ‹, back to the chat it was opened from.
Finder get backToChat => inReview(
  find.byWidgetPredicate(
    (widget) =>
        widget is BackButtonGhost && widget.label == 'Back to Design pages',
  ),
);

/// A new note's box, inline in the review's code.
Finder get newNote => inReview(find.bySemanticsLabel(RegExp('^A new note')));

/// Clicks line 42 with Ctrl held, which starts a note on it, and pumps the
/// frame that starts what that moves.
Future<void> startNoteOn42(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text(line42)));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  readsSemantics();

  group('Given the review docked beside the chat,', () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    testWidgets('when it opens, '
        'then its code shows the picker, its first file, its list folded.', (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewDocked(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: codeLine(pickFirst).evaluate().length,
        ),
        (list: 0, code: 1),
      );
    });

    testWidgets('when it opens, '
        "then the list's button stands at its head's left, after its ‹.", (
      tester,
    ) async {
      await startWithReview(tester, backend);

      await openReviewDocked(tester);

      final back = tester.getRect(backToChat);
      final button = tester.getRect(listButton);
      expect(
        (
          after: back.right <= button.left,
          level: (button.center.dy - back.center.dy).abs() < 1,
          beforeName:
              button.right <=
              tester.getRect(inReview(find.text('picker'))).left,
        ),
        (after: true, level: true, beforeName: true),
      );
    });

    testWidgets("when the list's button is clicked, "
        "then the list takes the code's place.", (tester) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(listButton);
      await letPageSettle(tester);

      expect(
        (
          list: reviewList.evaluate().length,
          code: reviewCode.evaluate().length,
        ),
        (list: 1, code: 0),
      );
    });

    testWidgets("when the list's button is clicked, "
        'then midway the list is fading in over the code fading out.', (
      tester,
    ) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(listButton);
      await tester.pump();
      await tester.pump(midMotion);

      expect(opacityOf(tester, reviewList), inExclusiveRange(0, 1));
      expect(opacityOf(tester, reviewCode), inExclusiveRange(0, 1));
    });

    testWidgets("when the list's button is clicked, "
        "then within motion.md's limit the list stands alone.", (tester) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);

      await tester.tap(listButton);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          list: opacityOf(tester, reviewList),
          code: reviewCode.evaluate().length,
        ),
        (list: 1.0, code: 0),
      );
    });
  });

  testWidgets('Given the review docked beside the chat, and reduced motion, '
      "when the list's button is clicked, "
      'then the next frame shows the list alone, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await startWithReview(tester, ReviewPage.backend());
    await openReviewDocked(tester);

    await tester.tap(listButton);
    await tester.pump();
    await tester.pump();

    expect(
      (
        list: opacityOf(tester, reviewList),
        code: reviewCode.evaluate().length,
        moving: moving(tester),
      ),
      (list: 1.0, code: 0, moving: false),
    );
  });

  group(
    "Given the review docked beside the chat, its list shown with the list's button,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      Future<void> showList(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await tester.tap(listButton);
        await letPageSettle(tester);
      }

      testWidgets("when the picker's test is clicked, "
          "then the code shows the picker's test, the list folded.", (
        tester,
      ) async {
        await showList(tester);

        await tester.tap(testRow);
        await letPageSettle(tester);

        expect(
          (
            list: reviewList.evaluate().length,
            test: codeLine(testLine).evaluate().length,
          ),
          (list: 0, test: 1),
        );
      });

      testWidgets('when Escape is pressed, '
          "then the list folds, the picker's code back.", (tester) async {
        await showList(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            list: reviewList.evaluate().length,
            code: codeLine(pickFirst).evaluate().length,
          ),
          (list: 0, code: 1),
        );
      });

      testWidgets("when the list's button is clicked again, "
          "then the list folds, the picker's code back.", (tester) async {
        await showList(tester);

        await tester.tap(listButton);
        await letPageSettle(tester);

        expect(
          (
            list: reviewList.evaluate().length,
            code: codeLine(pickFirst).evaluate().length,
          ),
          (list: 0, code: 1),
        );
      });
    },
  );

  group("Given the review docked beside the chat, the picker's code open,", () {
    late FakeBackend backend;

    setUp(() => backend = ReviewPage.backend());

    Future<void> show(WidgetTester tester) async {
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
    }

    testWidgets(
      'when line 42 is clicked with Ctrl held, '
      "then midway line 43 is gliding down as a new note's box opens over it.",
      (tester) async {
        await show(tester);
        final before = tester.getTopLeft(codeLine(line43)).dy;

        await startNoteOn42(tester);
        await tester.pump(midMotion);
        final midway = tester.getTopLeft(codeLine(line43)).dy;
        await letPageSettle(tester);

        expect(
          midway,
          inExclusiveRange(before, tester.getTopLeft(codeLine(line43)).dy),
        );
      },
    );

    testWidgets(
      'when line 42 is clicked with Ctrl held, '
      "then within motion.md's limit a new note's box stands between line 42 and line 43.",
      (tester) async {
        await show(tester);

        await startNoteOn42(tester);
        await tester.pump(motionLimit);

        expect(
          (
            above:
                tester.getRect(codeLine(line42)).bottom <=
                tester.getRect(newNote).top,
            below:
                tester.getRect(newNote).bottom <=
                tester.getRect(codeLine(line43)).top,
          ),
          (above: true, below: true),
        );
      },
    );
  });

  testWidgets(
    "Given the review docked beside the chat, the picker's code open, and reduced motion, "
    'when line 42 is clicked with Ctrl held, '
    "then the next frame shows a new note's box under line 42, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, ReviewPage.backend());
      await openReviewDocked(tester);

      await startNoteOn42(tester);
      await tester.pump();

      expect(
        (
          under:
              tester.getRect(codeLine(line42)).bottom <=
              tester.getRect(newNote).top,
          moving: moving(tester),
        ),
        (under: true, moving: false),
      );
    },
  );
}
