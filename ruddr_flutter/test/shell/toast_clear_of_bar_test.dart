import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/review_arrival.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/captures.dart' show desktopDrawing;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart' show PullReview;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/review_steps.dart' show packagesWait;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'draft_deleted_test.dart' show replyDrafted;
import 'review_github_comment_test.dart' show inPending;
import 'review_github_threads_test.dart' show gitHubCard, openGitHubThread;
import 'review_language_test.dart' show line42;
import 'review_popups_test.dart' show pickerBackend;

// A toast at the window's foot never stands on a review's bar, nor against it:
// beside it where there's room for both, else over it (A744).

/// Clicks model on line 42 of the picker, its review given a window of [size],
/// its packages waiting for your word, for its definition: a toast says so.
Future<void> _askInAWindowOf(WidgetTester tester, Size size) async {
  await startWithReview(
    tester,
    pickerBackend()..tellReviewArrival(
      ReviewPage.id,
      const ReviewArrival(coming: packagesWait),
    ),
    size: size,
  );
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('picker.dart')));
  await letPageSettle(tester);
  await ctrlClickWord(tester, line42, 'model');
}

/// Where the toast that shows stands, and the review's bar.
({Rect toast, Rect bar}) _stand(WidgetTester tester) => (
  toast: tester.getRect(find.byType(ToastFrame)),
  bar: tester.getRect(reviewPill),
);

void main() {
  readsSemantics();

  testWidgets(
    "Given a review whose packages wait for your word, in a window 1280 wide, where a toast has no room beside the review's bar, "
    "when a name's definition is asked by a click, "
    'then the toast stands over the bar, clear of it (A744).',
    (tester) async {
      await _askInAWindowOf(tester, desktopDrawing);

      final (:toast, :bar) = _stand(tester);
      expect(bar.top - toast.bottom, greaterThanOrEqualTo(ToastAtFoot.clear));
    },
  );

  testWidgets(
    "Given a review whose packages wait for your word, in a window 1920 wide, where a toast has room beside the review's bar, "
    "when a name's definition is asked by a click, "
    'then the toast stands beside the bar, clear of it (A744).',
    (tester) async {
      await _askInAWindowOf(tester, const Size(1920, 1000));

      final (:toast, :bar) = _stand(tester);
      expect(
        (
          clear: toast.left - bar.right >= ToastAtFoot.clear,
          atItsFoot: toast.bottom > bar.top,
        ),
        (clear: true, atItsFoot: true),
      );
    },
  );

  testWidgets(
    "Given a review in a window 1280 wide, a reply for GitHub waiting in tvaldez's thread, opened, "
    'when its Delete is clicked, '
    'then the toast with its Undo stands over the bar, clear of it (A744).',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(thread: replyDrafted('It keeps nothing.')),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      await tester.tap(inPending(gitHubCard, find.bySemanticsLabel('Delete')));
      await letPageSettle(tester);

      final (:toast, :bar) = _stand(tester);
      expect(bar.top - toast.bottom, greaterThanOrEqualTo(ToastAtFoot.clear));
    },
  );
}
