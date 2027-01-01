import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/review_notes.dart' show reviewItselfPath;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart' show DraftInPlace;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show BoxSwitch, DraftCommentChip;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftedBy;

import '../support/app.dart' show FakeFrame;
import '../support/handed_view.dart' show closeRuddr;
import '../support/long_lists.dart' show listExtentIn, positionIn;
import '../support/motion.dart' show eachFrame, motionLimit;
import '../support/pages.dart' show letPageSettle;
import '../support/pull_comment.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reply_posts.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'answer_lost_test.dart' show builds;
import 'review_itself_test.dart' show noteButton;

// You answer somebody on a pull request from its Conversation, with a comment
// of its own (A784; design page 153; github.md): an issue's box at its foot,
// what you keep there waiting on Your reply's card for Post, the words of it
// GitHub's comment and no review. The phone's: test/phone/pull_comment_test.dart.

const _words = 'Yes, both do. It goes to 2.4 this week.';
const _ask = 'Say which releases read it so.';

/// Opens PR #212's review on [backend] in a desktop's window, its server as new as
/// the app, given the window, on its Conversation.
Future<void> opens(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(
    tester,
    backend,
    frame: FakeFrame(),
    overrides: builds(backend, app: 1300, server: 1300),
  );
  await openReviewExpanded(tester);
  await openConversation(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's Conversation, fxschwartz's, you signed in as you-there and nothing of yours on it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = answering());

      testWidgets(
        'when it opens, '
        'then a box for a comment on the pull request stands under it, and no review of yours (pr-comment/p1 A).',
        (tester) async {
          await opens(tester, backend);

          expect(
            (
              box: pullBoxShows(tester),
              hint: inConversation(find.text(IssueBox.hint)).evaluate().length,
              under:
                  tester.getTopLeft(pullBox).dy >=
                  tester
                      .getBottomLeft(
                        inConversation(
                          find.textContaining(
                            PullReview.comment.body!,
                            findRichText: true,
                          ),
                        ),
                      )
                      .dy,
              reviews: yourReviews(),
            ),
            (
              box: (on: ReviewBox.comment, words: ''),
              hint: 1,
              under: true,
              reviews: 0,
            ),
          );
        },
      );

      testWidgets(
        'when Yes, both do. It goes to 2.4 this week. is written in the box and Enter pressed, '
        "then it waits on a card at the Conversation's end, the box empty, and nothing on GitHub (A804).",
        (tester) async {
          await opens(tester, backend);

          await keepInPullBox(tester, _words);

          expect(
            (
              waits: commentsWaiting(tester).join(' / '),
              box: pullBoxShows(tester).words,
              posted: backend.issueRepliesPosted.length,
            ),
            (waits: _words, box: '', posted: 0),
          );
        },
      );

      group('when it is written there and Post reply clicked,', () {
        Future<void> posts(WidgetTester tester) async {
          await opens(tester, backend);
          await writeInPullBox(tester, _words);
          await clickInPullBox(tester, PostReplyButton.label);
        }

        testWidgets(
          'then GitHub gets it as a comment on #212 of its own repository, and no review (A804).',
          (tester) async {
            await posts(tester);

            expect(
              (
                comments: [
                  for (final (_, number, words) in backend.issueRepliesPosted)
                    '#$number $words',
                ].join(' / '),
                of: {
                  for (final (repository, number) in backend.issuesIn)
                    '$repository#$number',
                }.join(' / '),
                reviews: backend.reviewsPosted.length,
              ),
              (
                comments: '#212 $_words',
                of: 'acme/rocket-sled#212',
                reviews: 0,
              ),
            );
          },
        );

        testWidgets(
          'then the Conversation ends in it, as yours, and nothing waits.',
          (tester) async {
            await posts(tester);

            expect(
              (
                said: lastSaid(tester),
                waits: commentsWaiting(tester).length,
                box: pullBoxShows(tester).words,
              ),
              (said: ('you-there', _words), waits: 0, box: ''),
            );
          },
        );

        testWidgets(
          'then the box closes to its line, its buttons gone (A784; design page 153).',
          (tester) async {
            await posts(tester);

            expect(pullBoxOpen(tester), (keys: false, buttons: 0));
          },
        );
      });

      testWidgets(
        'when it is kept there with Enter, and Post reply clicked on the card it waits on, '
        'then the box closes to its line, its buttons gone (A784; design page 153).',
        (tester) async {
          await opens(tester, backend);
          await keepInPullBox(tester, _words);

          await tester.tap(
            find.descendant(
              of: inConversation(find.byType(IssueReplyCard)),
              matching: find.text(PostReplyButton.label),
            ),
          );
          await letPageSettle(tester);

          expect(pullBoxOpen(tester), (keys: false, buttons: 0));
        },
      );

      testWidgets(
        'when it is written in the box, '
        'then the box says that it goes as you-there, before Post reply (A804).',
        (tester) async {
          await opens(tester, backend);

          await writeInPullBox(tester, _words);

          expect(goesAsIn(tester, pullBox), (
            says: 'As you-there',
            cut: false,
            before: true,
            level: true,
          ));
        },
      );

      testWidgets(
        'when it is written there, Post reply clicked and GitHub slow to answer, '
        'then it holds still on its card, dimmed, none of its buttons taking a press (A804).',
        (tester) async {
          holdPost(backend);
          await opens(tester, backend);
          await writeInPullBox(tester, _words);

          await clickInPullBox(tester, PostReplyButton.label);

          expect(cardStands(tester, _words), (dimmed: true, presses: ''));
        },
      );

      testWidgets(
        'when it is written there, Post reply clicked and GitHub refuses it, '
        "then it waits on its card with GitHub's words for why (A804).",
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the PR is locked';
          await opens(tester, backend);
          await writeInPullBox(tester, _words);

          await clickInPullBox(tester, PostReplyButton.label);

          expect(
            (
              waits: commentsWaiting(tester).join(' / '),
              why: find
                  .descendant(
                    of: replyCard,
                    matching: find.text('Validation Failed: the PR is locked'),
                  )
                  .evaluate()
                  .length,
            ),
            (waits: _words, why: 1),
          );
        },
      );

      testWidgets(
        'when it is written there, Post reply clicked and GitHub takes it, its answer lost on the way, '
        'then the Conversation ends in it once the server finds it there, and GitHub got it once (A804).',
        (tester) async {
          backend.losesIssuePostAnswer = true;
          await opens(tester, backend);
          await writeInPullBox(tester, _words);

          await clickInPullBox(tester, PostReplyButton.label);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              said: lastSaid(tester),
              waits: commentsWaiting(tester).length,
            ),
            (posted: _words, said: ('you-there', _words), waits: 0),
          );
        },
      );

      testWidgets(
        'when Yes, both do. is kept there with Enter, It goes to 2.4 this week. written in the box, and Add to reply clicked, '
        'then one comment waits with both, and nothing reaches GitHub (A804).',
        (tester) async {
          await opens(tester, backend);
          await keepInPullBox(tester, 'Yes, both do.');
          await writeInPullBox(tester, 'It goes to 2.4 this week.');

          await clickInPullBox(tester, PostReplyButton.addLabel);

          expect(
            (
              waits: commentsWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
            ),
            (waits: 'Yes, both do.\n\nIt goes to 2.4 this week.', posted: 0),
          );
        },
      );

      testWidgets(
        'when it is written in the box, Ruddr closed and started on another device, '
        'then its box holds it there, on Comment.',
        (tester) async {
          await opens(tester, backend);
          await writeInPullBox(tester, _words);
          await tester.pump(draftPause);
          await closeRuddr(tester);

          await opens(tester, backend);

          expect(pullBoxShows(tester), (on: ReviewBox.comment, words: _words));
        },
      );

      testWidgets(
        'when the box is turned to Note, Say which releases read it so. written and Send note clicked, '
        "then it is a note on the review itself, its thread open at the Conversation's top, and the box empty.",
        (tester) async {
          await opens(tester, backend);
          await turnPullBoxTo(tester, BoxSwitch.noteLabel);
          await writeInPullBox(tester, _ask);

          await clickInPullBox(tester, IssueBox.sendNoteLabel);
          await letPageSettle(tester);

          final (page, note) = backend.pageNotes.single;
          expect(
            (
              page: page,
              path: note.path,
              words: note.words,
              asks: note.asksDraft,
              open: noteInTalk(note.id!).evaluate().length,
              box: pullBoxShows(tester).words,
            ),
            (
              page: ReviewPage.id,
              path: reviewItselfPath,
              words: _ask,
              asks: false,
              open: 1,
              box: '',
            ),
          );
        },
      );

      testWidgets(
        'when the box is turned to Note, Say which releases read it so. written and Draft reply clicked, '
        'then its agent is asked for your comment there.',
        (tester) async {
          await opens(tester, backend);
          await turnPullBoxTo(tester, BoxSwitch.noteLabel);
          await writeInPullBox(tester, _ask);

          await clickInPullBox(tester, DraftCommentChip.replyLabel);

          final (_, note) = backend.pageNotes.single;
          expect(
            (path: note.path, words: note.words, asks: note.asksDraft),
            (path: reviewItselfPath, words: _ask, asks: true),
          );
        },
      );

      testWidgets(
        'when Note is clicked on its bar, '
        'then a screen reader finds one new note, its box at the top, and not the box at the foot.',
        (tester) async {
          await opens(tester, backend);

          await tester.tap(noteButton);
          await letPageSettle(tester);

          final note = inConversation(
            find.bySemanticsLabel(RegExp('^A new note')),
          );
          expect(
            tester.getBottomLeft(note).dy,
            lessThan(tester.getTopLeft(pullBox).dy),
          );
        },
      );

      testWidgets('when its agent drafts Both do., '
          'then it waits on the card as drafted by it.', (tester) async {
        await opens(tester, backend);

        backend.draftIssueReply(
          ReviewPage.row.project,
          212,
          'Both do.',
          by: ReviewPage.chat.id,
        );
        await letPageSettle(tester);

        expect(
          (
            waits: commentsWaiting(tester).join(' / '),
            by: inConversation(find.byType(DraftedBy)).evaluate().length,
          ),
          (waits: 'Both do.', by: 1),
        );
      });

      testWidgets(
        'when your comment on its lines 42 to 43 is drafted on another device, '
        'then your review comes over the box (pr-comment/p1 A).',
        (tester) async {
          await opens(tester, backend);
          final before = yourReviews();

          backend.tellPage(
            ReviewPage.id,
            ReviewPage.viewOf([ReviewPage.note, PullReview.lineDrafted]),
          );
          await letPageSettle(tester);
          await letPageSettle(tester);

          expect((before: before, now: yourReviews()), (before: 0, now: 1));
        },
      );
    },
  );

  testWidgets("Given PR #212's Conversation, nothing of your review drafted, "
      'when your comment on its lines is drafted on another device, '
      'then midway your review stands partly open over the box.', (
    tester,
  ) async {
    final backend = answering();
    await opens(tester, backend);
    final before = listExtentIn(tester, conversation);

    backend.tellPage(
      ReviewPage.id,
      ReviewPage.viewOf([ReviewPage.note, PullReview.lineDrafted]),
    );
    final frames = await eachFrame(
      tester,
      motionLimit,
      () => listExtentIn(tester, conversation),
    );
    await letPageSettle(tester);

    final whole = listExtentIn(tester, conversation);
    expect(
      frames.any((tall) => tall > before + 1 && tall < whole - 1),
      isTrue,
      reason: '$frames from $before to $whole',
    );
  });

  testWidgets(
    "Given PR #212's Conversation with your one comment on its lines drafted, "
    'when it is deleted on another device, '
    'then your review leaves, the box staying (pr-comment/p1 A).',
    (tester) async {
      final backend = answering(
        thread: [ReviewPage.note, PullReview.lineDrafted],
      );
      await opens(tester, backend);
      final before = yourReviews();

      await backend.dropDraft(ReviewPage.id, PullReview.lineDrafted.note!);
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (before: before, now: yourReviews(), box: pullBox.evaluate().length),
        (before: 1, now: 0, box: 1),
      );
    },
  );

  testWidgets(
    "Given Yes, both do. waiting on its card in PR #212's Conversation, "
    'when its pencil is clicked, Yes, all three do. written in its place and Save clicked, '
    'then the card holds it, the box gone meanwhile and back with nothing in it.',
    (tester) async {
      final backend = answering();
      await opens(tester, backend);
      await keepInPullBox(tester, 'Yes, both do.');
      Finder inCard(Finder finder) => find.descendant(
        of: inConversation(find.byType(IssueReplyCard)),
        matching: finder,
      );

      await tester.tap(inCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      final boxes = pullBox.evaluate().length;
      await tester.enterText(
        inCard(find.byType(EditableText)),
        'Yes, all three do.',
      );
      await tester.pump();
      await tester.tap(inCard(find.text(DraftInPlace.saveLabel)));
      await letPageSettle(tester);

      expect(
        (
          boxes: boxes,
          waits: commentsWaiting(tester).join(' / '),
          box: pullBoxShows(tester).words,
        ),
        (boxes: 0, waits: 'Yes, all three do.', box: ''),
      );
    },
  );

  testWidgets(
    "Given Yes, both do. It goes to 2.4 this week. written in the box of PR #212's Conversation, "
    'when the PR merges, its close coming into its thread, '
    'then neither its Conversation nor its box stands: both are on GitHub from there on (review/p7 A).',
    (tester) async {
      final backend = answering();
      await opens(tester, backend);
      await writeInPullBox(tester, _words);
      final before = find.byType(IssueBox).evaluate().length;

      backend
        ..tellReview(PullReview.closedReview())
        ..tellPage(
          ReviewPage.id,
          backend
              .pageViewOf(ReviewPage.id)!
              .gained(PullReview.closeAs(ReviewClose.merged)),
        );
      await letPageSettle(tester);
      await letPageSettle(tester);

      expect(
        (before: before, now: find.byType(IssueBox).evaluate().length),
        (before: 1, now: 0),
      );
    },
  );

  testWidgets(
    "Given PR #212's Conversation with forty comments, read at its top, "
    'when a comment is written in the box at its foot and Enter pressed, '
    'then the view goes to the card it waits on, over the box.',
    (tester) async {
      final backend = PullReview.backend(
        github: ReviewGitHub(
          login: 'you-there',
          talk: [
            PullReview.description,
            for (var n = 1; n <= 40; n++)
              ReviewTalk(
                kind: ReviewTalkKind.comment,
                who: 'tvaldez',
                at: DateTime.utc(2026, 11, 22, 16, n),
                body: 'Comment $n on the picker.',
              ),
          ],
        ),
      );
      await opens(tester, backend);
      positionIn(tester, conversation).jumpTo(0);
      await letPageSettle(tester);

      await keepInPullBox(tester, _words);
      await letPageSettle(tester);

      final card = tester.getRect(inConversation(find.byType(IssueReplyCard)));
      expect(
        (
          over: card.bottom <= tester.getTopLeft(pullBox).dy,
          inSight: card.top >= tester.getTopLeft(conversation).dy,
        ),
        (over: true, inSight: true),
      );
    },
  );
}
