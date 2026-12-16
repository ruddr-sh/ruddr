import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import 'team_review_test.dart' show openTeamReview;

// Captures of a team's review narrowed to a unit beside page 72's #unit-c
// (A297): S128's chip over the keys, its threads under Threads, its patch
// in the code.

/// Sync v2's team's review given the window, S128's row clicked, then its
/// list on Threads, the reviewer's findings on A110's and S128's first
/// lines.
Future<void> showScoped(WidgetTester tester) async {
  await openTeamReview(
    tester,
    TeamReview.backend(review: TwoUnits.review(), view: TwoUnits.findings()),
  );
  await tester.tap(
    inReviewList(find.text("S128 The server's timing tests hold")),
  );
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('Threads')));
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given Sync v2's team's review given the window, narrowed to S128 from its row, its list on Threads, as page 72's #unit-c draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showScoped(tester);

      final size = await captureWindow(tester, 'review-unit-scope.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Sync v2's team's review given the window, narrowed to S128 from its row, its list on Threads, as page 72's #unit-c draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showScoped(tester);

      final size = await captureWindow(tester, 'review-unit-scope.dark');

      expect(size, desktopDrawing);
    },
  );
}
