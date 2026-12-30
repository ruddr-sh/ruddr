import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftChip;

import '../shell/review_github_comment_test.dart'
    show
        goesIn,
        inPending,
        pendingIn,
        switchIn,
        switchTo,
        switchedIn,
        watchThread;
import '../support/drafts_in_place.dart';
import '../support/keys.dart' show findTip;
import '../support/pages.dart';
import '../support/pull_reviews.dart' show inPostSheet;
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_github_threads_test.dart' show inSheetThread, sheetGitHubThread;
import 'review_pull_test.dart' show postAtFoot;

// A GitHub thread's box on the phone's sheet writes to the agent or to
// GitHub, by the same switch as the desktop's card (A339; gh-reply/p1 A;
// page 88: "On the phone, the thread's sheet takes the same box, with the
// same switch at its right end"), your reply standing Pending under the
// comment it answers. The desktop's are in
// test/shell/review_github_comment_test.dart.

/// Taps its list's Threads, then the row of the thread on [lines], as the
/// list names it, and waits out what each moves.
Future<void> openSheetOn(WidgetTester tester, String lines) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
  await tester.tap(inReviewList(findWords(lines)));
  await letPageSettle(tester);
}

/// What the sheet's box holds.
String sheetBoxWords(WidgetTester tester) => tester
    .widget<EditableText>(inSheetThread(find.byType(EditableText)))
    .controller
    .text;

/// Taps Edit on your reply in the sheet's thread, then saves [words] in its
/// place, and waits out what each moves.
Future<void> editOnSheetTo(WidgetTester tester, String words) async {
  await tester.tap(inPending(sheetGitHubThread, find.bySemanticsLabel('Edit')));
  await letPageSettle(tester);
  await writeInDraft(tester, sheetGitHubThread, words);
  await pressInDraft(tester, sheetGitHubThread, DraftInPlace.saveLabel);
}

/// Writes [words] in the sheet's box and taps the last button of the foot
/// that opens under them, and waits out what that moves.
Future<void> sendOnSheet(WidgetTester tester, String words) async {
  await tester.enterText(inSheetThread(find.byType(EditableText)), words);
  await letFootOpen(tester);
  await tester.tap(lastInFoot(sheetGitHubThread));
  await letPageSettle(tester);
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
        "then the switch on the sheet's head stands on Note, and its box's placeholder says your words are a note for Design pages (gh-reply/p1 A, as review-r6/p3 A moves them).",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          expect(
            (
              box: switchedIn(tester, sheetGitHubThread),
              goes: goesIn(
                sheetGitHubThread,
                'Write a note for Design pages',
              ).evaluate().length,
            ),
            (box: ReviewBox.note, goes: 1),
          );
        },
      );

      testWidgets(
        "when its list's Threads and the thread's row are tapped, and \"Does a second pick write it?\" sent from the sheet's box, "
        'then the server takes your words for its agent, as your note in the thread, and no reply of yours.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');

          await sendOnSheet(tester, 'Does a second pick write it?');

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
        "when its list's Threads and the thread's row are tapped, Comment on the sheet's box's switch, and \"It keeps nothing.\" sent from it,",
        () {
          Future<void> commented(WidgetTester tester) async {
            await openReviewOnPhone(tester, backend);
            await openSheetOn(tester, 'Lines 42–43  picker.dart');
            await switchTo(tester, sheetGitHubThread, BoxSwitch.commentLabel);
            await sendOnSheet(tester, 'It keeps nothing.');
          }

          testWidgets(
            "then the server takes your words as your reply on GitHub in tvaldez's thread, and nothing for its agent (gh-reply/p1 A).",
            (tester) async {
              await commented(tester);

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
              await commented(tester);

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
    "when Comment is tapped on the sheet's box's switch, \"It keeps nothing.\" sent from it, Threads tapped on the sheet before the server takes it, the server taking it, and the thread's row tapped again, "
    "then your reply stands Pending, and the sheet's box is empty.",
    (tester) async {
      final takes = Completer<void>();
      final backend = PullReview.backend()..notedAfter = takes.future;
      await openReviewOnPhone(tester, backend);
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await switchTo(tester, sheetGitHubThread, BoxSwitch.commentLabel);

      await sendOnSheet(tester, 'It keeps nothing.');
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
          box: sheetBoxWords(tester),
        ),
        (pending: 1, box: ''),
      );
    },
  );

  testWidgets(
    "Given PR #212's review open on the phone, tvaldez's thread on GitHub on the picker's lines 42 to 43, and fxschwartz's on its lines 12 to 13, "
    "when its list's Threads and tvaldez's row are tapped, Comment on the sheet's box's switch, and the thread after tapped, "
    "then fxschwartz's box on the sheet stands on Comment too (gh-reply/p1 A).",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          github: PullReview.githubOf(
            threads: [watchThread, PullReview.thread],
          ),
        ),
      );
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await switchTo(tester, sheetGitHubThread, BoxSwitch.commentLabel);

      await tester.tap(inReviewSheet(findTip('The thread after')));
      await letPageSettle(tester);

      expect(
        (
          shows: inSheetThread(
            find.textContaining('Watch the pick here?', findRichText: true),
          ).evaluate().length,
          box: switchedIn(tester, sheetGitHubThread),
        ),
        (shows: 1, box: ReviewBox.comment),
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
        "then its words stand in the sheet's one box, where they stood (L727).",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openSheetOn(tester, 'Lines 42–43  picker.dart');
          final stood = wordsAt(tester, sheetGitHubThread, 'It returns');

          await tester.tap(
            inPending(sheetGitHubThread, find.bySemanticsLabel('Edit')),
          );
          await letPageSettle(tester);

          expect(
            (
              boxes: inSheetThread(find.byType(EditableText)).evaluate().length,
              holds: draftHolds(tester, sheetGitHubThread),
              stand: wordsAt(tester, sheetGitHubThread, 'It returns'),
            ),
            (
              boxes: 1,
              holds: 'It returns so that a second pick keeps nothing.',
              stand: stood,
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
        "then your reply reads as yours, from You, and the sheet's box is empty (gh-reply/p1 A).",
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
              box: sheetBoxWords(tester),
            ),
            (whose: 1, box: ''),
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
    "when its list's Threads and the thread's row are tapped, Comment on the sheet's box's switch, \"It keeps nothing.\" sent from it, Android's Back pressed, and Post review at the list's foot tapped, "
    "then Post's sheet lists that reply, on the picker's line 43, among the replies it sends.",
    (tester) async {
      await openReviewOnPhone(
        tester,
        PullReview.backend(
          sheet: PullReview.sheetOf(comments: const [], replies: const []),
        ),
      );
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await switchTo(tester, sheetGitHubThread, BoxSwitch.commentLabel);
      await sendOnSheet(tester, 'It keeps nothing.');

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
