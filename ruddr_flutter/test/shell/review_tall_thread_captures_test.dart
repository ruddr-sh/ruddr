import 'package:flutter/services.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/captures.dart';
import '../support/code_read.dart';
import '../support/motion.dart' show settle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'box_left_where_it_is_test.dart' show beginReply;
import 'review_tall_thread_test.dart' show card;
import 'review_threads_stand_test.dart'
    show takeCodeToCardFoot, takeCodeToStart;

// Captures of a thread taller than the code's view under a review's lines
// (A708): your note, its agent's long answer, your question and a comment
// drafted for GitHub, at its top, halfway, its head in sight, and at its foot,
// in both themes; and nine lines you write in its box, under that draft, the
// box as tall as they are, in the dark.

/// Its agent's answer, in as many paragraphs as fill the code's view.
final answer = PageEntry(
  kind: PageEntryKind.reply,
  at: DateTime(2026, 11, 23, 11, 1),
  id: 'n2',
  note: 'n1',
  words: [
    'Yes, this keeps the model you pick, and the second pick of the same one '
        'changes nothing.',
    'I tried it both ways. With the return first, picking the model you have '
        'closes the picker and writes no row. With it after, each pick wrote '
        'one, and the list of models came back in another order.',
    'The order is read from `modelsProvider`, which sorts by when each was '
        'last picked. So a pick that changes nothing still moved its model to '
        'the top.',
    "What I'd do: return before keeping it, and test that the list stands in "
        'its order. The test goes in `picker_test.dart`, beside the one that '
        'picks another.',
    'The phone has the same picker, so it takes the same line. Its sheet closes '
        'on a pick either way.',
    "Nothing else calls `keep`. The rail's menu goes through the picker too, "
        'and the settings write their own default.',
    'I left the lines as they are until you say.',
  ].join('\n\n'),
);

/// What you write in its box, in nine lines.
final nineLines = [
  'Two things before you go on:',
  '',
  '1. Keep the return where it is, and say why in a comment over it.',
  '2. The test should pick the same model twice, then read the list.',
  '',
  'The order is what I care about here:',
  '- the one you picked last stands first',
  '- a pick that changes nothing moves nothing',
  'Post the comment once both are in.',
].join('\n');

void main() {
  readsSemantics();

  /// Opens the PR's review on the picker in [theme], your note's thread in it.
  Future<void> open(WidgetTester tester, Brightness theme) async {
    setSystemBrightness(tester, theme);
    await startWithReview(
      tester,
      PullReview.backend(
        thread: [
          ReviewPage.note,
          answer,
          ReviewPage.write,
          PullReview.lineDrafted,
        ],
      ),
    );
    await openReviewOnFile(tester, 'picker.dart');
    await settle(tester);
  }

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the light theme, the code at its card's start, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.light);
      await takeCodeToStart(tester, card);

      final size = await captureWindow(tester, 'review-tall-thread.top.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the light theme, the code halfway through its card, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.light);
      await scrollPast(
        tester,
        reviewCode,
        card,
        left: tester.getSize(card).height * .7,
      );

      final size = await captureWindow(
        tester,
        'review-tall-thread.halfway.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the light theme, the code at its card's foot, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.light);
      await takeCodeToCardFoot(tester, card);

      final size = await captureWindow(tester, 'review-tall-thread.foot.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the dark theme, the code at its card's start, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.dark);
      await takeCodeToStart(tester, card);

      final size = await captureWindow(tester, 'review-tall-thread.top.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the dark theme, the code halfway through its card, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.dark);
      await scrollPast(
        tester,
        reviewCode,
        card,
        left: tester.getSize(card).height * .7,
      );

      final size = await captureWindow(
        tester,
        'review-tall-thread.halfway.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the dark theme, the code at its card's foot, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.dark);
      await takeCodeToCardFoot(tester, card);

      final size = await captureWindow(tester, 'review-tall-thread.foot.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a thread taller than the code's view in a review given the window, in the dark theme, nine lines written in its box under its draft, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await open(tester, Brightness.dark);
      await takeCodeToCardFoot(tester, card);
      await beginReply(tester, card, nineLines);

      final size = await captureWindow(tester, 'review-tall-thread.box.dark');

      expect(size, desktopDrawing);
    },
  );
}
