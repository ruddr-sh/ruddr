import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../phone/review_folders_test.dart' show showDesignPagesOnPhone;
import '../phone/review_itself_test.dart' show phoneNote;
import '../support/captures.dart';
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'review_folders_test.dart' show inWorkLine;
import 'review_on_github_test.dart' show measuredWork;

// Captures of a review whose last commit isn't on GitHub yet (S793;
// review.md, *Commits as they land*): a local branch's, its bar, its list
// on Commits and History; and a chat's work's, its folder's head.

/// The review of picker's two commits, the second not on GitHub.
FakeBackend _pickerLacking() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    commits: [ReviewPage.firstCommit, ReviewPage.secondCommit],
    state: ReviewPage.stateOf(notOnGitHub: {ReviewPage.second}),
  ),
  commitDiffs: [ReviewPage.secondDiff],
);

/// Design pages' work of two commits, the last not on GitHub.
FakeBackend _workLacking() => FoldersReview.backend(
  review: measuredWork(
    notOnGitHub: {'${FoldersReview.worktree}@${FoldersReview.tested}'},
  ),
);

void main() {
  testWidgets(
    "Given the review of picker's two commits given the window, the second not on GitHub yet, on History in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openHistoryExpanded(tester, _pickerLacking());

      final size = await captureWindow(tester, 'review-on-github.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review of picker's two commits given the window, the second not on GitHub yet, on History in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openHistoryExpanded(tester, _pickerLacking());

      final size = await captureWindow(tester, 'review-on-github.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' work of two commits given the window, the last not on GitHub yet, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, _workLacking());
      await openPageExpanded(tester, id: FoldersReview.id);

      final size = await captureWindow(tester, 'review-on-github-work.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review of picker's two commits on the phone, the second not on GitHub yet, on History in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openHistoryOnPhone(tester, _pickerLacking());

      final size = await captureWindow(tester, 'review-on-github-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given the review of picker's two commits on the phone, the second not on GitHub yet, a note being written and a third commit waiting, in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final backend = _pickerLacking();
      await openReviewOnPhone(tester, backend);
      await tester.tap(phoneNote);
      await letPageSettle(tester);
      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      final size = await captureWindow(
        tester,
        'review-on-github-waits-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages' work of two commits on the phone, the last not on GitHub yet, its list in the dark theme, "
    'when the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDesignPagesOnPhone(tester, _workLacking());
      await tester.tap(inWorkLine(find.text('Its work')));
      await letPageSettle(tester);

      final size = await captureWindow(
        tester,
        'review-on-github-work-phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
