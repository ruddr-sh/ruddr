import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the review beside round 2's states (A101): its chain state,
// given the window, a file in place of a chain; its note state, a new note
// written on lines while another waits to be sent; and its docked state,
// beside the chat and its lines.

/// The review as the chain state draws it: the picker's first change
/// reviewed, the second commit since your review, your note on lines 42 to
/// 43 answered by its agent.
FakeBackend chainBackend() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    state: ReviewPage.stateOf(
      marked: {'c1'},
      seenHead: ReviewPage.first,
      since: [ReviewPage.second],
      pickerGroup: ReviewGroup.waitingOnYou,
    ),
  ),
  view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.reply]),
);

/// The review given the window, its chain state.
Future<void> showChain(WidgetTester tester) async {
  await startWithReview(tester, chainBackend());
  await openReviewExpanded(tester);
}

/// The review given the window, a new note on line 44 being written while
/// your note on lines 42 to 43 waits to be sent.
Future<void> showNote(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
  );
  await openReviewExpanded(tester);
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(inReviewCode(find.text('    _keep(model);')));
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await letPageSettle(tester);
}

/// The review docked beside Design pages' chat, its card, a commit's line
/// and your note's line in it.
Future<void> showDocked(WidgetTester tester) async {
  await startWithReview(
    tester,
    ReviewPage.backend(
      view: ReviewPage.viewOf([ReviewPage.note]),
      lines: [ReviewPage.noteLine, ReviewPage.commitLine],
    ),
  );
  await openReviewDocked(tester);
}

void main() {
  testWidgets(
    'Given the review given the window as the chain state draws it, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showChain(tester);

      final size = await captureWindow(tester, 'review-chain.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window as the chain state draws it, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showChain(tester);

      final size = await captureWindow(tester, 'review-chain.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new note being written on the review given the window, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNote(tester);

      final size = await captureWindow(tester, 'review-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a new note being written on the review given the window, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNote(tester);

      final size = await captureWindow(tester, 'review-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside the chat and its lines, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDocked(tester);

      final size = await captureWindow(tester, 'review-docked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review docked beside the chat and its lines, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDocked(tester);

      final size = await captureWindow(tester, 'review-docked.dark');

      expect(size, desktopDrawing);
    },
  );
}
