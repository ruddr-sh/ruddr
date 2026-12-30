import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftChip;

import '../shell/review_github_comment_test.dart'
    show goesIn, inPending, pendingIn, switchIn;
import '../support/drafts_in_place.dart';
import '../support/pages.dart';
import '../support/pull_reviews.dart' show inPostSheet;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/thread_cards.dart';
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;
import 'review_pull_test.dart' show postAtFoot;

// A GitHub thread's sheet on the phone holds GitHub's card, whose box writes your
// reply on GitHub, into your review, where it stands Pending in the box's place,
// and your talk's under it, whose box writes to the agent (thread-apart/p1 A;
// page 154). The desktop's are in test/shell/review_github_comment_test.dart.

/// Taps its list's Threads, then the row of the thread on [lines], as the
/// list names it, and waits out what each moves.
Future<void> openSheetOn(WidgetTester tester, String lines) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords(lines)));
  await letPageSettle(tester);
}

/// Taps Edit on your reply in the sheet's thread, then saves [words] in its
/// place, and waits out what each moves.
Future<void> editOnSheetTo(WidgetTester tester, String words) async {
  await tester.tap(inPending(sheetGitHubThread, find.bySemanticsLabel('Edit')));
  await letPageSettle(tester);
  await writeInDraft(tester, sheetGitHubThread, words);
  await pressInDraft(tester, sheetGitHubThread, DraftInPlace.saveLabel);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        "then the sheet has no switch, and its box says Reply on GitHub (thread-apart/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          expect(
            (
              switches: switchIn(sheetGitHubThread).evaluate().length,
              goes: goesIn(
                sheetGitHubThread,
                'Reply on GitHub',
              ).evaluate().length,
            ),
            (switches: 0, goes: 1),
          );
        },
      );

      testWidgets(
        "when its list's Threads, the thread's row and Ask Design pages on the sheet are tapped, and \"Does a second pick write it?\" sent from the box that opens, "
        'then the server takes your words for its agent, as your note in the thread, and no reply of yours.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');
          await askDesignPages(tester, sheetGitHubThread);

          await sendIn(
            tester,
            talkCardIn(sheetGitHubThread),
            'Does a second pick write it?',
          );

          expect(
            [
              [
                for (final (_, entry) in backend.pageNotes)
                  (entry.github, entry.words),
              ],
              backend.reviewComments,
            ],
            [
              [(501, 'Does a second pick write it?')],
              isEmpty,
            ],
          );
        },
      );

      group(
        "when its list's Threads and the thread's row are tapped, and \"It keeps nothing.\" sent from the sheet's box,",
        () {
          Future<void> replied(WidgetTester tester) async {
            await openReviewOnPhone(tester, backend);
            await openSheetOn(tester, 'Lines 42–43  picker.dart');
            await sendIn(
              tester,
              gitHubCardIn(sheetGitHubThread),
              'It keeps nothing.',
            );
          }

          testWidgets(
            "then the server takes your words as your reply on GitHub in tvaldez's thread, and nothing for its agent (gh-reply/p1 A).",
            (tester) async {
              await replied(tester);

              expect(
                [backend.reviewComments, backend.pageNotes],
                [
                  [(ReviewPage.id, 501, 'It keeps nothing.')],
                  isEmpty,
                ],
              );
            },
          );

          testWidgets(
            "then your reply stands under tvaldez's comment, from You, Pending, with Edit and Delete.",
            (tester) async {
              await replied(tester);

              final comment = inSheetThread(
                find.textContaining(
                  PullReview.thread.comments.single.body,
                  findRichText: true,
                ),
              );
              expect(
                (
                  who: inPending(
                    sheetGitHubThread,
                    find.textContaining('You · '),
                  ).evaluate().length,
                  pending: inPending(
                    sheetGitHubThread,
                    find.text(DraftChip.pendingLabel),
                  ).evaluate().length,
                  edit: inPending(
                    sheetGitHubThread,
                    find.bySemanticsLabel('Edit'),
                  ).evaluate().length,
                  delete: inPending(
                    sheetGitHubThread,
                    find.bySemanticsLabel('Delete'),
                  ).evaluate().length,
                  under:
                      tester.getTopLeft(pendingIn(sheetGitHubThread)).dy >=
                      tester.getBottomLeft(comment).dy,
                ),
                (who: 1, pending: 1, edit: 1, delete: 1, under: true),
              );
            },
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and the server slow to take a reply, "
    "when \"It keeps nothing.\" is sent from the sheet's box, Threads tapped on the sheet before the server takes it, the server taking it, and the thread's row tapped again, "
    "then your reply stands Pending, no box under it.",
    (tester) async {
      final takes = Completer<void>();
      final backend = PullReview.backend()..notedAfter = takes.future;
      await openReviewOnPhone(tester, backend);
      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      await sendIn(
        tester,
        gitHubCardIn(sheetGitHubThread),
        'It keeps nothing.',
      );
      await tester.tap(inSheetThread(find.text('Threads')));
      await letPageSettle(tester);
      takes.complete();
      await letPageSettle(tester);
      await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
      await letPageSettle(tester);

      expect(
        (
          pending: inPending(
            sheetGitHubThread,
            find.text(DraftChip.pendingLabel),
          ).evaluate().length,
          boxes: fieldOf(gitHubCardIn(sheetGitHubThread)).evaluate().length,
        ),
        (pending: 1, boxes: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, your note on the picker's lines 42 to 43, "
    "when its list's Threads and the note's row are tapped, "
    "then the sheet's box holds no switch.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          thread: [ReviewPage.note],
          github: PullReview.githubOf(threads: const []),
        ),
      );

      await tester.tap(threadsKey);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(
          find.textContaining('Return before keeping it?', findRichText: true),
        ),
      );
      await letPageSettle(tester);

      expect(
        (
          note: inReviewSheet(
            find.textContaining(
              'Return before keeping it?',
              findRichText: true,
            ),
          ).evaluate().isNotEmpty,
          switches: switchIn(reviewSheet).evaluate().length,
        ),
        (note: true, switches: 0),
      );
    },
  );

  group(
    "Given PR #212's review open on the phone, and the reply its agent drafted in tvaldez's thread, where you asked for one with no words,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: '',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
              asksDraft: true,
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
            ),
          ],
        );
      });

      testWidgets(
        "when its list's Threads and the thread's row are tapped, "
        'then the sheet shows the draft as your reply in your review, Pending, drafted by Design pages (gh-reply/p1 A).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          expect(
            (
              whose: inPending(
                sheetGitHubThread,
                find.textContaining('drafted by Design pages · '),
              ).evaluate().length,
              pending: inPending(
                sheetGitHubThread,
                find.text(DraftChip.pendingLabel),
              ).evaluate().length,
            ),
            (whose: 1, pending: 1),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, and Edit on the draft, "
        "then its words stand in GitHub's card's one box, in the draft's place (L727).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          await tester.tap(
            inPending(sheetGitHubThread, find.bySemanticsLabel('Edit')),
          );
          await letPageSettle(tester);

          expect(
            (
              boxes: fieldOf(gitHubCardIn(sheetGitHubThread)).evaluate().length,
              holds: draftHolds(tester, sheetGitHubThread),
            ),
            (
              boxes: 1,
              holds: 'It returns so that a second pick keeps nothing.',
            ),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, Edit on the draft, and its words saved changed to \"A second pick keeps nothing.\", "
        'then the server keeps them as your edit of the draft.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          await editOnSheetTo(tester, 'A second pick keeps nothing.');

          expect(
            [
              for (final (_, entry) in backend.reviewDrafts)
                (entry.note, entry.words, entry.byYou),
            ],
            [('n4', 'A second pick keeps nothing.', true)],
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, Edit on the draft, and its words saved changed to \"A second pick keeps nothing.\", "
        "then your reply reads as yours, from You, in the box's place (gh-reply/p1 A).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          await editOnSheetTo(tester, 'A second pick keeps nothing.');

          expect(
            (
              whose: inPending(
                sheetGitHubThread,
                find.textContaining('You · '),
              ).evaluate().length,
              boxes: fieldOf(gitHubCardIn(sheetGitHubThread)).evaluate().length,
            ),
            (whose: 1, boxes: 0),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, and Delete on the draft, "
        'then the server discards it, and the sheet shows no reply of yours.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          await tester.tap(
            inPending(sheetGitHubThread, find.bySemanticsLabel('Delete')),
          );
          await letPageSettle(tester);

          expect(
            [
              backend.reviewDraftsDiscarded,
              pendingIn(sheetGitHubThread).evaluate().length,
            ],
            [
              [(ReviewPage.id, 'n4')],
              0,
            ],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and Post's sheet holding no reply, as the server reads it, "
    "when its list's Threads and the thread's row are tapped, \"It keeps nothing.\" sent from the sheet's box, Android's Back pressed, and Post review at the list's foot tapped, "
    "then Post's sheet lists that reply, on the picker's line 43, among the replies it sends.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          sheet: PullReview.sheetOf(comments: const [], replies: const []),
        ),
      );
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await sendIn(
        tester,
        gitHubCardIn(sheetGitHubThread),
        'It keeps nothing.',
      );

      // Back from the sheet, to the list on its Threads (A500).
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      await tester.tap(postAtFoot);
      await letPageSettle(tester);

      expect(
        (
          body: inPostSheet(
            find.textContaining('It keeps nothing.', findRichText: true),
          ).evaluate().length,
          file: inPostSheet(find.text('picker.dart')).evaluate().length,
          line: inPostSheet(find.text('43')).evaluate().length,
        ),
        (body: 1, file: 1, line: 1),
      );
    },
  );
}
