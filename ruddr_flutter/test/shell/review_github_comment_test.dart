import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, GitHubThreadCard, PendingReply;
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
import 'review_github_threads_test.dart'
    show
        boxWords,
        cardBox,
        gitHubCard,
        inGitHubCard,
        openGitHubThread,
        writeInCard;

// A GitHub thread's box writes to the agent or to GitHub, by its switch
// (A339; gh-reply/p1 A; page 88; review.md, *Reply on GitHub from the
// box*): Note talks to the agent, here only, and Comment writes your reply
// on GitHub, into your review, where it stands Pending under the comment it
// answers until Post review sends it. The review keeps your last choice.
// The phone's are in test/phone/review_github_comment_test.dart.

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

/// Writes [words] in the open thread's box and clicks the last button of
/// its foot, and waits out what that moves.
Future<void> sendInCard(WidgetTester tester, String words) async {
  await writeInCard(tester, words);
  await letFootOpen(tester);
  await tester.tap(lastInFoot(gitHubCard));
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

/// GitHub's thread on [lines], as its head names them, standing in the
/// review's code.
Finder gitHubCardOn(String lines) => inReviewCode(
  find.ancestor(of: find.text(lines), matching: find.byType(GitHubThreadCard)),
);

/// fxschwartz's thread on the picker's lines 12 to 13 at the head.
final watchThread = ReviewGitHubThread(
  id: 502,
  path: ReviewPage.picker,
  line: 13,
  startLine: 12,
  side: CodeSide.head,
  commit: ReviewPage.second,
  comments: [
    ReviewGitHubComment(
      id: 502,
      who: 'fxschwartz',
      at: DateTime.utc(2026, 11, 22, 17),
      body: 'Watch the pick here?',
    ),
  ],
);

void main() {
  readsSemantics();

  group(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43,",
    () {
      late FakeBackend backend;

      setUp(() => backend = PullReview.backend());

      testWidgets(
        'when it is opened whole, '
        "then the switch on its head stands on Note, and its box's placeholder says your words are a note for Design pages (gh-reply/p1 A, as review-r6/p3 A moves them).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await openGitHubThread(tester);

          expect(
            (
              box: switchedIn(tester, gitHubCard),
              goes: goesIn(
                gitHubCard,
                'Write a note for Design pages',
              ).evaluate().length,
            ),
            (box: ReviewBox.note, goes: 1),
          );
        },
      );

      testWidgets(
        'when it is opened whole, and "Does a second pick write it?" sent from its box, '
        'then the server takes your words for its agent, as your note in the thread, and no reply of yours.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await sendInCard(tester, 'Does a second pick write it?');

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
        'when it is opened whole, Comment clicked on its box\'s switch, and "It keeps nothing." sent from its box,',
        () {
          Future<void> commented(WidgetTester tester) async {
            await startWithReview(tester, backend);
            await openReviewOnFile(tester, 'picker.dart');
            await openGitHubThread(tester);
            await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);
            await sendInCard(tester, 'It keeps nothing.');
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
                    find.textContaining(
                      'It keeps nothing.',
                      findRichText: true,
                    ),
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
            "then its box is empty, and its placeholder says your words go to GitHub.",
            (tester) async {
              await commented(tester);

              expect(
                (
                  box: boxWords(tester),
                  goes: goesIn(
                    gitHubCard,
                    'Write a reply for GitHub',
                  ).evaluate().length,
                ),
                (box: '', goes: 1),
              );
            },
          );

          testWidgets('then Post review waits with your reply.', (
            tester,
          ) async {
            await commented(tester);

            expect(tester.widget<Button>(postOnHead).count, 1);
          });

          testWidgets("then the server keeps Comment as the review's choice.", (
            tester,
          ) async {
            await commented(tester);

            expect(backend.reviewBoxesSet, [
              (ReviewPage.id, ReviewBox.comment),
            ]);
          });
        },
      );

      testWidgets(
        "when it is opened whole, and Comment clicked on its box's switch while the server takes the choice, "
        'then the switch stands on Comment at once.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          final takes = Completer<void>();
          backend.reviewBoxHeld = takes.future;

          await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);

          expect(switchedIn(tester, gitHubCard), ReviewBox.comment);
        },
      );

      testWidgets(
        "when it is opened whole, Comment then Note clicked on its box's switch while the server takes each, and the server answers Comment first, "
        'then the switch stands on Note, your last click.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          final comment = Completer<void>();
          final note = Completer<void>();
          backend.reviewBoxHeld = comment.future;
          await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);
          backend.reviewBoxHeld = note.future;
          await switchTo(tester, gitHubCard, BoxSwitch.noteLabel);

          comment.complete();
          await letPageSettle(tester);

          expect(switchedIn(tester, gitHubCard), ReviewBox.note);
        },
      );

      testWidgets(
        "when it is opened whole, Comment clicked on its box's switch, which the server keeps and tells while its answer to you is slow, and Note chosen on another device before that answer comes, "
        "then the switch stands on Note, the server's last choice.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          final answer = Completer<void>();
          backend.reviewBoxAnswered = answer.future;
          await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);
          backend.reviewBoxAnswered = null;
          await backend.setReviewBox(ReviewPage.id, ReviewBox.note);
          await letPageSettle(tester);

          answer.complete();
          await letPageSettle(tester);

          expect(switchedIn(tester, gitHubCard), ReviewBox.note);
        },
      );

      testWidgets(
        "when it is opened whole, and Comment clicked on its box's switch, which the server refuses, "
        'then the switch stands on Note again, and the refusal is reported.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);
          final takes = Completer<void>();
          backend.reviewBoxHeld = takes.future;

          await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);
          takes.completeError(const Refused('the review moved on'));
          await letPageSettle(tester);

          expect(
            (
              box: switchedIn(tester, gitHubCard),
              reported: tester.takeException() is Refused,
            ),
            (box: ReviewBox.note, reported: true),
          );
        },
      );

      testWidgets(
        'when it is opened whole, with Comment chosen on another device, '
        "then its box's switch stands on Comment.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          await openGitHubThread(tester);

          await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
          await letPageSettle(tester);

          expect(switchedIn(tester, gitHubCard), ReviewBox.comment);
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and fxschwartz's on its lines 12 to 13, "
    "when tvaldez's is opened whole and Comment clicked on its box's switch, "
    "then fxschwartz's box stands on Comment too (gh-reply/p1 A).",
    (tester) async {
      final backend = PullReview.backend(
        github: PullReview.githubOf(threads: [watchThread, PullReview.thread]),
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      final tvaldez = gitHubCardOn('Lines 42–43');
      await openWhole(tester, tvaldez);

      await switchTo(tester, tvaldez, BoxSwitch.commentLabel);

      expect(
        switchedIn(tester, gitHubCardOn('Lines 12–13')),
        ReviewBox.comment,
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, its choice on Comment, kept from before, "
    "when tvaldez's thread on GitHub is opened whole, "
    "then the switch on its head stands on Comment, and its box's placeholder says your words go to GitHub (gh-reply/p1 A, as review-r6/p3 A moves them).",
    (tester) async {
      final backend = PullReview.backend();
      await backend.setReviewBox(ReviewPage.id, ReviewBox.comment);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);

      expect(
        (
          box: switchedIn(tester, gitHubCard),
          goes: goesIn(
            gitHubCard,
            'Write a reply for GitHub',
          ).evaluate().length,
        ),
        (box: ReviewBox.comment, goes: 1),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and your note on the same lines, "
    'when each is opened whole, '
    "then GitHub's thread's box holds the switch, and your note's holds none.",
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.note]);
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');

      await openGitHubThread(tester);
      final gitHubs = switchIn(gitHubCard).evaluate().length;
      await openWhole(tester, noteCardOf(ReviewPage.note.id!));
      final notes = switchIn(noteCardOf(ReviewPage.note.id!)).evaluate().length;

      expect((gitHub: gitHubs, note: notes), (gitHub: 1, note: 0));
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub on the picker's lines 42 to 43, and Post's sheet holding no reply, as the server reads it, "
    'when Comment is clicked on its box\'s switch, "It returns so that a second pick of the same model keeps nothing." sent from its box, and Post review clicked, '
    "then the sheet lists that reply, on the picker's line 43, among the replies it sends.",
    (tester) async {
      final backend = PullReview.backend(
        sheet: PullReview.sheetOf(comments: const [], replies: const []),
      );
      await startWithReview(tester, backend);
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);

      await switchTo(tester, gitHubCard, BoxSwitch.commentLabel);
      await sendInCard(
        tester,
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

          await tester.enterText(cardBox, 'Does a second pick write it?');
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

        await tester.enterText(cardBox, 'Does a second pick write it?');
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

      await tester.enterText(cardBox, 'Does a second pick write it?');
      await tester.pump();
      final first = tester.getSize(footRoomIn(gitHubCard)).height;
      await letPageSettle(tester);
      final whole = tester.getSize(footRoomIn(gitHubCard)).height;

      expect((first: first, shown: whole > 0), (first: whole, shown: true));
    },
  );
}
