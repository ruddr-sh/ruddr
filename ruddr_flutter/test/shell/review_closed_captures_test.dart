import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageEntry;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;

import '../support/captures.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_closed_test.dart' show keysIn;

// Captures of a closed review (A218; review/p7 A), for the coordinator to
// check Reopen's place and the kept lines on: PR #212's review, closed as
// the PR merged, keeping your note on the picker's lines 42 to 43 and its
// agent's reply, given the window on the desktop, light and dark, docked
// beside its chat, light, and on its list on the phone, light and dark.

/// PR #212's review, closed as [how] says, as the server reads a closed
/// one, its threads alone, of [kept], then its close.
FakeBackend _closed(ReviewClose how, List<PageEntry> kept) =>
    ReviewPage.backend(
      review: PullReview.closedReview(),
      view: ReviewPage.viewOf([...kept, PullReview.closeAs(how)]),
    );

void main() {
  testWidgets(
    "Given PR #212's review closed as the PR merged, keeping your note on the picker's lines 42 to 43 and its reply, in the light theme, "
    'when it opens given the window and the window is captured, '
    'then the capture holds its list on Threads alone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        _closed(ReviewClose.merged, [ReviewPage.note, ReviewPage.reply]),
      );
      await openReviewExpanded(tester);

      await captureWindow(tester, 'review-closed.light');

      expect(keysIn(tester), ['Threads']);
    },
  );

  testWidgets(
    "Given PR #212's review closed as the PR merged, keeping your note on the picker's lines 42 to 43 and its reply, in the light theme, "
    'when it opens docked beside its chat and the window is captured, '
    'then the capture holds its list on Threads alone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(
        tester,
        _closed(ReviewClose.merged, [ReviewPage.note, ReviewPage.reply]),
      );
      await openReviewDocked(tester);

      await captureWindow(tester, 'review-closed.docked.light');

      expect(keysIn(tester), ['Threads']);
    },
  );

  testWidgets(
    "Given PR #212's review closed as the PR merged, keeping your note on the picker's lines 42 to 43 and its reply, in the dark theme, "
    'when it opens given the window and the window is captured, '
    'then the capture holds its list on Threads alone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(
        tester,
        _closed(ReviewClose.merged, [ReviewPage.note, ReviewPage.reply]),
      );
      await openReviewExpanded(tester);

      await captureWindow(tester, 'review-closed.dark');

      expect(keysIn(tester), ['Threads']);
    },
  );

  testWidgets(
    "Given PR #212's review closed as the PR merged, keeping your note on the picker's lines 42 to 43 and its reply, on the phone, in the light theme, "
    'when Open review is tapped and the window is captured, '
    'then the capture holds its list on Threads alone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(
        tester,
        _closed(ReviewClose.merged, [ReviewPage.note, ReviewPage.reply]),
      );

      await captureWindow(tester, 'review-closed.phone.light');

      expect(keysIn(tester), ['Threads']);
    },
  );

  testWidgets(
    "Given PR #212's review closed as the PR merged, keeping your note on the picker's lines 42 to 43 and its reply, on the phone, in the dark theme, "
    'when Open review is tapped and the window is captured, '
    'then the capture holds its list on Threads alone.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(
        tester,
        _closed(ReviewClose.merged, [ReviewPage.note, ReviewPage.reply]),
      );

      await captureWindow(tester, 'review-closed.phone.dark');

      expect(keysIn(tester), ['Threads']);
    },
  );
}
