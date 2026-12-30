import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageNoteShows;

import '../support/no_words_for_agent.dart';
import '../support/pages.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'page_answers_test.dart' show actionOf;
import 'page_notes_test.dart' show restOn;
import 'review_outdated_test.dart' show showThreads;

// A thread says Not sent for words of yours that wait to go to an agent, and
// for nothing else (A715; decisions.md, *What waits to go shows from outside
// its thread*): by the rule Send notes counts them by. A comment for GitHub
// says Draft, as one in GitHub's own thread does. The phone's:
// test/phone/not_sent_for_your_words_test.dart.

void main() {
  readsSemantics();

  testWidgets(
    "Given your comment for GitHub on the picker's line 44 waiting for Post review, "
    "when Threads is clicked in the review's list, "
    'then its row says Draft, never Not sent.',
    (tester) async {
      await startWithReview(tester, PullReview.backend(thread: commentWaits));
      await openReviewExpanded(tester);

      await showThreads(tester);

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
    "Given your comment for GitHub on the picker's line 44 waiting for Post review, and Or drop it. written to its agent after it, waiting for Send notes, "
    "when Threads is clicked in the review's list, "
    'then its row says Not sent, your words to its agent its last, not Draft.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(
          thread: [
            ...commentWaits,
            PageEntry(
              kind: PageEntryKind.write,
              at: DateTime.utc(2026, 11, 23, 11, 5),
              id: 'n6',
              note: 'n4',
              words: 'Or drop it.',
            ),
          ],
        ),
      );
      await openReviewExpanded(tester);

      await showThreads(tester);

      expect(
        (
          notSent: reviewListed(tester).contains('Not sent'),
          draft: reviewListed(tester).contains('DRAFT'),
        ),
        (notSent: true, draft: false),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, "
    "when Threads is clicked in the review's list, "
    "then it stands under Resolved, and nothing says Not sent.",
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(thread: resolvedWithNoWords),
      );
      await openReviewExpanded(tester);

      await showThreads(tester);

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
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, then opened again by what you wrote to its agent, waiting for Send notes, "
    "when Threads is clicked in the review's list, "
    'then it stands under Answered, and says Not sent.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(thread: [...resolvedWithNoWords, writtenSince]),
      );
      await openReviewExpanded(tester);

      await showThreads(tester);

      expect(
        (
          answered: listedUnder(tester, 'ANSWERED').take(3).join(' / '),
          notSent: reviewListed(tester).contains('Not sent'),
        ),
        (answered: 'ANSWERED / 1 / Lines 42–43  picker.dart', notSent: true),
      );
    },
  );

  testWidgets(
    "Given tvaldez's thread on GitHub resolved in Ruddr with no words of yours in it, then opened again by a comment of theirs, "
    "when Threads is clicked in the review's list, "
    'then it stands under Waiting on you, and nothing says Not sent.',
    (tester) async {
      await startWithReview(
        tester,
        PullReview.backend(thread: resolvedWithNoWords, github: commentedSince),
      );
      await openReviewExpanded(tester);

      await showThreads(tester);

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

  group(
    "Given PR #5602's review no agent holds, its notes going at once, with your note on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = HarborAsk.backend(
          thread: [HarborAsk.note],
          review: HarborAsk.reviewWithNoThreads,
        )..agentPages = [HarborAsk.row.copyWith(notes: PageNotes.atOnce)],
      );

      testWidgets(
        "when Threads is clicked in the review's list, "
        "then its row says Not sent, as Ask an agent counts it, never Queued.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await showThreads(tester);

          expect(
            (
              notSent: reviewListed(tester).contains('Not sent'),
              queued: reviewListed(tester).contains('Queued'),
            ),
            (notSent: true, queued: false),
          );
        },
      );

      testWidgets(
        'when the note opens and the pointer rests on its words, '
        'then they say they wait for Ask an agent, never for Send notes, with Edit and Delete.',
        (tester) async {
          await startWithReview(tester, backend);

          await openPageExpanded(
            tester,
            id: HarborAsk.page,
            shows: const PageNoteShows('n1'),
          );
          final words = reviewThreadWords('Return before keeping it?');
          await restOn(tester, words);

          expect(
            (
              waits: tester
                  .widgetList<Text>(inReview(find.textContaining('Waits for')))
                  .map((line) => line.data)
                  .join(' / '),
              edit: actionOf(words, 'Edit').evaluate().length,
              delete: actionOf(words, 'Delete').evaluate().length,
            ),
            (waits: 'Waits for Ask an agent', edit: 1, delete: 1),
          );
        },
      );
    },
  );
}
