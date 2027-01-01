import 'dart:async';

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/waits_for_post.dart' show replyChangedSincePressed;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/draft_in_place.dart' show DraftInPlace;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, PostReplyButton, PostReplySheet;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/shell/review_post.dart' show GoesAs;

import '../support/app.dart' show ctrlEnter, deliver;
import '../support/drafts_in_place.dart' show inDraftBox, writeInDraft;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/motion.dart';
import '../support/pull_asks.dart' show HarborAsk;
import '../support/pull_requests.dart'
    show buttonIn, inIssue, issueView, talkRead;
import '../support/reply_posts.dart';
import 'answer_lost_test.dart' show builds;

// Post reply posts at once (A804; github.md, *Post shows what leaves* and *An
// issue, opened*): on the card a reply waits on and in the box on Comment, with
// no window between; what GitHub refuses stays, saying why; and Enter keeps your
// words there, posting nothing. A pull request's Conversation:
// `pull_comment_test.dart`. The phone's: `test/phone/reply_posts_test.dart`.

const _first = 'First answer.';
const _second = 'Second thought.';
const _fix = 'A fix is on its way.';

/// The issue opened's box.
Finder get _box => inIssue(find.byType(IssueBox));

/// Who said the last thing in the issue opened.
String? _lastSaid(WidgetTester tester) => talkRead(tester, issueView).last.$1;

/// #6150, your login on GitHub [login].
IssueGlance _signedInAs(String login) {
  final issue = HarborIssues.localDatabaseGlance;
  return IssueGlance(
    number: issue.number,
    title: issue.title,
    url: issue.url,
    post: issue.post,
    comments: issue.comments,
    login: login,
  );
}

void main() {
  group(
    "Given harbor's #6150 opened in the Issues' place, your reply First answer. waiting on its card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendReplied(_first));

      Future<void> post(WidgetTester tester) async {
        await tester.tap(postOnCard);
        await settle(tester);
      }

      testWidgets('when it opens, '
          'then its card says it goes as harbor-owner, before Post reply.', (
        tester,
      ) async {
        await openLocalDatabase(tester, backend);

        expect(goesAsIn(tester, replyCard), (
          says: 'As harbor-owner',
          cut: false,
          before: true,
          level: true,
        ));
      });

      testWidgets(
        'when Post reply is clicked on it, '
        'then GitHub gets it once, no window between, and it stands among the comments as yours.',
        (tester) async {
          await openLocalDatabase(tester, backend);

          await post(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              windows: find.byType(PostReplySheet).evaluate().length,
              last: _lastSaid(tester),
              waits: repliesWaiting(tester).length,
            ),
            (posted: _first, windows: 0, last: 'You', waits: 0),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it and GitHub is slow to answer, '
        'then its words hold still, dimmed, and none of its buttons takes a press.',
        (tester) async {
          holdPost(backend);
          await openLocalDatabase(tester, backend);

          await post(tester);

          expect(cardStands(tester, _first), (dimmed: true, presses: ''));
        },
      );

      testWidgets(
        'when Post reply is clicked on it, GitHub slow to answer, the list gone back to and #6150 opened again, '
        'then its words hold still there too.',
        (tester) async {
          holdPost(backend);
          await openLocalDatabase(tester, backend);
          await post(tester);

          await tester.tap(buttonIn(issueView, 'Back to Issues'));
          await settle(tester);
          await tester.tap(issueRow(number));
          await settle(tester);

          expect(cardStands(tester, _first), (dimmed: true, presses: ''));
        },
      );

      testWidgets('when Post reply is clicked on it twice at once, '
          'then GitHub gets it once.', (tester) async {
        await openLocalDatabase(tester, backend);
        final at = tester.getCenter(postOnCard);

        await tester.tapAt(at);
        await tester.tapAt(at);
        await settle(tester);

        expect(repliesPosted(backend), [_first]);
      });

      testWidgets(
        'when Post reply is clicked on it and GitHub refuses it, '
        "then it stays, GitHub's words for why between it and Post reply, which takes a press again.",
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await openLocalDatabase(tester, backend);

          await post(tester);

          final why = tester.getRect(
            find.descendant(
              of: replyCard,
              matching: find.text('Validation Failed: the issue is locked'),
            ),
          );
          final words = tester.getRect(
            find.descendant(of: replyCard, matching: find.text(_first)),
          );
          expect(
            (
              between:
                  words.bottom <= why.top &&
                  why.bottom <= tester.getRect(postOnCard).top,
              stands: cardStands(tester, _first),
              posted: repliesPosted(backend).length,
            ),
            (
              between: true,
              stands: (dimmed: false, presses: 'Edit, Delete, Post reply'),
              posted: 0,
            ),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it, GitHub refuses it, and it is clicked again once GitHub takes it, '
        'then GitHub gets it once, and it stands among the comments.',
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await openLocalDatabase(tester, backend);
          await post(tester);
          backend.issuePostRefusal = null;

          await post(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              waits: repliesWaiting(tester).length,
            ),
            (posted: _first, waits: 0),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked on it, GitHub refuses it, and it is edited to Second thought., "
        'then its card says no more why First answer. did not go.',
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await openLocalDatabase(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              why: find
                  .text('Validation Failed: the issue is locked')
                  .evaluate()
                  .length,
            ),
            (waits: _second, why: 0),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it, GitHub slow to answer, and it is changed to Second thought. on another device meanwhile, '
        'then its card still shows First answer., dimmed (A804).',
        (tester) async {
          holdPost(backend);
          await openLocalDatabase(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          await settle(tester);

          expect(cardStands(tester, _first), (dimmed: true, presses: ''));
        },
      );

      testWidgets(
        "when Post reply is clicked on it, and GitHub takes it, another device's Second thought. waiting there before the server answers the press, "
        'then Second thought. stands on the card as any that waits, its buttons taking a press (A804).',
        (tester) async {
          final answers = holdNext(backend.issuePostAnswersWait);
          await openLocalDatabase(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          await settle(tester);
          answers.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              card: cardStands(tester, _second),
            ),
            (
              posted: _first,
              card: (dimmed: false, presses: 'Edit, Delete, Post reply'),
            ),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it, GitHub refuses it, and it is changed to Second thought. as the server looks whether GitHub has it, '
        'then its card says no why, which was of First answer. (A804).',
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          final looks = holdNext(backend.issuePostSheetsWait);
          await openLocalDatabase(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          looks.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              why: find
                  .text('Validation Failed: the issue is locked')
                  .evaluate()
                  .length,
            ),
            (waits: _second, why: 0),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it and GitHub refuses it, '
        'then the Post, and the look for it after, name harbor-dev/harbor, whichever repository the project reads by then (A804).',
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await openLocalDatabase(tester, backend);

          await post(tester);

          expect(backend.issueReplyCalls, [
            ('post', 'harbor-dev/harbor'),
            ('sheet', 'harbor-dev/harbor'),
          ]);
        },
      );

      testWidgets(
        'when its pencil is clicked, Second thought. written in its place and Save double-clicked, '
        'then it waits as Second thought., and nothing reaches GitHub, Post reply having come under the pointer (A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await tester.tap(buttonIn(replyCard, 'Edit'));
          await settle(tester);
          await writeInDraft(tester, replyCard, _second);

          final save = tester.getCenter(
            inDraftBox(replyCard, find.text(DraftInPlace.saveLabel)),
          );
          await tester.tapAt(save);
          await tester.pump();
          await tester.pump(kDoubleTapTimeout ~/ 2);
          final under =
              takesPress(tester, postOnCard) &&
              tester.getRect(postOnCard).contains(save);
          await tester.tapAt(save);
          await settle(tester);

          expect(
            (
              under: under,
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
            ),
            (under: true, waits: _second, posted: 0),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it, and it is changed to Second thought. on another device before the server posts it, '
        'then nothing reaches GitHub, and the card shows it as changed, saying so.',
        (tester) async {
          final held = holdPost(backend);
          await openLocalDatabase(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              posted: repliesPosted(backend).length,
              waits: repliesWaiting(tester).join(' / '),
              says: find
                  .descendant(
                    of: replyCard,
                    matching: find.text(replyChangedSincePressed),
                  )
                  .evaluate()
                  .length,
            ),
            (posted: 0, waits: _second, says: 1),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked on it and GitHub takes it, its answer lost on the way, "
        'then it stands among the comments once the server finds it there, and GitHub got it once.',
        (tester) async {
          backend.losesIssuePostAnswer = true;
          await openLocalDatabase(tester, backend);

          await post(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              last: _lastSaid(tester),
              waits: repliesWaiting(tester).length,
            ),
            (posted: _first, last: 'You', waits: 0),
          );
        },
      );

      testWidgets(
        "when Post reply is clicked on it and the server's answer is lost on the way, "
        'then it stays, saying that the server did not answer.',
        (tester) async {
          final held = holdPost(backend);
          await openLocalDatabase(tester, backend);
          await post(tester);

          held.completeError(StateError('The connection dropped.'));
          await deliver(tester);
          await settle(tester);

          final reported = tester.takeException();
          expect(
            (
              reported: '$reported',
              says: find
                  .descendant(
                    of: replyCard,
                    matching: find.text("The server didn't answer"),
                  )
                  .evaluate()
                  .length,
              waits: repliesWaiting(tester).join(' / '),
            ),
            (
              reported: 'Bad state: The connection dropped.',
              says: 1,
              waits: _first,
            ),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box, '
        'then the box offers Add to reply in place of Post reply, and names no login (A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);

          await writeInBox(tester, _second);

          expect(
            (
              button: tester.widget<PostReplyButton>(postInBox).adds,
              says: find
                  .descendant(
                    of: postInBox,
                    matching: find.text(PostReplyButton.addLabel),
                  )
                  .evaluate()
                  .length,
              login: drawnOpacityOf(
                tester,
                find.descendant(
                  of: find.byType(IssueBox),
                  matching: find.byType(GoesAs),
                ),
              ),
            ),
            (button: true, says: 1, login: 0.0),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box and Add to reply clicked, '
        'then one reply waits, Second thought. under First answer., nothing on GitHub (A620; A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _second);

          await tester.tap(postInBox);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
              box: boxShows(tester).words,
            ),
            (waits: '$_first\n\n$_second', posted: 0, box: ''),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box and Ctrl+Enter pressed, '
        'then one reply waits, Second thought. under First answer., nothing on GitHub (A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _second);

          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
            ),
            (waits: '$_first\n\n$_second', posted: 0),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box and Enter pressed, '
        'then one reply waits, Second thought. under First answer., nothing on GitHub (A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _second);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
            ),
            (waits: '$_first\n\n$_second', posted: 0),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box and the reply posted from its card, '
        'then the box holds Second thought., and offers Post reply again.',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _second);

          await post(tester);

          expect(
            (
              box: boxShows(tester).words,
              offers: find
                  .descendant(
                    of: postInBox,
                    matching: find.text(PostReplyButton.label),
                  )
                  .evaluate()
                  .length,
            ),
            (box: _second, offers: 1),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box, the reply posted from its card, and Ctrl+Enter pressed at once, GitHub slow to answer, '
        'then the box keeps Second thought., and First answer. waits alone (A804).',
        (tester) async {
          holdPost(backend);
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _second);

          // Before a frame draws the box faded.
          await tester.tap(postOnCard);
          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (
              box: boxShows(tester).words,
              waits: repliesWaiting(tester).join(' / '),
            ),
            (box: _second, waits: _first),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked on it and GitHub is slow to answer, '
        'then midway its words stand between full and dim.',
        (tester) async {
          holdPost(backend);
          await openLocalDatabase(tester, backend);
          double shown() => drawnOpacityOf(
            tester,
            find.descendant(of: replyCard, matching: find.text(_first)),
          );
          final full = shown();

          await tester.tap(postOnCard);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = shown();
          await settle(tester);

          final dim = shown();
          expect(
            (goes: midway < full && midway > dim, ends: dim < full),
            (goes: true, ends: true),
          );
        },
      );

      testWidgets('when Post reply is clicked on it and GitHub refuses it, '
          'then midway its card stands partly open for why.', (tester) async {
        final held = holdPost(backend);
        backend.issuePostRefusal = 'Validation Failed: the issue is locked';
        await openLocalDatabase(tester, backend);
        await post(tester);
        final before = tester.getSize(replyCard).height;

        held.complete();
        final frames = await eachFrame(
          tester,
          motionLimit,
          () => tester.getSize(replyCard).height,
        );
        await settle(tester);

        final open = tester.getSize(replyCard).height;
        expect(
          frames.any((tall) => tall > before + 1 && tall < open - 1),
          isTrue,
          reason: '$frames from $before to $open',
        );
      });
    },
  );

  group(
    "Given harbor's #6150 opened in the Issues' place, Release notes' draft Fixed in the next release. waiting as your reply,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = backendOn()
          ..draftIssueReply(
            MadeUp.harbor.id,
            number,
            'Fixed in the next release.',
            by: HarborAsk.releaseNotes.id,
          ),
      );

      testWidgets(
        'when A fix is on its way. is written in its box and Ctrl+Enter pressed, '
        'then nothing reaches GitHub, neither yours nor the draft, and one reply waits with both (A804).',
        (tester) async {
          await openLocalDatabase(tester, backend);
          await writeInBox(tester, _fix);

          await ctrlEnter(tester);
          await settle(tester);

          expect(
            (
              posted: repliesPosted(backend).length,
              waits: repliesWaiting(tester).join(' / '),
            ),
            (posted: 0, waits: 'Fixed in the next release.\n\n$_fix'),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #6150 opened in the Issues' place, no reply on it, and A fix is on its way. written in its box, on Comment,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendOn());

      Future<void> given(WidgetTester tester) async {
        await openLocalDatabase(tester, backend);
        await writeInBox(tester, _fix);
      }

      testWidgets('when the box is looked at, '
          'then it says that it goes as harbor-owner, before Post reply.', (
        tester,
      ) async {
        await given(tester);

        expect(goesAsIn(tester, _box), (
          says: 'As harbor-owner',
          cut: false,
          before: true,
          level: true,
        ));
      });

      testWidgets('when Post reply is clicked, '
          'then GitHub gets it once, no window between, and none waits.', (
        tester,
      ) async {
        await given(tester);

        await tester.tap(postInBox);
        await settle(tester);

        expect(
          (
            posted: repliesPosted(backend).join(' / '),
            windows: find.byType(PostReplySheet).evaluate().length,
            last: _lastSaid(tester),
            waits: repliesWaiting(tester).length,
            box: boxShows(tester).words,
          ),
          (posted: _fix, windows: 0, last: 'You', waits: 0, box: ''),
        );
      });

      testWidgets(
        'when Post reply is clicked and GitHub refuses it, '
        'then its keep, its Post and the look for it after name harbor-dev/harbor, whichever repository the project reads by then (A804).',
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await given(tester);

          await tester.tap(postInBox);
          await settle(tester);

          expect(backend.issueReplyCalls, [
            ('keep', 'harbor-dev/harbor'),
            ('post', 'harbor-dev/harbor'),
            ('sheet', 'harbor-dev/harbor'),
          ]);
        },
      );

      testWidgets(
        'when Post reply is clicked and the server is slow to keep it, '
        'then it stands dimmed on the card, none of its buttons taking a press (A804).',
        (tester) async {
          holdNext(backend.issueRepliesWait);
          await given(tester);

          await tester.tap(postInBox);
          await settle(tester);

          expect(cardStands(tester, _fix), (dimmed: true, presses: ''));
        },
      );

      testWidgets('when Post reply is clicked and the server does not keep it, '
          'then it is back in the box, no card on the issue (A804).', (
        tester,
      ) async {
        final keeps = holdNext(backend.issueRepliesWait);
        await given(tester);
        await tester.tap(postInBox);
        await settle(tester);

        keeps.completeError(const Refused('The database is locked.'));
        await deliver(tester);
        await settle(tester);

        expect(
          (
            box: boxShows(tester).words,
            waits: repliesWaiting(tester).length,
            posted: repliesPosted(backend).length,
          ),
          (box: _fix, waits: 0, posted: 0),
        );
      });

      testWidgets('when Post reply is clicked twice at once, '
          'then GitHub gets it once.', (tester) async {
        await given(tester);
        final at = tester.getCenter(postInBox);

        await tester.tapAt(at);
        await tester.tapAt(at);
        await settle(tester);

        expect(
          (
            posted: repliesPosted(backend).join(' / '),
            waits: repliesWaiting(tester).length,
          ),
          (posted: _fix, waits: 0),
        );
      });

      testWidgets('when Ctrl+Enter is pressed, '
          'then GitHub gets it once (A701; A804).', (tester) async {
        await given(tester);

        await ctrlEnter(tester);
        await settle(tester);

        expect(repliesPosted(backend), [_fix]);
      });

      testWidgets(
        'when Enter is pressed, '
        'then it waits on its card, and nothing reaches GitHub (A701; A804).',
        (tester) async {
          await given(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
              box: boxShows(tester).words,
            ),
            (waits: _fix, posted: 0, box: ''),
          );
        },
      );

      testWidgets('when Shift+Enter is pressed, '
          'then the box keeps it, none waiting and nothing on GitHub (A804).', (
        tester,
      ) async {
        await given(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester);

        expect(
          (
            box: boxShows(tester).words.trim(),
            waits: repliesWaiting(tester).length,
            posted: repliesPosted(backend).length,
          ),
          (box: _fix, waits: 0, posted: 0),
        );
      });

      testWidgets('when Post reply is clicked and GitHub is slow to answer, '
          'then it holds still on its card, dimmed, the box empty.', (
        tester,
      ) async {
        holdPost(backend);
        await given(tester);

        await tester.tap(postInBox);
        await settle(tester);

        expect(
          (card: cardStands(tester, _fix), box: boxShows(tester).words),
          (card: (dimmed: true, presses: ''), box: ''),
        );
      });

      testWidgets(
        'when Post reply is clicked, GitHub slow to answer, and Second thought. is written in the box and Ctrl+Enter pressed, '
        'then the box keeps Second thought., and GitHub gets A fix is on its way. alone.',
        (tester) async {
          final held = holdPost(backend);
          await given(tester);
          await tester.tap(postInBox);
          await settle(tester);

          await writeInBox(tester, _second);
          await ctrlEnter(tester);
          await settle(tester);
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              box: boxShows(tester).words,
              posted: repliesPosted(backend).join(' / '),
            ),
            (box: _second, posted: _fix),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked and GitHub refuses it, '
        "then it waits on its card with GitHub's words for why, the box empty.",
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await given(tester);

          await tester.tap(postInBox);
          await settle(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              why: find
                  .descendant(
                    of: replyCard,
                    matching: find.text(
                      'Validation Failed: the issue is locked',
                    ),
                  )
                  .evaluate()
                  .length,
              box: boxShows(tester).words,
            ),
            (waits: _fix, why: 1, box: ''),
          );
        },
      );

      testWidgets(
        'when Post reply is clicked and Release notes drafts your reply before the server keeps yours, '
        'then nothing reaches GitHub, and both wait as one reply, saying that it changed.',
        (tester) async {
          final held = Completer<void>();
          addTearDown(() => held.isCompleted ? null : held.complete());
          backend.issueRepliesWait.add(held.future);
          await given(tester);
          await tester.tap(postInBox);
          await tester.pump();

          backend.draftIssueReply(
            MadeUp.harbor.id,
            number,
            'Fixed in the next release.',
            by: HarborAsk.releaseNotes.id,
          );
          held.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (
              posted: repliesPosted(backend).length,
              waits: repliesWaiting(tester).join(' / '),
              says: find.text(replyChangedSincePressed).evaluate().length,
            ),
            (posted: 0, waits: 'Fixed in the next release.\n\n$_fix', says: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, no reply on it, "
    'when a comment that names the chat Docs pass is written in its box and Post reply clicked, '
    "then GitHub gets it by the chat's name alone (L645; A804).",
    (tester) async {
      final backend = backendOn();
      await openLocalDatabase(tester, backend);
      await writeInBox(
        tester,
        'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.',
      );

      await tester.tap(postInBox);
      await settle(tester);

      expect(repliesPosted(backend), ['Ask Docs pass first.']);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in the Issues' place, no reply on it, "
    'when a comment that names the chat Docs pass is posted from its box, and no answer comes to what GitHub gets of it, '
    "then GitHub gets it once, by the chat's name alone, as the server kept it (A804).",
    (tester) async {
      final backend = backendOn();
      loseNext(backend.gitHubWordsWait, count: 2);
      await openLocalDatabase(tester, backend);
      await writeInBox(
        tester,
        'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.',
      );

      await tester.tap(postInBox);
      await settle(tester);

      expect(
        (
          posted: repliesPosted(backend).join(' / '),
          waits: repliesWaiting(tester).length,
        ),
        (posted: 'Ask Docs pass first.', waits: 0),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on a server from before A804, which doesn't say what it kept a reply as, "
    'when a comment that names the chat Docs pass is posted from its box, and no answer comes to what GitHub gets of it, '
    'then nothing reaches GitHub, and it waits on its card, saying that the server did not answer (A804).',
    (tester) async {
      final backend = backendOn()..saysReplyKept = false;
      loseNext(backend.gitHubWordsWait, count: 2);
      await openLocalDatabase(tester, backend);
      await writeInBox(
        tester,
        'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.',
      );

      await tester.tap(postInBox);
      await settle(tester);

      final reported = tester.takeException();
      expect(
        (
          reported: '$reported',
          posted: repliesPosted(backend).length,
          waits: repliesWaiting(tester).join(' / '),
          says: find
              .descendant(
                of: replyCard,
                matching: find.text("The server didn't answer"),
              )
              .evaluate()
              .length,
        ),
        (
          reported: 'Bad state: The connection dropped.',
          posted: 0,
          waits: 'Ask Docs pass first.',
          says: 1,
        ),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on a server from before A804, which doesn't say what it kept a reply as, "
    'when a comment that names the chat Docs pass is posted from its box, the server slow to say what GitHub gets of it, and Second thought. written there meanwhile, '
    'then GitHub gets the comment alone, and the box keeps Second thought., here and for your other devices (A804).',
    (tester) async {
      final backend = backendOn()..saysReplyKept = false;
      final says = holdNext(backend.gitHubWordsWait);
      // Asked by the card that shows it and by its Post.
      backend.gitHubWordsWait.add(says.future);
      await openLocalDatabase(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await writeInBox(
        tester,
        'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.',
      );
      await tester.pump(draftPause);
      await tester.tap(postInBox);
      await settle(tester);

      await writeInBox(tester, _second);
      await tester.pump(draftPause);
      await settle(tester);
      says.complete();
      await deliver(tester);
      await settle(tester);
      // What another device that opens it is told.
      final told = <IssueGlance>[];
      final opens = backend
          .watchIssue(MadeUp.harbor.id, number)
          .listen(told.add);
      addTearDown(opens.cancel);
      await settle(tester);

      expect(
        (
          posted: repliesPosted(backend).join(' / '),
          box: boxShows(tester).words,
          kept: told.lastOrNull?.draft?.text,
        ),
        (posted: 'Ask Docs pass first.', box: _second, kept: _second),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on a server that can't say what GitHub gets of your words, "
    'when a comment that names the chat Docs pass is written in its box and Post reply clicked, '
    'then GitHub gets it as that server keeps it (A804).',
    (tester) async {
      final backend = backendOn()
        ..saysReplyKept = false
        ..lacks.add('projects.gitHubWords');
      final names = 'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.';
      await openLocalDatabase(tester, backend);
      await writeInBox(tester, names);

      await tester.tap(postInBox);
      await settle(tester);

      expect(repliesPosted(backend), [names]);
    },
  );

  testWidgets(
    "Given harbor's #6150 opened on a server from before A784, which keeps what its box held, "
    'when A fix is on its way. is written there and Post reply clicked, '
    'then GitHub gets it once, and the server keeps none of it in the box.',
    (tester) async {
      final backend = backendOn();
      await openLocalDatabase(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 900),
      );
      await writeInBox(tester, _fix);
      await tester.pump(draftPause);

      await tester.tap(postInBox);
      await settle(tester);

      expect(
        (
          posted: repliesPosted(backend).join(' / '),
          kept: backend.issueDraftsWritten.last.$3,
        ),
        (posted: _fix, kept: ''),
      );
    },
  );

  group(
    "Given harbor's #6150 opened in the Issues' place, Release notes on it, and Say it needs a test. written in its box, on Note,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendOn(chat: HarborAsk.releaseNotes.id));

      Future<void> given(WidgetTester tester) async {
        await openLocalDatabase(tester, backend);
        await turnBoxTo(tester, BoxSwitch.noteLabel);
        await writeInBox(tester, 'Say it needs a test.');
      }

      ({int notes, int waits, int posted}) went(WidgetTester tester) => (
        notes: threadOf(backend).length,
        waits: repliesWaiting(tester).length,
        posted: repliesPosted(backend).length,
      );

      testWidgets('when Enter is pressed, '
          'then it is your note, nothing kept or posted for GitHub (A804).', (
        tester,
      ) async {
        await given(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);

        expect(went(tester), (notes: 1, waits: 0, posted: 0));
      });

      testWidgets('when Ctrl+Enter is pressed, '
          'then it is your note, nothing kept or posted for GitHub (A804).', (
        tester,
      ) async {
        await given(tester);

        await ctrlEnter(tester);
        await settle(tester);

        expect(went(tester), (notes: 1, waits: 0, posted: 0));
      });

      testWidgets('when Shift+Enter is pressed, '
          'then the box keeps it, no note sent and nothing for GitHub.', (
        tester,
      ) async {
        await given(tester);

        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await settle(tester);

        expect(
          (went: went(tester), box: boxShows(tester).words.trim()),
          (went: (notes: 0, waits: 0, posted: 0), box: 'Say it needs a test.'),
        );
      });
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in a narrow window, your reply waiting, and your login the-longest-login-that-github-lets-you-have, "
    'when it opens, '
    'then its card cuts your login, Post reply whole beside it (A804).',
    (tester) async {
      final backend = backendOn()
        ..tellIssue(
          MadeUp.harbor.id,
          _signedInAs(
            'the-longest-login-that-github-lets-you-have',
          ).replied(IssueReply(words: _first, at: HarborIssues.drawnAt)),
        );

      await openLocalDatabase(tester, backend, window: const Size(640, 800));

      final card = goesAsIn(tester, replyCard);
      expect(
        (cut: card.cut, before: card.before, level: card.level),
        (cut: true, before: true, level: true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 opened in a narrow window, no reply on it, and your login the-longest-login-that-github-lets-you-have, "
    'when A fix is on its way. is written in its box, '
    'then the box cuts your login, Post reply whole beside it (A804).',
    (tester) async {
      final backend = backendOn()
        ..tellIssue(
          MadeUp.harbor.id,
          _signedInAs('the-longest-login-that-github-lets-you-have'),
        );
      await openLocalDatabase(tester, backend, window: const Size(640, 800));

      await writeInBox(tester, _fix);

      final box = goesAsIn(tester, _box);
      expect(
        (cut: box.cut, before: box.before, level: box.level),
        (cut: true, before: true, level: true),
      );
    },
  );
}
