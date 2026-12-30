import 'package:flutter_test/flutter_test.dart';

import '../support/no_words_for_agent.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_phone_test.dart' show phoneThreads;

// A thread says Not sent for words of yours that wait to go to an agent, and
// for nothing else, on the phone as on the desktop (A715;
// test/shell/not_sent_for_your_words_test.dart).

void main() {
  readsSemantics();

  testWidgets(
    "Given your comment for GitHub on the picker's line 44 waiting for Post review, the review open on the phone, "
    'when Threads is tapped, '
    'then its row says Draft, never Not sent.',
    (tester) async {
      await openReviewOnPhone(tester, PullReview.backend(thread: commentWaits));

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        (
          row: reviewListed(tester).contains('Line 44  picker.dart'),
          draft: reviewListed(tester).contains('DRAFT'),
          notSent: reviewListed(tester).contains('Not sent'),
        ),
        (row: true, draft: true, notSent: false),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, the review open on the phone, "
    'when Threads is tapped, '
    'then it stands under Resolved, and nothing says Not sent.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: resolvedWithNoWords),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        (
          resolved: listedUnder(tester, 'RESOLVED').take(2).join(' / '),
          notSent: reviewListed(tester).contains('Not sent'),
        ),
        (resolved: 'RESOLVED / 1', notSent: false),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, then opened again by a comment of theirs, the review open on the phone, "
    'when Threads is tapped, '
    'then it stands under Waiting on you, and nothing says Not sent.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: resolvedWithNoWords, github: commentedSince),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        (
          waiting: listedUnder(tester, 'WAITING ON YOU').take(3).join(' / '),
          notSent: reviewListed(tester).contains('Not sent'),
        ),
        (
          waiting: 'WAITING ON YOU / 1 / Lines 42–43  picker.dart',
          notSent: false,
        ),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, then opened again by what you wrote to its agent, waiting for Send notes, the review open on the phone, "
    'when Threads is tapped, '
    'then it stands under Answered, and says Not sent.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(thread: [...resolvedWithNoWords, writtenSince]),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);

      expect(
        (
          answered: listedUnder(tester, 'ANSWERED').take(3).join(' / '),
          notSent: reviewListed(tester).contains('Not sent'),
        ),
        (answered: 'ANSWERED / 1 / Lines 42–43  picker.dart', notSent: true),
      );
    },
  );
}
