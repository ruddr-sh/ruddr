import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show ReviewConversation;
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/check_logs.dart';
import '../support/keys.dart' show tipSays;
import '../support/keys_review_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart' show goBack;
import '../support/pull_checks.dart';
import '../support/pull_reviews.dart';
import '../support/review_find.dart' show inReviewFind;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart' show treeShown;
import '../support/reviews.dart';
import '../support/semantics.dart';

// Each page of a review stands under its key on the phone too (A788;
// review-list/p1 A; design page 155's `#phone`): its list is the desktop's, a row
// opening its page on a screen that Back returns from to the key you left. The
// desktop's are in test/shell/review_keys_test.dart.

void main() {
  readsSemantics();

  group(
    "Given harbor's PR #5710 on the phone, two of its threads waiting on you, six files, two commits and one of its 456 checks failed,",
    () {
      late FakeBackend backend;

      setUp(() => backend = KeysReview.backend());

      testWidgets(
        'when it opens, '
        'then its list stands on Threads under one line and its four keys, Conversation first in it, no row lit.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(reviewListed(tester).take(8), [
            '27 changes to review',
            '+218 −48',
            'Files 6',
            'Threads 2',
            'Commits 2',
            'Checks ✕ 1',
            'Conversation',
            '2',
          ]);
          expect(
            (key: reviewKeyChosen(tester), lit: reviewRowsLit(tester).length),
            (key: 'Threads', lit: 0),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then the count of its threads that wait on you is gold, and those of its files and its commits dim.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          final palette = Palette.of(tester.element(threadsKey));
          expect(
            (
              threads: keyCountInk(tester, 'Threads'),
              files: keyCountInk(tester, 'Files'),
              commits: keyCountInk(tester, 'Commits'),
            ),
            (
              threads: palette.accent,
              files: palette.ink3,
              commits: palette.ink3,
            ),
          );
        },
      );

      testWidgets('when Files is tapped, '
          'then its list goes to its files, Tests first.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await pressReviewKey(tester, 'Files');

        expect(reviewListed(tester).skip(6).take(3), [
          'Tests',
          '9',
          'changelog.d',
        ]);
      });

      testWidgets('when Commits is tapped, '
          'then its list goes to its commits, History first.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await pressReviewKey(tester, 'Commits');

        expect(reviewListed(tester).skip(6).take(2), ['History', '2']);
      });

      testWidgets('when Checks is tapped, '
          'then its list goes to its checks, and its Find finds one of them.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await openChecks(tester);

        expect(
          (
            read: checksRead(tester).join(' / '),
            finds: inReviewFind(find.text('Find a check')).evaluate().length,
          ),
          (
            read:
                'Failed | 1 / Integration tests / ✕ | 10 min 54 s / embedded PG, tide_server (tagged), ubuntu-latest / 451 passed / 4 skipped',
            finds: 1,
          ),
        );
      });

      testWidgets('when the key of its checks is pressed long, '
          'then its tip names it.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.longPress(checksKey);
        await tester.pump();

        expect(tipSays(checksKey, 'Checks'), findsOneWidget);
      });

      testWidgets(
        'when Files is tapped, a file of it is opened and you go back, '
        'then its list stands on Files, as you left it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await pressReviewKey(tester, 'Files');
          final files = treeShown(tester);
          await tester.tap(inReviewList(find.text('tide_reader.dart')));
          await letPageSettle(tester);

          await goBack(tester);

          expect(
            (
              key: reviewKeyChosen(tester),
              files: treeShown(tester).join(' / '),
            ),
            (key: 'Files', files: files.join(' / ')),
          );
        },
      );

      testWidgets('when Conversation is tapped and you go back, '
          'then its list stands on Threads again.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openConversation(tester);
        final open = find.byType(ReviewConversation).evaluate().length;

        await goBack(tester);

        expect(
          (
            open: open,
            list: reviewList.evaluate().length,
            key: reviewKeyChosen(tester),
          ),
          (open: 1, list: 1, key: 'Threads'),
        );
      });
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, its list on Files and one of its checks running, "
    'when its checks end, all passed, '
    "then its key's mark is a ✓, the list still on its files.",
    (tester) async {
      final backend = CheckLogs.backend(MadeChecks.of([CheckLogs.running]));
      await openReviewOnPhone(tester, backend);
      await pressReviewKey(tester, 'Files');
      final ran = checksKeyRead(tester);

      backend.tellReview(
        MadeChecks.reviewOf(
          MadeChecks.of([
            CheckLogs.row(
              CheckLogs.running.id,
              CheckLogs.running.name,
              ReviewChecksState.passed,
            ),
          ]),
        ),
      );
      await letPageSettle(tester);

      expect(
        (from: ran, to: checksKeyRead(tester), key: reviewKeyChosen(tester)),
        (from: '○ 1', to: '✓', key: 'Files'),
      );
    },
  );

  testWidgets('Given the review of a branch on the phone, '
      'when it opens, '
      'then its list stands on its Files as before, with no Checks key.', (
    tester,
  ) async {
    await openReviewOnPhone(tester, ReviewPage.backend());

    expect(
      (keys: reviewKeysRead(tester).join(' / '), key: reviewKeyChosen(tester)),
      (keys: 'Files 2 / Threads / Commits 2', key: 'Files'),
    );
  });
}
