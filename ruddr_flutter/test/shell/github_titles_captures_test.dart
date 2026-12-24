import 'package:flutter/services.dart' show Brightness;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/captures.dart';
import '../support/github_titles.dart';
import '../support/pull_requests.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';

// Captures of the code in a PR's title (L587), for the coordinator: harbor's
// lane, one title cut in its code, and the bar of PR #212's review.

/// harbor's lane, a code span in three of its titles, one cut short.
FakeBackend _lane() => HarborPulls.backend([
  pullTitled(5602, 'fix(client): Accept `BerthUri` in every reader'),
  pullTitled(5603, 'refactor(cli): Drop the hardcoded dock id from relations'),
  pullTitled(5604, '`tide` reads the same in the CLI and the server'),
  pullTitled(
    5605,
    'feat: Generate every table of the harbor and of its docks from '
    '`harbor_with_its_berths_and_their_tide_tables.yaml` at once',
  ),
]);

/// PR #212's review, a code span in its title.
FakeBackend _review() => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    source: ReviewSource.pr,
    url: PullReview.url,
    title: 'feat(picker): Pick a `Model` from the list',
  ),
);

void main() {
  testWidgets(
    "Given harbor's PRs, code in three of their titles, in the light theme, "
    'when its lane shows and the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnHarbor(tester, _lane());

      final size = await captureWindow(tester, 'github-titles-lane.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given harbor's PRs, code in three of their titles, in the dark theme, "
    'when its lane shows and the window is captured, '
    "then the capture is the size of a desktop drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnHarbor(tester, _lane());

      final size = await captureWindow(tester, 'github-titles-lane.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given PR #212's review, code in its title, in the light theme, "
      'when it opens given the window and the window is captured, '
      "then the capture is the size of a desktop drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await startWithReview(tester, _review());
    await openReviewExpanded(tester);

    final size = await captureWindow(tester, 'github-titles-review.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given PR #212's review, code in its title, in the dark theme, "
      'when it opens given the window and the window is captured, '
      "then the capture is the size of a desktop drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await startWithReview(tester, _review());
    await openReviewExpanded(tester);

    final size = await captureWindow(tester, 'github-titles-review.dark');

    expect(size, desktopDrawing);
  });
}
