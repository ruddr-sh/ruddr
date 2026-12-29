import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';

import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// The open commit's facts in History take as many lines as they need, each
// from a fact to a fact: a dot stands only between two on one line (L685).

/// The picker's review, its second commit landed by [landed].
FakeBackend landedBackend(CodeLanded landed) {
  final second = ReviewPage.secondCommit;
  return ReviewPage.backend(
    review: ReviewPage.reviewOf(
      commits: [
        ReviewPage.firstCommit,
        ReviewCommit(
          sha: second.sha,
          subject: second.subject,
          author: second.author,
          at: second.at,
          files: second.files,
          changes: second.changes,
          parents: second.parents,
          message: second.message,
          landed: [landed],
        ),
      ],
    ),
    commitDiffs: [ReviewPage.secondDiff],
  );
}

/// The open commit's facts, a dot between each two, as one line of them
/// reads.
const facts =
    'app-implementer · A152, round 3 · Nov 6, 13:30 · c2c2c2c · 2 files · +6 −0';

/// How many lines the open commit's facts take, and what those read joined
/// by a dot: [facts] where each begins and ends on a fact.
({bool wraps, String joined}) factsRead(WidgetTester tester) {
  final lines = commitFactLines(tester);
  return (wraps: lines.length > 1, joined: lines.join(' · '));
}

void main() {
  readsSemantics();

  group(
    "Given the picker's review, its second commit landed by app-implementer in A152's round 3,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = landedBackend(
          const CodeLanded(unit: 'A152', member: 'app-implementer', round: 3),
        ),
      );

      testWidgets(
        'when History opens on a phone 412 points wide, '
        "then the commit's facts take several lines, a dot at no line's end.",
        (tester) async {
          setPhoneDrawingSize(tester);

          await openHistoryOnPhone(tester, backend);

          expect(factsRead(tester), (wraps: true, joined: facts));
        },
      );

      testWidgets(
        'when History opens on a phone 412 points wide that is then 360, '
        "then the commit's facts take several lines, a dot at no line's end.",
        (tester) async {
          setPhoneDrawingSize(tester);

          await openHistoryOnPhone(tester, backend);
          setWindowSize(tester, narrowPhone);
          await letPageSettle(tester);

          expect(factsRead(tester), (wraps: true, joined: facts));
        },
      );

      testWidgets(
        'when History opens on a phone with its text at 200 %, '
        "then the commit's facts take several lines, a dot at no line's end.",
        (tester) async {
          setPhoneDrawingSize(tester);
          setTextScale(tester, largestText);

          await openHistoryOnPhone(tester, backend);

          expect(factsRead(tester), (wraps: true, joined: facts));
        },
      );

      testWidgets(
        'when History opens in the panel docked beside the chat, '
        "then the commit's facts take several lines, a dot at no line's end.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          await showReviewList(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          expect(factsRead(tester), (wraps: true, joined: facts));
        },
      );

      testWidgets('when History opens in the review given the window, '
          "then the commit's facts take one line, a dot between each two.", (
        tester,
      ) async {
        await openHistoryExpanded(tester, backend);

        expect(commitFactLines(tester), [facts]);
      });
    },
  );
}
