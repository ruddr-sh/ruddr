import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText, Rect, Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/waits_for_post.dart' show replyChangedSincePressed;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewVerdict;
import 'package:ruddr_flutter/src/shell/draft_in_place.dart' show DraftInPlace;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/issue_glance.dart';
import 'package:ruddr_flutter/src/shell/issue_phone.dart'
    show BoxAtRest, PullFoot;
import 'package:ruddr_flutter/src/shell/review_conversation.dart'
    show DraftSummaryButton, YourReviewCard;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../support/app.dart' show FakeFrame, deliver;
import '../support/cut_off.dart' show SendsOnDevice, closeWindow, cutOffStart;
import '../support/keys.dart' show pressKey;
import '../support/pages.dart' show letPageSettle;
import '../support/phone_issues.dart' show boxSheet, tapInBox;
import '../support/pull_comment.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/reply_posts.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_pull_test.dart' show postAtFoot;

// Your comment on a pull request from its Conversation on the phone (A784;
// design page 153): the box rests in one line at the screen's foot, and a tap
// opens it in its sheet, as an issue's. The desktop's:
// test/shell/pull_comment_test.dart.

const _words = 'Yes, both do. It goes to 2.4 this week.';

/// The line the box rests in, under the Conversation, and its words.
Finder get _atRest => inConversation(find.byType(PullFoot));
String _atRestReads(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: _atRest, matching: find.byType(Text)).first,
    )
    .data!;

/// Opens PR #212's review on [backend] on a phone, on its Conversation, with
/// [device]'s own sends.
Future<void> _opens(
  WidgetTester tester,
  FakeBackend backend, {
  SendsOnDevice? device,
}) async {
  await openReviewOnPhone(
    tester,
    backend,
    overrides: cutOffStart(backend, sends: device ?? SendsOnDevice()),
  );
  await openConversation(tester);
}

/// Taps the box at rest, which opens it in its sheet, and writes [words].
Future<void> _writes(WidgetTester tester, String words) async {
  await tester.tap(find.byType(BoxAtRest));
  await letPageSettle(tester);
  await tester.enterText(
    find.descendant(of: boxSheet, matching: find.byType(EditableText)),
    words,
  );
  await letPageSettle(tester);
}

/// The same on the desktop, given the window.
Future<void> _opensOnDesktop(WidgetTester tester, FakeBackend backend) async {
  await startWithReview(
    tester,
    backend,
    frame: FakeFrame(),
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  await openReviewExpanded(tester);
  await openConversation(tester);
}

void main() {
  readsSemantics();

  group(
    "Given PR #212's review on the phone, fxschwartz's, you signed in as you-there and nothing of yours on it,",
    () {
      late FakeBackend backend;

      setUp(() => backend = answering());

      testWidgets(
        'when its Conversation is opened, '
        'then the box rests in one line under it, in its words, no sheet up.',
        (tester) async {
          await _opens(tester, backend);

          expect(
            (
              reads: _atRestReads(tester),
              foot:
                  tester.getBottomLeft(_atRest).dy <=
                  tester.getBottomLeft(conversation).dy,
              sheets: boxSheet.evaluate().length,
              reviews: yourReviews(),
            ),
            (reads: IssueBox.hint, foot: true, sheets: 0, reviews: 0),
          );
        },
      );

      testWidgets(
        'when the box is tapped, Yes, both do. It goes to 2.4 this week. written, and Post reply tapped, '
        "then GitHub gets it as #212's comment, which ends the Conversation, and the box rests empty (A804).",
        (tester) async {
          await _opens(tester, backend);
          await _writes(tester, _words);

          await tapInBox(tester, PostReplyButton.label);
          await letPageSettle(tester);

          expect(
            (
              comments: [
                for (final (_, number, words) in backend.issueRepliesPosted)
                  '#$number $words',
              ].join(' / '),
              reviews: backend.reviewsPosted.length,
              said: lastSaid(tester),
              rests: _atRestReads(tester),
            ),
            (
              comments: '#212 $_words',
              reviews: 0,
              said: ('you-there', _words),
              rests: IssueBox.hint,
            ),
          );
        },
      );

      testWidgets(
        'when the box is tapped, Yes, both do. It goes to 2.4 this week. written, Post reply tapped, and GitHub refuses it, '
        "then it waits on its card with GitHub's words for why, the box resting empty (A804).",
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the PR is locked';
          await _opens(tester, backend);
          await _writes(tester, _words);

          await tapInBox(tester, PostReplyButton.label);
          await letPageSettle(tester);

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
              rests: _atRestReads(tester),
            ),
            (waits: _words, why: 1, rests: IssueBox.hint),
          );
        },
      );

      testWidgets(
        'when the box is tapped, Yes, both do. It goes to 2.4 this week. written, Post reply tapped, and GitHub slow to answer, '
        'then it holds still on its card, dimmed, none of its buttons taking a press (A804).',
        (tester) async {
          holdPost(backend);
          await _opens(tester, backend);
          await _writes(tester, _words);

          await tapInBox(tester, PostReplyButton.label);
          await letPageSettle(tester);

          expect(cardStands(tester, _words), (dimmed: true, presses: ''));
        },
      );

      testWidgets(
        'when a comment is begun in its box on the desktop, and its Conversation opened on the phone, '
        'then the line the box rests in holds it.',
        (tester) async {
          await _opensOnDesktop(tester, backend);
          await writeInPullBox(tester, _words);
          await tester.pump(draftPause);
          await closeWindow(tester);

          await _opens(tester, backend);

          expect(_atRestReads(tester), _words);
        },
      );

      testWidgets(
        'when a comment is kept with Enter on the desktop, the connection lost right after, and its Conversation opened on the phone, '
        'then it waits on its card there, and the box rests empty.',
        (tester) async {
          await _opensOnDesktop(tester, backend);
          await writeInPullBox(tester, _words);
          await tester.pump(draftPause);
          backend.issueDraftsUnreached = true;
          await pressKey(tester, LogicalKeyboardKey.enter);
          await deliver(tester);
          await closeWindow(tester);

          await _opens(tester, backend);

          expect(
            (
              waits: commentsWaiting(tester).join(' / '),
              rests: _atRestReads(tester),
            ),
            (waits: _words, rests: IssueBox.hint),
          );
        },
      );

      testWidgets(
        "when Post review at its list's foot is tapped, Approve picked and Post review tapped on its sheet, "
        'then your approval goes, with nothing drafted.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await tester.tap(postAtFoot);
          await letPageSettle(tester);

          await tester.tap(inPostSheet(find.text('Approve')));
          await letPageSettle(tester);
          await tester.tap(postOnSheet);
          await letPageSettle(tester);

          expect(
            [
              for (final post in backend.reviewsPosted)
                (post.verdict, post.summary),
            ],
            [(ReviewVerdict.approve, '')],
          );
        },
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, your own as fxschwartz, nothing drafted, "
    'when it opens, '
    "then Post review at its list's foot takes no tap.",
    (tester) async {
      await openReviewOnPhone(tester, answering(login: 'fxschwartz'));

      expect(tester.widget<Button>(postAtFoot).onPressed, isNull);
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, your own as fxschwartz, a comment drafted on its lines, "
    "when Post review at its list's foot is tapped, "
    'then its sheet offers Comment alone.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        answering(
          login: 'fxschwartz',
          thread: [ReviewPage.note, PullReview.lineDrafted],
        ),
      );

      await tester.tap(postAtFoot);
      await letPageSettle(tester);

      expect(
        tester
            .widget<Tabs<ReviewVerdict>>(
              inPostSheet(find.byType(Tabs<ReviewVerdict>)),
            )
            .values,
        [ReviewVerdict.comment],
      );
    },
  );

  testWidgets(
    "Given PR #212's review on the phone, a comment of yours drafted on its lines, "
    'when its Conversation is opened, '
    'then your review says so on a line of its own, Draft comment and Post review together under it (A784).',
    (tester) async {
      await _opens(
        tester,
        answering(thread: [ReviewPage.note, PullReview.lineDrafted]),
      );

      Rect inReviewCard(String words) => tester.getRect(
        find.descendant(
          of: inConversation(find.byType(YourReviewCard)),
          matching: find.text(words),
        ),
      );
      final says = inReviewCard('With 1 comment on its lines');
      final draft = inReviewCard(DraftSummaryButton.label);
      final post = inReviewCard('Post review');
      expect(
        (
          over: says.bottom <= draft.top && says.bottom <= post.top,
          together: draft.overlaps(
            Rect.fromLTRB(draft.left, post.top, draft.right, post.bottom),
          ),
          inOrder: draft.right < post.left,
        ),
        (over: true, together: true, inOrder: true),
      );
    },
  );

  group(
    "Given PR #212's Conversation on the phone, fxschwartz's, your comment Yes, both do. It goes to 2.4 this week. waiting on its card,",
    () {
      late FakeBackend backend;

      setUp(() async {
        backend = answering();
        await backend.replyToIssue(
          ReviewPage.row.project,
          212,
          _words,
          repository: 'acme/rocket-sled',
        );
      });

      Future<void> post(WidgetTester tester) async {
        await tester.tap(postOnCard);
        await letPageSettle(tester);
      }

      testWidgets('when Post reply is tapped on it, '
          'then GitHub gets it once, and it ends the Conversation (A804).', (
        tester,
      ) async {
        await _opens(tester, backend);

        await post(tester);

        expect(
          (
            posted: repliesPosted(backend).join(' / '),
            said: lastSaid(tester),
            waits: commentsWaiting(tester).length,
          ),
          (posted: _words, said: ('you-there', _words), waits: 0),
        );
      });

      testWidgets(
        'when Post reply is tapped on it, GitHub slow to answer, and it is changed to Not yet. on the desktop before the server posts it, '
        'then nothing reaches GitHub, and the card shows it as changed, saying so (A804).',
        (tester) async {
          final held = holdPost(backend);
          await _opens(tester, backend);
          await post(tester);

          await backend.replyToIssue(
            ReviewPage.row.project,
            212,
            'Not yet.',
            repository: 'acme/rocket-sled',
          );
          held.complete();
          await deliver(tester);
          await letPageSettle(tester);

          expect(
            (
              posted: repliesPosted(backend).length,
              waits: commentsWaiting(tester).join(' / '),
              says: find
                  .descendant(
                    of: replyCard,
                    matching: find.text(replyChangedSincePressed),
                  )
                  .evaluate()
                  .length,
            ),
            (posted: 0, waits: 'Not yet.', says: 1),
          );
        },
      );

      testWidgets(
        'when Post reply is tapped on it and GitHub takes it, its answer lost on the way, '
        'then it ends the Conversation once the server finds it there, and GitHub got it once (A804).',
        (tester) async {
          backend.losesIssuePostAnswer = true;
          await _opens(tester, backend);

          await post(tester);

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
    },
  );

  testWidgets(
    "Given Yes, both do. waiting on its card in PR #212's Conversation on the desktop, "
    'when it is edited there to Yes, all three do. and saved, the connection lost right after, and its Conversation opened on the phone, '
    'then it waits as edited, and the box rests empty.',
    (tester) async {
      final backend = answering();
      await _opensOnDesktop(tester, backend);
      await keepInPullBox(tester, 'Yes, both do.');
      Finder inCard(Finder finder) => find.descendant(
        of: inConversation(find.byType(IssueReplyCard)),
        matching: finder,
      );
      await tester.tap(inCard(find.bySemanticsLabel('Edit')));
      await letPageSettle(tester);
      await tester.enterText(
        inCard(find.byType(EditableText)),
        'Yes, all three do.',
      );
      await tester.pump(draftPause);
      backend.issueDraftsUnreached = true;
      await tester.tap(inCard(find.text(DraftInPlace.saveLabel)));
      await deliver(tester);
      await closeWindow(tester);

      await _opens(tester, backend);

      expect(
        (
          waits: commentsWaiting(tester).join(' / '),
          rests: _atRestReads(tester),
        ),
        (waits: 'Yes, all three do.', rests: IssueBox.hint),
      );
    },
  );
}
