import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/checks_key.dart';
import '../support/keys.dart' show tipSays;
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show largestText, narrowPhone, setTextScale;
import '../support/pull_checks.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';

// The key of a pull request's checks is the ring of them while they run on the
// phone too (A809; test/shell/review_checks_key_test.dart).

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, 31 of its 48 checks passed and the 17 others running,",
    () {
      late FakeBackend backend;

      setUp(() => backend = MadeChecks.backend(counted(48, running: 17)));

      testWidgets(
        'when it opens, '
        'then the ring on their key is filled for the 31, the 17 beside it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(checksKeyRead(tester), '○ 17');
          expect(keyRing(tester), (passed: 31, failed: 0, toGo: 17));
        },
      );

      testWidgets(
        'when 3 of them fail and 5 more pass, '
        'then the ring has the 3 in red, and says 3 in red in place of how many are left.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          backend.tellReview(
            MadeChecks.reviewOf(counted(48, running: 9, failed: 3)),
          );
          await letPageSettle(tester);

          expect(checksKeyRead(tester), '○ 3');
          expect(keyRing(tester), (passed: 36, failed: 3, toGo: 9));
          expect(
            keyCountInk(tester, 'Checks'),
            Palette.of(tester.element(checksKey)).negative,
          );
        },
      );

      testWidgets('when they all end and one of them failed, '
          'then the key is ✕ with the 1.', (tester) async {
        await openReviewOnPhone(tester, backend);

        backend.tellReview(MadeChecks.reviewOf(counted(48, failed: 1)));
        await letPageSettle(tester);

        expect(checksKeyRead(tester), '✕ 1');
      });
    },
  );

  testWidgets("Given PR #212's review on the phone, its 48 checks all passed, "
      'when a new commit comes and starts them all anew, '
      'then its key is the ring again, nothing filled, 48 beside it.', (
    tester,
  ) async {
    final backend = MadeChecks.backend(counted(48));
    await openReviewOnPhone(tester, backend);
    final before = checksKeyRead(tester);

    backend.tellReview(
      PullReview.atThird().withChecks(
        const ReviewChecks(
          head: ReviewPage.third,
          checks: 48,
          runningChecks: 48,
        ),
      ),
    );
    await letPageSettle(tester);

    expect([before, checksKeyRead(tester)], ['✓', '○ 48']);
    expect(keyRing(tester), (passed: 0, failed: 0, toGo: 48));
  });

  testWidgets(
    "Given PR #212's review on the phone, 9 of its 506 checks running and 2 of the others failed, "
    'when their key is pressed long, '
    'then its tip says how many are done, how many failed and how many are to go, as a screen reader hears it.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        MadeChecks.backend(counted(506, running: 9, failed: 2)),
      );

      await tester.longPress(checksKey);
      await tester.pump();

      const said = '497 of 506 checks done, 2 failed, 9 to go';
      expect(tipSays(checksKey, said), findsOneWidget);
      expect(heardNamed('Checks').value, said);
    },
  );

  testWidgets(
    "Given PR #212's review on the narrowest phone, 4,495 files in it, 100 of its 506 checks running, "
    'when one more ends, and then all but 9, '
    'then no key of the list moves, and 100, 99 and 9 each stand whole in theirs.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: wideReview(counted(506, running: 100)),
      );
      await openReviewOnPhone(tester, backend, size: narrowPhone);
      final hundred = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));

      backend.tellReview(wideReview(counted(506, running: 99)));
      await letPageSettle(tester);
      final less = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));
      backend.tellReview(wideReview(counted(506, running: 9)));
      await letPageSettle(tester);
      final last = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));

      expect([hundred.says, less.says, last.says], ['100', '99', '9']);
      expect(less.at, hundred.at);
      expect(last.at, hundred.at);
    },
  );

  testWidgets(
    "Given PR #212's review on the narrowest phone, 4,495 files in it, its text the largest, 100 of its 506 checks running, "
    'when one more ends, and then all but 9, '
    'then no key of the list moves, and 100, 99 and 9 each stand whole in theirs.',
    (tester) async {
      setTextScale(tester, largestText);
      final backend = ReviewPage.backend(
        review: wideReview(counted(506, running: 100)),
      );
      await openReviewOnPhone(tester, backend, size: narrowPhone);
      final hundred = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));

      backend.tellReview(wideReview(counted(506, running: 99)));
      await letPageSettle(tester);
      final less = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));
      backend.tellReview(wideReview(counted(506, running: 9)));
      await letPageSettle(tester);
      final last = (at: reviewKeysAt(tester), says: keyCountDrawn(tester));

      expect([hundred.says, less.says, last.says], ['100', '99', '9']);
      expect(less.at, hundred.at);
      expect(last.at, hundred.at);
    },
  );
}
