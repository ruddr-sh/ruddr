import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pull_answers.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of answers on a PR's lines in its Conversation (A749), for the
// coordinator to hold to design page 148's B. The phone's are in
// test/phone/review_answers_captures_test.dart.

void main() {
  testWidgets(
    "Given PR #212's Conversation given the window, your three comments answered by mira-k, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, answeredPull());
      await openReviewExpanded(tester);
      await openConversation(tester);

      final size = await captureWindow(tester, 'review-answers.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's Conversation given the window, your three comments answered by mira-k, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, answeredPull());
      await openReviewExpanded(tester);
      await openConversation(tester);

      final size = await captureWindow(tester, 'review-answers.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's Conversation given the window, your answer to tvaldez's comment, and their approval that answers you, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, approvedAfterYourAnswer());
      await openReviewExpanded(tester);
      await openConversation(tester);

      final size = await captureWindow(tester, 'review-answers.yours.light');

      expect(size, desktopDrawing);
    },
  );
}
