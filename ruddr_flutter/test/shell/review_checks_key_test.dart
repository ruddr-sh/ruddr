import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewChecks;
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';

import '../support/app.dart' show deliver;
import '../support/checks_key.dart';
import '../support/descendant.dart';
import '../support/motion.dart' show midMotion, opacityOf;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_checks.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_steps.dart' show tipSays;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sent_notes.dart' show restOn;
import '../support/side_lines.dart' show dragMouse;
import 'review_beside_test.dart' show listLineOf;

// While a pull request's checks run, their key over its review's list is the ring
// of them, which fills as they end, with how many are left, or how many failed
// (A809; review.md, *The list*). The phone's are in
// test/phone/review_checks_key_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    "Given PR #212's review, its 48 checks begun and none of them ended, "
    'when it opens given the window, '
    "then its checks' key is a ring with nothing filled, 48 dim beside it.",
    (tester) async {
      await startWithReview(
        tester,
        MadeChecks.backend(counted(48, running: 48)),
      );

      await openReviewExpanded(tester);

      expect(checksKeyRead(tester), '○ 48');
      expect(keyRing(tester), (passed: 0, failed: 0, toGo: 48));
      expect(
        keyCountInk(tester, 'Checks'),
        Palette.of(tester.element(checksKey)).ink3,
      );
    },
  );

  group(
    "Given PR #212's review given the window, 31 of its 48 checks passed and the 17 others running,",
    () {
      late FakeBackend backend;

      setUp(() => backend = MadeChecks.backend(counted(48, running: 17)));

      Future<void> open(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
      }

      testWidgets(
        'when it opens, '
        'then the ring is filled for the 31, the 17 dim beside it, and nothing moves.',
        (tester) async {
          await open(tester);

          expect(checksKeyRead(tester), '○ 17');
          expect(keyRing(tester), (passed: 31, failed: 0, toGo: 17));
          expect(tester.hasRunningAnimations, isFalse);
        },
      );

      testWidgets(
        'when 3 of them fail and 5 more pass, '
        'then the ring has the 3 in red, and says 3 in red in place of how many are left.',
        (tester) async {
          await open(tester);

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

      testWidgets(
        'when they all pass, '
        'then midway the ring is going as a ✓ comes in its place, which stands alone after.',
        (tester) async {
          await open(tester);

          backend.tellReview(MadeChecks.reviewOf(counted(48)));
          await deliver(tester);
          await tester.pump(midMotion);
          final ring = descendant(
            of: checksKey,
            matching: find.byType(ChecksRing),
          );
          final tick = descendant(of: checksKey, matching: find.text('✓'));
          final midway = (
            going: opacityOf(tester, ring),
            coming: opacityOf(tester, tick),
          );
          await letPageSettle(tester);

          expect(midway.going, inExclusiveRange(0, 1));
          expect(midway.coming, inExclusiveRange(0, 1));
          expect(checksKeyRead(tester), '✓');
        },
      );

      testWidgets('when they all end and one of them failed, '
          'then the key is ✕ with the 1.', (tester) async {
        await open(tester);

        backend.tellReview(MadeChecks.reviewOf(counted(48, failed: 1)));
        await letPageSettle(tester);

        expect(checksKeyRead(tester), '✕ 1');
      });
    },
  );

  testWidgets(
    "Given PR #212's review given the window, 9 of its 48 checks running and 3 of the others cancelled, "
    'when it opens, '
    'then the ring has the 3 in red, and says the 9 that are left.',
    (tester) async {
      await startWithReview(
        tester,
        MadeChecks.backend(counted(48, running: 9, cancelled: 3)),
      );

      await openReviewExpanded(tester);

      expect(checksKeyRead(tester), '○ 9');
      expect(keyRing(tester), (passed: 36, failed: 3, toGo: 9));
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its 48 checks all passed, "
    'when a new commit comes and starts them all anew, '
    'then its key is the ring again, nothing filled, 48 beside it.',
    (tester) async {
      final backend = MadeChecks.backend(counted(48));
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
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
    },
  );

  group(
    "Given PR #212's review given the window, 9 of its 506 checks running,",
    () {
      testWidgets(
        'when the pointer rests on their key, none of the others failed, '
        'then its tip says how many are done of how many, and how many are to go.',
        (tester) async {
          await startWithReview(
            tester,
            MadeChecks.backend(counted(506, running: 9)),
          );
          await openReviewExpanded(tester);

          await restOn(tester, checksKey);

          expect(tipSays(tester), ['497 of 506 checks done, 9 to go']);
        },
      );

      testWidgets(
        'when the pointer rests on their key, 2 of the others failed, '
        'then its tip says how many are done, how many failed and how many are to go.',
        (tester) async {
          await startWithReview(
            tester,
            MadeChecks.backend(counted(506, running: 9, failed: 2)),
          );
          await openReviewExpanded(tester);

          await restOn(tester, checksKey);

          expect(tipSays(tester), [
            '497 of 506 checks done, 2 failed, 9 to go',
          ]);
        },
      );

      testWidgets('when it is read aloud, 2 of the others failed, '
          'then their key is heard by its name, with what its tip says.', (
        tester,
      ) async {
        await startWithReview(
          tester,
          MadeChecks.backend(counted(506, running: 9, failed: 2)),
        );

        await openReviewExpanded(tester);

        expect(
          heardNamed('Checks').value,
          '497 of 506 checks done, 2 failed, 9 to go',
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review given the window, 4,495 files in it, its list as narrow as it goes, 100 of its 506 checks running, "
    'when one more ends, and then all but 9, '
    'then no key of the list moves, and 100, 99 and 9 each stand whole in theirs.',
    (tester) async {
      final backend = ReviewPage.backend(
        review: wideReview(counted(506, running: 100)),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await dragMouse(tester, listLineOf(tester), -300);
      await letPageSettle(tester);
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
