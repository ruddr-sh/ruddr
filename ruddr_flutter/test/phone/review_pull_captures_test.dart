import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_pull_test.dart' show postAtFoot;

// Captures of a PR's review on the phone (A190), for the coordinator to
// hold to round 2's pcontents and `.psheet`: its list, Conversation first
// and Post review at its foot, and Post's sheet.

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
    "Given PR #212's review on the phone, its list with Post review at its foot, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, drafted());

      final size = await captureWindow(tester, 'review-pull-phone-list.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, Post's sheet open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, drafted());
      await tester.tap(postAtFoot);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-pull-phone-post.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, Post's sheet open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, drafted());
      await tester.tap(postAtFoot);
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'review-pull-phone-post.dark');

      expect(size, phoneDrawing);
    },
  );
}
