import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart';
import '../support/pages.dart';
import '../support/pull_checks.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'reopen_view_test.dart' show clickReopen;
import 'review_code_test.dart' show lensHeads;

// Reopen hands the window it starts where you stand in a review the panel
// holds (A251; flag 135), as it hands its notes and threads over: the file,
// the commit or the lens its code shows, and what a lens on the bar took
// the place of.

void main() {
  readsSemantics();

  group(
    'Given the review given the window, its second commit landed since your review, in a desktop window with another build installed,',
    () {
      late FakeBackend backend;
      late FakeInstall install;

      setUp(() {
        backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        );
        install = FakeInstall(build: 'b2');
      });

      /// Opens the review given the window, in a window running build b1.
      Future<void> openIt(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          frame: FakeFrame(),
          overrides: runningBuild('b1', install: install),
        );
        await openReviewExpanded(tester);
      }

      /// Clicks Reopen, and starts the app as it asked, on the same server.
      Future<void> reopenIt(WidgetTester tester) async {
        final args = await clickReopen(tester, install);
        await startReopened(
          tester,
          args,
          backend: backend,
          frame: FakeFrame(),
          web: FakePageWeb(),
        );
      }

      testWidgets(
        'when picker_test.dart is opened from its list, Reopen is clicked and the app it starts comes up, '
        'then the review shows picker_test.dart, from its first line (A251).',
        (tester) async {
          await openIt(tester);
          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);

          await reopenIt(tester);

          expect(codeShown(tester).first, '1 + void main() {');
        },
      );

      testWidgets(
        'when its first commit is opened from its list under Commits, Reopen is clicked and the app it starts comes up, '
        'then History stands open on its first commit (A251).',
        (tester) async {
          await openIt(tester);
          await tester.tap(inReviewList(find.text('Commits')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Pick a model by its name')));
          await letPageSettle(tester);

          await reopenIt(tester);

          expect(historyHeadShown(tester).take(2), [
            'feat',
            'Pick a model by its name',
          ]);
        },
      );

      testWidgets(
        'when Since your review is clicked on its bar, Reopen is clicked and the app it starts comes up, '
        'then the code shows the changes the commit since touched, in both files (A251).',
        (tester) async {
          await openIt(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);

          await reopenIt(tester);

          expect(lensHeads(tester), [
            '${ReviewPage.picker} 2 changes',
            '${ReviewPage.pickerTest} 1 change',
          ]);
        },
      );

      testWidgets(
        'when picker_test.dart is opened from its list, Since your review is clicked on its bar, Reopen is clicked, the app it starts comes up, and Since your review is clicked again, '
        'then the review shows picker_test.dart again (A251).',
        (tester) async {
          await openIt(tester);
          await tester.tap(inReviewList(find.text('picker_test.dart')));
          await letPageSettle(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);
          await reopenIt(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(codeShown(tester).first, '1 + void main() {');
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, on its checks, in a desktop window with another build installed, "
    'when Reopen is clicked and the app it starts comes up, '
    'then the review shows its checks (A488).',
    (tester) async {
      final backend = PullChecks.backend(PullChecks.drawn);
      final install = FakeInstall(build: 'b2');
      await startWithReview(
        tester,
        backend,
        frame: FakeFrame(),
        overrides: runningBuild('b1', install: install),
      );
      await openReviewExpanded(tester);
      await openChecks(tester);

      final args = await clickReopen(tester, install);
      await startReopened(
        tester,
        args,
        backend: backend,
        frame: FakeFrame(),
        web: FakePageWeb(),
      );

      expect(inChecks(find.text('6 min 12 s')), findsOneWidget);
    },
  );
}
