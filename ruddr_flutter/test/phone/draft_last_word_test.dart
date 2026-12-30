import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/draft_last_word_test.dart' show standsIn;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// On the phone, a review's Threads stand by the same last word as the
// desktop's, its draft for GitHub's among them (A717), whose tests are in
// test/shell/draft_last_word_test.dart.

/// Taps the review's list's Threads, and waits out what that moves.
Future<void> _showThreads(WidgetTester tester) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, its list on Threads, and the comment its agent drafted in your note's thread on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      testWidgets('when you look at it, '
          'then the thread waits on you, and Threads counts it (A717).', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await _showThreads(tester);

        expect(standsIn(tester), (
          under: 'WAITING ON YOU',
          key: '1 waiting on you',
        ));
      });

      testWidgets('when you edit the draft on another device, '
          'then the thread is answered, and Threads counts none (A717).', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await _showThreads(tester);

        backend.draftInPageNote(
          ReviewPage.id,
          ReviewPage.note.id!,
          'Return first.',
          byYou: true,
        );
        await letPageSettle(tester);

        expect(standsIn(tester), (under: 'ANSWERED', key: '1 open'));
      });
    },
  );
}
