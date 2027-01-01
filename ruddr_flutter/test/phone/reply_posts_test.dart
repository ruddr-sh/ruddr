import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/waits_for_post.dart' show replyChangedSincePressed;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/pull_request.dart';
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show PostReplyButton, PostReplySheet;

import '../support/app.dart' show ctrlEnter, deliver;
import '../support/fixtures.dart';
import '../support/issue_threads.dart';
import '../support/issues.dart';
import '../support/phone.dart' show narrowPhone;
import '../support/phone_issues.dart';
import '../support/project_terminals.dart' show waitOutMotion;
import '../support/pull_requests.dart' show inIssue, issueView, talkRead;
import '../support/reply_posts.dart';
import '../support/semantics.dart';

// Post reply posts at once on the phone (A804), as on the desktop
// (`test/shell/reply_posts_test.dart`): from the card a reply waits on, and from
// the box in its sheet, with no sheet after it.

const _first = 'First answer.';
const _second = 'Second thought.';
const _fix = 'A fix is on its way.';

/// The words of the box in its sheet.
Finder get _boxWords =>
    find.descendant(of: boxSheet, matching: find.byType(EditableText));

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
  readsSemantics();

  group(
    "Given harbor's #6150 on the phone, your reply First answer. waiting on its card,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendReplied(_first));

      Future<void> post(WidgetTester tester) async {
        await tester.tap(postOnCard);
        await waitOutMotion(tester);
      }

      testWidgets('when it opens, '
          'then its card says it goes as harbor-owner, before Post reply.', (
        tester,
      ) async {
        await openLocalDatabaseOnPhone(tester, backend);

        expect(goesAsIn(tester, replyCard), (
          says: 'As harbor-owner',
          cut: false,
          before: true,
          level: true,
        ));
      });

      testWidgets(
        'when Post reply is tapped on it, '
        'then GitHub gets it once, no sheet between, and it stands among the comments as yours.',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);

          await post(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              sheets: find.byType(PostReplySheet).evaluate().length,
              last: talkRead(tester, issueView).last.$1,
              waits: repliesWaiting(tester).length,
            ),
            (posted: _first, sheets: 0, last: 'You', waits: 0),
          );
        },
      );

      testWidgets('when Post reply is tapped on it twice at once, '
          'then GitHub gets it once.', (tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        final at = tester.getCenter(postOnCard);

        await tester.tapAt(at);
        await tester.tapAt(at);
        await waitOutMotion(tester);

        expect(repliesPosted(backend), [_first]);
      });

      testWidgets(
        'when Post reply is tapped on it and GitHub is slow to answer, '
        'then its words hold still, dimmed, and none of its buttons takes a press.',
        (tester) async {
          holdPost(backend);
          await openLocalDatabaseOnPhone(tester, backend);

          await post(tester);

          expect(cardStands(tester, _first), (dimmed: true, presses: ''));
        },
      );

      testWidgets(
        'when Post reply is tapped on it and GitHub refuses it, '
        "then it stays, GitHub's words for why over Post reply, which takes a press again.",
        (tester) async {
          backend.issuePostRefusal = 'Validation Failed: the issue is locked';
          await openLocalDatabaseOnPhone(tester, backend);

          await post(tester);

          expect(
            (
              over:
                  tester
                      .getBottomLeft(
                        find.descendant(
                          of: replyCard,
                          matching: find.text(
                            'Validation Failed: the issue is locked',
                          ),
                        ),
                      )
                      .dy <=
                  tester.getTopLeft(postOnCard).dy,
              stands: cardStands(tester, _first),
            ),
            (
              over: true,
              stands: (dimmed: false, presses: 'Edit, Delete, Post reply'),
            ),
          );
        },
      );

      testWidgets(
        'when Post reply is tapped on it, and it is changed to Second thought. on the desktop before the server posts it, '
        'then nothing reaches GitHub, and the card shows it as changed, saying so.',
        (tester) async {
          final held = holdPost(backend);
          await openLocalDatabaseOnPhone(tester, backend);
          await post(tester);

          await backend.replyToIssue(MadeUp.harbor.id, number, _second);
          held.complete();
          await deliver(tester);
          await waitOutMotion(tester);

          expect(
            (
              posted: repliesPosted(backend).length,
              waits: repliesWaiting(tester).join(' / '),
              says: inIssue(
                find.text(replyChangedSincePressed),
              ).evaluate().length,
            ),
            (posted: 0, waits: _second, says: 1),
          );
        },
      );

      testWidgets(
        'when Post reply is tapped on it and GitHub takes it, its answer lost on the way, '
        'then it stands among the comments once the server finds it there, and GitHub got it once.',
        (tester) async {
          backend.losesIssuePostAnswer = true;
          await openLocalDatabaseOnPhone(tester, backend);

          await post(tester);

          expect(
            (
              posted: repliesPosted(backend).join(' / '),
              last: talkRead(tester, issueView).last.$1,
              waits: repliesWaiting(tester).length,
            ),
            (posted: _first, last: 'You', waits: 0),
          );
        },
      );

      testWidgets(
        'when Second thought. is written in its box and Ctrl+Enter pressed, '
        'then one reply waits, Second thought. under First answer., nothing on GitHub (A804).',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await openBox(tester);
          await tester.enterText(_boxWords, _second);
          await tester.pump();

          await ctrlEnter(tester);
          await waitOutMotion(tester);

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
        'when Second thought. is written in its box and Add to reply tapped, '
        'then one reply waits with both, nothing on GitHub, and the sheet goes (A804).',
        (tester) async {
          await openLocalDatabaseOnPhone(tester, backend);
          await openBox(tester);
          await tester.enterText(_boxWords, _second);
          await tester.pump();

          await tapInBox(tester, PostReplyButton.addLabel);
          await waitOutMotion(tester);

          expect(
            (
              waits: repliesWaiting(tester).join(' / '),
              posted: repliesPosted(backend).length,
              sheet: boxSheet.evaluate().length,
            ),
            (waits: '$_first\n\n$_second', posted: 0, sheet: 0),
          );
        },
      );
    },
  );

  group(
    "Given harbor's #6150 on the phone, no reply on it, and A fix is on its way. written in its box's sheet, on Comment,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendOn());

      Future<void> given(WidgetTester tester) async {
        await openLocalDatabaseOnPhone(tester, backend);
        await openBox(tester);
        await tester.enterText(_boxWords, _fix);
        await waitOutMotion(tester);
      }

      testWidgets('when the sheet is looked at, '
          'then it says that it goes as harbor-owner, before Post reply.', (
        tester,
      ) async {
        await given(tester);

        expect(goesAsIn(tester, boxSheet), (
          says: 'As harbor-owner',
          cut: false,
          before: true,
          level: true,
        ));
      });

      testWidgets('when Post reply is tapped twice at once, '
          'then GitHub gets it once, and none waits.', (tester) async {
        await given(tester);
        final at = tester.getCenter(postInBox);

        await tester.tapAt(at);
        await tester.tapAt(at);
        await waitOutMotion(tester);

        expect(
          (
            posted: repliesPosted(backend).join(' / '),
            waits: repliesWaiting(tester).length,
          ),
          (posted: _fix, waits: 0),
        );
      });

      testWidgets('when Post reply is tapped and GitHub is slow to answer, '
          'then the sheet goes, and it holds still on its card, dimmed.', (
        tester,
      ) async {
        holdPost(backend);
        await given(tester);

        await tapInBox(tester, PostReplyButton.label);
        await waitOutMotion(tester);

        expect(
          (sheet: boxSheet.evaluate().length, card: cardStands(tester, _fix)),
          (sheet: 0, card: (dimmed: true, presses: '')),
        );
      });

      testWidgets('when Post reply is tapped and GitHub refuses it, '
          "then it waits on its card with GitHub's words for why.", (
        tester,
      ) async {
        backend.issuePostRefusal = 'Validation Failed: the issue is locked';
        await given(tester);

        await tapInBox(tester, PostReplyButton.label);
        await waitOutMotion(tester);

        expect(
          (
            waits: repliesWaiting(tester).join(' / '),
            why: find
                .descendant(
                  of: replyCard,
                  matching: find.text('Validation Failed: the issue is locked'),
                )
                .evaluate()
                .length,
          ),
          (waits: _fix, why: 1),
        );
      });

      testWidgets('when Enter is pressed on a keyboard, '
          'then the sheet stays with it, none waiting and nothing on GitHub.', (
        tester,
      ) async {
        await given(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await waitOutMotion(tester);

        expect(
          (
            box: tester.widget<EditableText>(_boxWords).controller.text.trim(),
            waits: repliesWaiting(tester).length,
            posted: repliesPosted(backend).length,
          ),
          (box: _fix, waits: 0, posted: 0),
        );
      });
    },
  );

  testWidgets(
    "Given harbor's #6150 on the phone, a comment that names the chat Docs pass posted from its box's sheet, and a server from before A804, slow to keep it and to say what GitHub gets of it, "
    'when the sheet is put away and the server answers, '
    'then GitHub gets the comment once, and it stands among the comments as yours (A804).',
    (tester) async {
      final backend = backendOn()..saysReplyKept = false;
      final says = holdNext(backend.gitHubWordsWait);
      // Asked by the card that shows it and by its Post.
      backend.gitHubWordsWait.add(says.future);
      await openLocalDatabaseOnPhone(tester, backend);
      await openBox(tester);
      await tester.enterText(
        _boxWords,
        'Ask @Docs pass (chat ${MadeUp.docsPass.id.value}) first.',
      );
      await waitOutMotion(tester);
      final keeps = holdNext(backend.issueRepliesWait);
      await tester.tap(postInBox);
      await waitOutMotion(tester);

      await tester.tapAt(const Offset(200, 80));
      await waitOutMotion(tester);
      final sheets = boxSheet.evaluate().length;
      keeps.complete();
      says.complete();
      await deliver(tester);
      await waitOutMotion(tester);

      expect(
        (
          sheets: sheets,
          posted: repliesPosted(backend).join(' / '),
          last: talkRead(tester, issueView).last.$1,
        ),
        (sheets: 0, posted: 'Ask Docs pass first.', last: 'You'),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on a phone 360 wide, your reply waiting, and your login the-longest-login-that-github-lets-you-have, "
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

      await openLocalDatabaseOnPhone(tester, backend, size: narrowPhone);

      final card = goesAsIn(tester, replyCard);
      expect(
        (cut: card.cut, before: card.before, level: card.level),
        (cut: true, before: true, level: true),
      );
    },
  );

  testWidgets(
    "Given harbor's #6150 on a phone 360 wide, no reply on it, and your login the-longest-login-that-github-lets-you-have, "
    'when A fix is on its way. is written in its box, '
    'then the sheet cuts your login, Post reply whole beside it (A804).',
    (tester) async {
      final backend = backendOn()
        ..tellIssue(
          MadeUp.harbor.id,
          _signedInAs('the-longest-login-that-github-lets-you-have'),
        );
      await openLocalDatabaseOnPhone(tester, backend, size: narrowPhone);
      await openBox(tester);

      await tester.enterText(_boxWords, _fix);
      await waitOutMotion(tester);

      final box = goesAsIn(tester, boxSheet);
      expect(
        (cut: box.cut, before: box.before, level: box.level),
        (cut: true, before: true, level: true),
      );
    },
  );
}
