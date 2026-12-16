import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/review_history.dart';
import 'package:ruddr_flutter/src/shell/review_list.dart';

import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/long_lists.dart';
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'project_code_test.dart' show openCode;

// The long lists build only what shows, as Notes does (L236): the project's
// and a chat's Decisions, Code's work, the review's list and History, each
// on positioned_sliver_list's list ([GlideList]), however many rows it
// holds.

/// The project's Decisions view.
final decisionsView = find.byType(ProjectDecisions);

/// A row of [ManyDecisions]'s, by its question.
final manyDecisionRow = find.textContaining(
  'of the long list?',
  skipOffstage: false,
);

/// Code's work.
final codeWork = find.byType(ProjectWork);

/// A row of Code's work.
final workRow = find.byType(WorkRowTile, skipOffstage: false);

/// The review's list, and History in the code's place.
final reviewList = find.byType(ReviewList);
final historyPlace = find.byType(ReviewHistory);

/// A commit's row on History's line in [list], offstage too.
Finder historyRowIn(Finder list) => find.descendant(
  of: list,
  matching: find.byType(HistoryRow),
  skipOffstage: false,
);

void main() {
  group("Given kestrel's 310 decisions waiting on you,", () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsView.backend(
        decisions: ManyDecisions.waiting(310),
      ),
    );

    testWidgets('when its Decisions opens, '
        'then it builds only the rows on screen and a little past it.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, ManyDecisions.project);

      final (:built, :nearScreen) = builtNear(
        tester,
        scroll: decisionsView,
        rows: manyDecisionRow,
      );
      expect(
        (fewerThanAll: built < 310, nearScreen: nearScreen),
        (fewerThanAll: true, nearScreen: true),
      );
    });

    testWidgets(
      'when its Decisions is taken down a screen at a time, '
      'then at each step it builds only the rows on screen and a little past it.',
      (tester) async {
        await showDecisionsView(tester, backend, ManyDecisions.project);

        final steps = await eachScreenDown(tester, decisionsView, () {
          final (:built, :nearScreen) = builtNear(
            tester,
            scroll: decisionsView,
            rows: manyDecisionRow,
          );
          return (fewerThanAll: built < 310, nearScreen: nearScreen);
        });

        expect(steps, isNotEmpty);
        expect(steps, everyElement((fewerThanAll: true, nearScreen: true)));
      },
    );

    testWidgets('when its Decisions is taken down to its foot, '
        'then the oldest, 1, shows last.', (tester) async {
      await showDecisionsView(tester, backend, ManyDecisions.project);

      await eachScreenDown(tester, decisionsView, () {});
      await settle(tester);

      final shown = find
          .descendant(of: decisionsView, matching: manyDecisionRow)
          .hitTestable();
      final last = tester.widget<Text>(shown.last);
      expect(
        last.data ?? last.textSpan?.toPlainText(),
        ManyDecisions.questionOf(1),
      );
    });
  });

  testWidgets("Given kestrel's 150 rows of work to review, "
      'when its Code opens, '
      'then it builds only the rows on screen and a little past it.', (
    tester,
  ) async {
    await startOnKestrel(
      tester,
      CodeWork.backend(work: ManyWork.toReview(150)),
    );

    await openCode(tester);

    final (:built, :nearScreen) = builtNear(
      tester,
      scroll: codeWork,
      rows: workRow,
    );
    expect(
      (fewerThanAll: built < 150, nearScreen: nearScreen),
      (fewerThanAll: true, nearScreen: true),
    );
  });

  group(
    "Given the picker's review given the window, on a branch of 300 commits,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: LongBranch.of(300)));

      testWidgets(
        'when Commits is clicked in its list, '
        'then the list builds only the rows on screen and a little past it.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);

          final (:built, :nearScreen) = builtNear(
            tester,
            scroll: reviewList,
            rows: historyRowIn(reviewList),
          );
          expect(
            (fewerThanAll: built < 300, nearScreen: nearScreen),
            (fewerThanAll: true, nearScreen: true),
          );
        },
      );

      testWidgets(
        'when Commits and then History are clicked, '
        "then History in the code's place builds only the rows on screen and a little past it.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('History')));
          await letPageSettle(tester);

          final (:built, :nearScreen) = builtNear(
            tester,
            scroll: historyPlace,
            rows: historyRowIn(historyPlace),
          );
          expect(
            (fewerThanAll: built < 300, nearScreen: nearScreen),
            (fewerThanAll: true, nearScreen: true),
          );
        },
      );
    },
  );
}
