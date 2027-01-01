import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/thread.dart' show PageLine;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;

import '../shell/projects_rail_test.dart' show projectView;
import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart' show startWithReview;
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show dotsOn, openCode, openReviewed;

// Captures of a closed review (A202; review.md, *A PR's review closes with
// its PR*), for the coordinator to hold to round 4's Work list
// (`design/review/round4.html`): Design pages' review of PR #212 under
// Reviewed, marked merged, its agent's answer to your note waiting with the
// dot, beside app-implementer-2's work, on the desktop in both themes and
// on the phone; and the line its close gave Design pages' chat.

/// kestrel's work: app-implementer-2's, reviewed, and Design pages' review
/// of PR #212, Pick a model from the list, closed as the PR merged, its
/// agent's answer to your note on the picker's lines 42 to 43 unread.
FakeBackend _closed() => CodeWork.backend(
  work: [
    CodeWork.implementer2Work,
    CodeWork.pullClosed(
      ReviewClose.merged,
      title: PullReview.title,
      waits: WorkWaits.answer,
    ),
  ],
  review: PullReview.closedReview(),
  view: ReviewPage.viewOf([
    ReviewPage.note,
    ReviewPage.reply,
    PullReview.closeAs(ReviewClose.merged),
  ]),
);

void main() {
  testWidgets(
    "Given kestrel's work with Design pages' review of PR #212 closed as the PR merged, its agent's answer to your note unread, in the light theme, "
    "when Code is clicked in its views, then Reviewed's heading, and the window is captured, "
    "then the capture holds the PR's row with the dot.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(tester, _closed());
      await openCode(tester);
      await openReviewed(tester);

      await captureWindow(tester, 'review-close-work.light');

      expect(dotsOn(PullReview.title), 1);
    },
  );

  testWidgets(
    "Given kestrel's work with Design pages' review of PR #212 closed as the PR merged, its agent's answer to your note unread, in the dark theme, "
    "when Code is clicked in its views, then Reviewed's heading, and the window is captured, "
    "then the capture holds the PR's row with the dot.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(tester, _closed());
      await openCode(tester);
      await openReviewed(tester);

      await captureWindow(tester, 'review-close-work.dark');

      expect(dotsOn(PullReview.title), 1);
    },
  );

  testWidgets(
    "Given kestrel's work with Design pages' review of PR #212 closed as the PR merged, its agent's answer to your note unread, in the light theme, on the phone, "
    "when you tap Code, then Reviewed's heading, and the window is captured, "
    "then the capture holds the PR's row with the dot.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrelPhone(tester, _closed());
      await tester.tap(projectView('Code'));
      await letPageSettle(tester);
      await openReviewed(tester);

      await captureWindow(tester, 'review-close-work.phone.light');

      expect(dotsOn(PullReview.title), 1);
    },
  );

  testWidgets(
    "Given Design pages' chat with the line of its review of PR #212 closing at 16:30 as the PR merged, in the light theme, "
    'when Design pages shows and the window is captured, '
    'then the capture holds the line, #212 merged: its review closed.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final backend = ReviewPage.backend(
        review: PullReview.reviewOf(),
        lines: [
          PageLine(
            id: 'page:7:close',
            at: DateTime(2026, 11, 6, 16, 30),
            page: ReviewPage.id,
            entry: PageEntry(
              kind: PageEntryKind.close,
              at: DateTime(2026, 11, 6, 16, 30),
              words: 'merged',
              url: PullReview.url,
            ),
          ),
        ],
      );
      await startWithReview(tester, backend);

      await captureWindow(tester, 'review-close-line.light');

      expect(find.text('#212 merged: its review closed'), findsOneWidget);
    },
  );
}
