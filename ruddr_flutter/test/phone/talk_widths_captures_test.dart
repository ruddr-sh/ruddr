import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'tablet_test.dart' show tablet;

// Captures of a PR's Conversation on a phone turned sideways and on a tablet
// (L724).

void main() {
  testWidgets("Given PR #212's review on a phone turned sideways, "
      'when its Conversation is captured, in the light theme, '
      'then the capture is the size of that phone.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await openReviewOnPhone(tester, PullReview.backend(), size: phoneSideways);
    await openConversation(tester);

    final size = await captureWindow(tester, 'talk-widths.915.light');

    expect(size, phoneSideways);
  });

  testWidgets("Given PR #212's review on a tablet, "
      'when its Conversation is captured, in the dark theme, '
      'then the capture is the size of that tablet.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await openReviewOnPhone(tester, PullReview.backend(), size: tablet);
    await openConversation(tester);

    final size = await captureWindow(tester, 'talk-widths.1280.dark');

    expect(size, tablet);
  });
}
