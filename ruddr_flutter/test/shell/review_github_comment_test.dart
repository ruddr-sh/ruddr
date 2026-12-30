import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, PendingReply;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftChip;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../support/motion.dart' show eachFrame, midMotion, motionLimit, moving;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import '../support/thread_cards.dart';
import 'review_github_threads_test.dart'
    show gitHubCard, inGitHubCard, openGitHubThread, talkCard;
import 'review_notes_test.dart' show ctrlClick, line43, line44, newNote;

// The box at the foot of GitHub's card of a thread writes your reply on GitHub,
// into your review, where it stands Pending under the comment it answers, in the
// box's place, until Post review sends it; the one in your talk's card writes to
// the agent, here only (thread-apart/p1 A; page 154; review.md, *GitHub's thread
// and your talk stand as two cards*). A new box on lines, where nothing says yet
// where its words go, has a switch, Note and Comment (A339; review-r6/p3 A), and
// the review keeps your last choice. The phone's are in
// test/phone/review_github_comment_test.dart.

/// The switch on [card]'s box, and where it stands.
Finder switchIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(BoxSwitch));
ReviewBox switchedIn(WidgetTester tester, Finder card) => tester
    .widget<Tabs<ReviewBox>>(
      find.descendant(of: card, matching: find.byType(Tabs<ReviewBox>)),
    )
    .chosen;

/// Clicks [label], Note or Comment, on [card]'s box's switch, and waits out
/// what that moves.
Future<void> switchTo(WidgetTester tester, Finder card, String label) async {
  await tester.tap(
    find.descendant(of: switchIn(card), matching: find.text(label)).first,
  );
  await letPageSettle(tester);
}

/// Your reply in your review in [card], and what [finder] finds in it.
Finder pendingIn(Finder card) =>
    find.descendant(of: card, matching: find.byType(PendingReply));
Finder inPending(Finder card, Finder finder) =>
    find.descendant(of: pendingIn(card), matching: finder);

/// What [card]'s box's placeholder says of where its words go, no words
/// standing under it any more (review-r6/p3 A).
Finder goesIn(Finder card, String words) => find.descendant(
  of: card,
  matching: find.textContaining(words, findRichText: true),
);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, nothing said in it to its agent,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when it is opened whole, '
        "then GitHub's card has no switch, and its box says Reply on GitHub (thread-apart/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);

          expect(
            (
              switches: switchIn(gitHubCard).evaluate().length,
              goes: goesIn(gitHubCard, 'Reply on GitHub').evaluate().length,
            ),
            (switches: 0, goes: 1),
          );
        },
      );

      testWidgets(
        'when Ask Design pages is clicked on its head, and "Does a second pick write it?" sent from the box that opens, '
        'then the server takes your words for its agent, as your note in the thread, and no reply of yours.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await askDesignPages(tester, reviewCode);

          await sendIn(tester, talkCard, 'Does a second pick write it?');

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

      group('when "It keeps nothing." is sent from its box,', () {
        Future<void> replied(WidgetTester tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          await sendIn(tester, gitHubCard, 'It keeps nothing.');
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

            final comment = inGitHubCard(
              find.textContaining(
                PullReview.thread.comments.single.body,
                findRichText: true,
              ),
            );
            expect(
              (
                words: inPending(
                  gitHubCard,
                  find.textContaining('It keeps nothing.', findRichText: true),
                ).evaluate().length,
                who: inPending(
                  gitHubCard,
                  find.textContaining('You · '),
                ).evaluate().length,
                pending: inPending(
                  gitHubCard,
                  find.text(DraftChip.pendingLabel),
                ).evaluate().length,
                edit: inPending(
                  gitHubCard,
                  find.bySemanticsLabel('Edit'),
                ).evaluate().length,
                delete: inPending(
                  gitHubCard,
                  find.bySemanticsLabel('Delete'),
                ).evaluate().length,
                under:
                    tester.getTopLeft(pendingIn(gitHubCard)).dy >=
                    tester.getBottomLeft(comment).dy,
              ),
              (words: 1, who: 1, pending: 1, edit: 1, delete: 1, under: true),
            );
          },
        );

        testWidgets(
          "then your reply stands in the box's place, no box under it (thread-apart/p1 A).",
          (tester) async {
            await replied(tester);

            expect(
              (
                reply: pendingIn(gitHubCard).evaluate().length,
                boxes: fieldOf(gitHubCard).evaluate().length,
              ),
              (reply: 1, boxes: 0),
            );
          },
        );

        testWidgets('then Post review waits with your reply.', (tester) async {
          await replied(tester);

          expect(tester.widget<Button>(postOnHead).count, 1);
        });

        testWidgets(
          'then where a new box writes stays as you left it, no choice of yours sent.',
          (tester) async {
            await replied(tester);

            expect(backend.reviewBoxesSet, isEmpty);
          },
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, a new note begun on the picker's line 44 by a click with Ctrl held, its switch on Note,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          github: PullReview.githubOf(threads: const []),
        ),
      );

      Future<void> begun(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await ctrlClick(tester, line44);
      }

      testWidgets('when Comment is clicked on its switch, '
          "then the server keeps Comment as the review's choice.", (
        tester,
      ) async {
        await begun(tester);

        await switchTo(tester, newNote, BoxSwitch.commentLabel);

        expect(backend.reviewBoxesSet, [(ReviewPage.id, ReviewBox.comment)]);
      });

      testWidgets(
        'when Comment is clicked on its switch while the server takes the choice, '
        'then the switch stands on Comment at once.',
        (tester) async {
          await begun(tester);
          final takes = Completer<void>();
          backend.reviewBoxHeld = takes.future;

          await switchTo(tester, newNote, BoxSwitch.commentLabel);

          expect(switchedIn(tester, newNote), ReviewBox.comment);
        },
      );

      testWidgets(
        'when Comment then Note are clicked on its switch while the server takes each, and the server answers Comment first, '
        'then the switch stands on Note, your last click.',
        (tester) async {
          await begun(tester);
          final comment = Completer<void>();
          final note = Completer<void>();
          backend.reviewBoxHeld = comment.future;
          await switchTo(tester, newNote, BoxSwitch.commentLabel);
          backend.reviewBoxHeld = note.future;
          await switchTo(tester, newNote, BoxSwitch.noteLabel);

          comment.complete();
          await letPageSettle(tester);

          expect(switchedIn(tester, newNote), ReviewBox.note);
        },
      );

      testWidgets(
        'when Comment is clicked on its switch, which the server keeps and tells while its answer to you is slow, and Note chosen on another device before that answer comes, '
        "then the switch stands on Note, the server's last choice.",
        (tester) async {
          await begun(tester);
          final answer = Completer<void>();
          backend.reviewBoxAnswered = answer.future;
          await switchTo(tester, newNote, BoxSwitch.commentLabel);
          backend.reviewBoxAnswered = null;
          await backend.setReviewBox(ReviewPage.id, ReviewBox.note);
          await letPageSettle(tester);

          answer.complete();
          await letPageSettle(tester);

          expect(switchedIn(tester, newNote), ReviewBox.note);
        },
      );

      testWidgets(
        'when Comment is clicked on its switch, which the server refuses, '
        'then the switch stands on Note again, and the refusal is reported.',
        (tester) async {
          await begun(tester);
          final takes = Completer<void>();
          backend.reviewBoxHeld = takes.future;

          await switchTo(tester, newNote, BoxSwitch.commentLabel);
          takes.completeError(const Refused('the review moved on'));
          await letPageSettle(tester);

          expect(
            (
              box: switchedIn(tester, newNote),
              reported: tester.takeException() is Refused,
            ),
            (box: ReviewBox.note, reported: true),
          );
        },
      );

      testWidgets('when Comment is chosen on another device, '
          'then its switch stands on Comment.', (tester) async {
        await begun(tester);

        await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
        await letPageSettle(tester);

        expect(switchedIn(tester, newNote), ReviewBox.comment);
      });

      testWidgets(
        'when Comment is clicked on its switch, and a new note begun on line 43 instead, '
        "then that one's box starts on Comment, your last choice (thread-apart/p1 A).",
        (tester) async {
          await begun(tester);

          await switchTo(tester, newNote, BoxSwitch.commentLabel);
          await ctrlClick(tester, line43);

          expect(switchedIn(tester, newNote), ReviewBox.comment);
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, its choice on Comment, kept from before,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = PullReview.backend();
        await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
      });

      testWidgets(
        "when the picker's line 44 is clicked with Ctrl held, "
        "then the new note's switch stands on Comment, its box asking for a comment for GitHub (review-r6/p3 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await ctrlClick(tester, line44);

          expect(
            (
              box: switchedIn(tester, newNote),
              goes: goesIn(
                newNote,
                'Write a comment for GitHub',
              ).evaluate().length,
            ),
            (box: ReviewBox.comment, goes: 1),
          );
        },
      );

      testWidgets(
        "when Ask Design pages is clicked on the head of tvaldez's thread on GitHub, "
        'then the box that opens asks for a note for Design pages, as it writes where it stands (thread-apart/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await askDesignPages(tester, reviewCode);

          expect(
            goesIn(talkCard, 'Write a note for Design pages'),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and Post's sheet holding no reply, as the server reads it, "
    'when "It returns so that a second pick of the same model keeps nothing." is sent from its box, and Post review clicked, '
    "then the sheet lists that reply, on the picker's line 43, among the replies it sends.",
    (tester) async {
      final backend = PullReview.backend(
        sheet: PullReview.sheetOf(comments: const [], replies: const []),
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      await sendIn(
        tester,
        gitHubCard,
        'It returns so that a second pick of the same model keeps nothing.',
      );
      await openPostSheet(tester);

      expect(
        (
          body: inPostSheet(
            find.textContaining(
              'It returns so that a second pick of the same model keeps nothing.',
              findRichText: true,
            ),
          ).evaluate().length,
          file: inPostSheet(find.text('picker.dart')).evaluate().length,
          line: inPostSheet(find.text('43')).evaluate().length,
        ),
        (body: 1, file: 1, line: 1),
      );
    },
  );

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub opened whole, its box empty, you not in it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when words are written in its box, '
        "then halfway through, its foot's room under them is between none and its whole (review-r6/p3 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await tester.enterText(
            fieldOf(gitHubCard),
            'Does a second pick write it?',
          );
          await tester.pump();
          await tester.pump(midMotion);
          final halfway = tester.getSize(footRoomIn(gitHubCard)).height;
          await letPageSettle(tester);
          final whole = tester.getSize(footRoomIn(gitHubCard)).height;

          expect(halfway, inExclusiveRange(0, whole));
        },
      );

      testWidgets('when words are written in its box, '
          "then nothing moves any more within motion.md's limit.", (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewOnFile(tester, 'picker.dart');
        await openGitHubThread(tester);

        await tester.enterText(
          fieldOf(gitHubCard),
          'Does a second pick write it?',
        );
        // Frame by frame, as the screen draws them: the card follows its
        // foot as it opens, each frame.
        final moves = await eachFrame(
          tester,
          motionLimit,
          () => moving(tester),
        );

        expect(moves.last, isFalse);
      });
    },
  );

  testWidgets(
    "Given reduced motion, PR #212's review given the window, and tvaldez's thread on GitHub opened whole, its box empty, you not in it, "
    'when words are written in its box, '
    'then one frame gives its foot its whole room under them.',
    (tester) async {
      setReducedMotion(tester);
      await startWithReview(tester, PullReview.backend());
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      await tester.enterText(
        fieldOf(gitHubCard),
        'Does a second pick write it?',
      );
      await tester.pump();
      final first = tester.getSize(footRoomIn(gitHubCard)).height;
      await letPageSettle(tester);
      final whole = tester.getSize(footRoomIn(gitHubCard)).height;

      expect((first: first, shown: whole > 0), (first: whole, shown: true));
    },
  );
}
