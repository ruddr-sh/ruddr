import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/pull_answers.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// A capture of answers on a PR's lines in its Conversation on the phone
// (A749), for the coordinator to hold to design page 148's B.

void main() {
  testWidgets(
    "Given PR #212's Conversation on the phone, your three comments answered by mira-k, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, answeredPull());
      await openConversation(tester);

      final size = await captureWindow(tester, 'review-answers-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's Conversation on the phone, your answer to tvaldez's comment, and their approval that answers you, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, approvedAfterYourAnswer());
      await openConversation(tester);

      final size = await captureWindow(
        tester,
        'review-answers-phone.yours.light',
      );

      expect(size, phoneDrawing);
    },
  );
}
