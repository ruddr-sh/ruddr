import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of a PR's review (A190), for the coordinator to hold to round
// 4's `.cnv` and round 2's `.psheet`: PR #212 given the window, Conversation
// in the code's place with your review at its foot, and Post's sheet over
// it. The phone's are in test/phone/review_pull_captures_test.dart.

/// PR #212's review with your summary and a comment on lines 42 to 43
/// drafted, and Post's sheet holding two comments and a reply.
FakeBackend drafted() => PullReview.backend(
  thread: [
    ReviewPage.note,
    PullReview.summaryAsked,
    PullReview.summaryDrafted,
    PullReview.lineDrafted,
  ],
  sheet: PullReview.sheetOf(),
);

void main() {
  testWidgets(
    "Given PR #212's review given the window, Conversation in the code's place, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, drafted());
      await openReviewExpanded(tester);
      await openConversation(tester);

      final size = await captureWindow(
        tester,
        'review-pull-conversation.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, Conversation in the code's place, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, drafted());
      await openReviewExpanded(tester);
      await openConversation(tester);

      final size = await captureWindow(tester, 'review-pull-conversation.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, Post's sheet open over it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, drafted());
      await openReviewExpanded(tester);
      await openPostSheet(tester);

      final size = await captureWindow(tester, 'review-pull-post.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review given the window, Post's sheet open over it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, drafted());
      await openReviewExpanded(tester);
      await openPostSheet(tester);

      final size = await captureWindow(tester, 'review-pull-post.dark');

      expect(size, desktopDrawing);
    },
  );
}
