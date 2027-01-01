import 'dart:async' show TimeoutException;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show Acts;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show reviewAskOf;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/feedback.dart' show serverOutOfReach;
import 'package:ruddr_flutter/src/shell/post_issue.dart'
    show noAnswerFromServer, noAnswerToPost;
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;
import 'package:ruddr_flutter/src/widgets/first_click.dart' show Clicks;

import '../support/app.dart' show deliver, drawingClock, writeInComposer;
import '../support/cut_off.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/long_lists.dart' show takeListToFoot;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show startOnHarbor;
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/sign_in.dart' show clickAndSettle;
import 'answer_lost_test.dart' show builds, loseNextAnswer;
import 'composer_test.dart' show written;
import 'copy_test.dart' show aMouse;
import 'feedback_test.dart'
    show openChatOn, openSendFeedback, inAnswerSheet, sendIt, wordsField;
import 'on_its_way_test.dart' show send;
import 'page_margin_test.dart' show n4Card;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;
import 'page_resolve_note_test.dart' show resolveOf;
import 'post_issue_test.dart'
    as issue
    show
        fidelity,
        fidelityCard,
        fieldOf,
        kestrelOnGitHub,
        kestrelsNotes,
        openNotes,
        openPost,
        post;
import 'review_github_threads_test.dart'
    show inGitHubCard, openGitHubThread, restOn;
import 'review_pull_test.dart' show yourReviewCard;
import 'staged_test.dart'
    show
        efforts,
        listTimes,
        listed,
        openSearch,
        pressCtrlS,
        restOnTheFirstRow,
        searchStaging,
        serverStages,
        stack,
        tab;

// What you send goes in once (A509; S714): a message you stage, your ask as
// you give a review to a chat or start a reviewer on it, Draft comment on
// your review, an agent's answer you report, a note posted as an issue, and
// Resolve on a page's note and on GitHub's thread each carry their send's
// id, so that one whose answer was lost on the way, sent again, is the one
// the server has. Two sends of yours are two. What goes again by itself says
// On its way where you made it, and what posts on GitHub never does.

/// Search at rest, on a server whose connection can go, its box's changes
/// with it.
CutOffBoxes searchCutOff() => CutOffBoxes(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: ChatState.searchThread},
  clock: drawingClock(),
);

/// Opens Search on [backend], the server at the app's build, and stages
/// [efforts] in it once the connection is gone.
Future<void> stageOutOfReach(WidgetTester tester, CutOffBoxes backend) async {
  await openSearch(
    tester,
    backend,
    words: efforts,
    overrides: cutOffStart(backend, sends: SendsOnDevice()),
  );
  backend.goAway();
  await pressCtrlS(tester);
  await settle(tester);
}

/// How often the server was asked under how many ids.
({int asked, int ids}) sends(FakeBackend backend) => (
  asked: backend.noteSendIds.length,
  ids: backend.noteSendIds.toSet().length,
);

void main() {
  readsSemantics();

  group(
    "Given Search open, its box holding On the picker's card, keep the efforts on one row., the server at the app's build,",
    () {
      testWidgets(
        'when it is staged, its answer lost, and the server then takes it, '
        'then the server stages it once.',
        (tester) async {
          final backend = searchStaging();
          final takes = loseNextAnswer(backend);
          await openSearch(
            tester,
            backend,
            words: efforts,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await pressCtrlS(tester);
          takes.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            [serverStages(backend), sends(backend)],
            [
              [efforts],
              (asked: 2, ids: 1),
            ],
          );
        },
      );

      testWidgets('when it is staged, then written and staged again, '
          'then the server stages it twice.', (tester) async {
        final backend = searchStaging();
        await openSearch(
          tester,
          backend,
          words: efforts,
          overrides: builds(backend, app: 1300, server: 1300),
        );

        await pressCtrlS(tester);
        await deliver(tester);
        await writeInComposer(tester, efforts);
        await pressCtrlS(tester);
        await deliver(tester);

        expect(serverStages(backend), [efforts, efforts]);
      });

      testWidgets(
        'when it is staged, its answer lost, 10 s pass and the pointer rests on the tab, '
        "then its row there says On its way in its time's place.",
        (tester) async {
          final backend = searchStaging();
          loseNextAnswer(backend);
          await openSearch(
            tester,
            backend,
            words: efforts,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await pressCtrlS(tester);
          await tester.pump(Acts.wait);
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(stack));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);

          expect(
            (
              listed: listed(tester).single,
              onItsWay: find.text('On its way').evaluate().length,
              times: listTimes.evaluate().length,
            ),
            (listed: efforts, onItsWay: 1, times: 0),
          );
        },
      );

      testWidgets(
        'when it is staged, its answer lost, and the tab is clicked before the server takes it, '
        'then its words are back in the box, and nothing stays staged.',
        (tester) async {
          final backend = searchStaging();
          final takes = loseNextAnswer(backend);
          await openSearch(
            tester,
            backend,
            words: efforts,
            overrides: builds(backend, app: 1300, server: 1300),
          );

          await pressCtrlS(tester);
          await settle(tester);
          await tester.tap(tab);
          takes.complete();
          await deliver(tester);
          await settle(tester);

          expect(
            (box: written(tester), staged: serverStages(backend).length),
            (box: efforts, staged: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search open, its box holding On the picker's card, keep the efforts on one row., the server older than the app, "
    'when it is staged and its answer lost, '
    'then its words come back into the box, and nothing goes again.',
    (tester) async {
      final backend = searchStaging();
      loseNextAnswer(backend);
      await openSearch(
        tester,
        backend,
        words: efforts,
        overrides: builds(backend, app: 1300, server: 1200),
      );

      await pressCtrlS(tester);
      await settle(tester);
      final error = tester.takeException();

      expect(
        (
          box: written(tester),
          asked: sends(backend).asked,
          lost: error is TimeoutException,
        ),
        (box: efforts, asked: 1, lost: true),
      );
    },
  );

  group(
    "Given Search open, On the picker's card, keep the efforts on one row. staged there with the server out of reach,",
    () {
      late CutOffBoxes backend;

      setUp(() => backend = searchCutOff());

      testWidgets(
        'when B it is. is sent, its Cancel pressed, and the server is back, '
        'then B it is. is in the box and never reached the server, which holds the staged one.',
        (tester) async {
          await stageOutOfReach(tester, backend);

          await send(tester, 'B it is.');
          await tester.tap(find.text('Cancel'));
          await settle(tester);
          await comeBack(tester, backend);

          expect(
            (
              box: written(tester),
              reached: '${backend.reached}',
              staged: '${serverStages(backend)}',
            ),
            (box: 'B it is.', reached: '[]', staged: '[$efforts]'),
          );
        },
      );

      testWidgets('when B it is. is sent, and the server is back, '
          'then B it is. reaches it once, and it holds the staged one.', (
        tester,
      ) async {
        await stageOutOfReach(tester, backend);

        await send(tester, 'B it is.');
        await comeBack(tester, backend);

        expect(
          [backend.reached, serverStages(backend)],
          [
            ['B it is.'],
            [efforts],
          ],
        );
      });

      testWidgets(
        'when Now this. is written in the box, and the server is back, '
        'then the box holds it still, and so does the server, beside the staged one.',
        (tester) async {
          await stageOutOfReach(tester, backend);

          await writeInComposer(tester, 'Now this.');
          await comeBack(tester, backend);
          await tester.pump(draftPause);
          await deliver(tester);

          expect(
            [
              written(tester),
              backend.draftOf(ChatState.search.id)?.text,
              serverStages(backend),
            ],
            [
              'Now this.',
              'Now this.',
              [efforts],
            ],
          );
        },
      );

      testWidgets(
        'when Now this. is written in the box, the draft pause passes, and the server is back, '
        'then the box holds it still, and so does the server, beside the staged one.',
        (tester) async {
          await stageOutOfReach(tester, backend);

          await writeInComposer(tester, 'Now this.');
          await tester.pump(draftPause);
          await deliver(tester);
          tester.takeException();
          await comeBack(tester, backend);

          expect(
            [
              written(tester),
              backend.draftOf(ChatState.search.id)?.text,
              serverStages(backend),
            ],
            [
              'Now this.',
              'Now this.',
              [efforts],
            ],
          );
        },
      );

      testWidgets(
        'when the tab is clicked, Keep them on one row. written in place of what came back, and the server is back, '
        'then the box holds what you wrote, and so does the server, with nothing staged.',
        (tester) async {
          await stageOutOfReach(tester, backend);

          await tester.tap(tab);
          await settle(tester);
          final cameBack = written(tester);
          await writeInComposer(tester, 'Keep them on one row.');
          await comeBack(tester, backend);
          await tester.pump(draftPause);
          await deliver(tester);

          expect(
            [
              cameBack,
              written(tester),
              backend.draftOf(ChatState.search.id)?.text,
              serverStages(backend),
            ],
            [
              efforts,
              'Keep them on one row.',
              'Keep them on one row.',
              <String>[],
            ],
          );
        },
      );

      testWidgets(
        'when Now this. is written in the box, the tab is clicked, and the server is back, '
        'then the staged one is in the box, and Now this. is staged in its place.',
        (tester) async {
          await stageOutOfReach(tester, backend);

          await writeInComposer(tester, 'Now this.');
          await tester.tap(tab);
          await settle(tester);
          await comeBack(tester, backend);
          await tester.pump(draftPause);
          await deliver(tester);

          expect(
            [
              written(tester),
              backend.draftOf(ChatState.search.id)?.text,
              serverStages(backend),
            ],
            [
              efforts,
              efforts,
              ['Now this.'],
            ],
          );
        },
      );

      testWidgets('when it is discarded from the list, and the server is back, '
          'then the server stages nothing, and the box stays empty.', (
        tester,
      ) async {
        await stageOutOfReach(tester, backend);

        await restOnTheFirstRow(tester);
        await tester.tap(find.bySemanticsLabel('Discard it'));
        await settle(tester);
        await comeBack(tester, backend);

        expect([serverStages(backend), written(tester)], [<String>[], '']);
      });
    },
  );

  testWidgets(
    'Given Search open, its box holding Words from the phone, as written there, '
    'when they are staged with the server out of reach, and the server is back, '
    'then they are staged once, and the box stays empty.',
    (tester) async {
      final backend = searchCutOff()
        ..writeDraftElsewhere(ChatState.search.id, 'Words from the phone');
      await openSearch(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: SendsOnDevice()),
      );
      await settle(tester);

      backend.goAway();
      await pressCtrlS(tester);
      await settle(tester);
      await comeBack(tester, backend);
      await tester.pump(draftPause);
      await deliver(tester);

      expect(
        [serverStages(backend), written(tester)],
        [
          ['Words from the phone'],
          '',
        ],
      );
    },
  );

  group(
    "Given Search open, the server within reach, On the picker's card, keep the efforts on one row. staged there, its answer lost twice,",
    () {
      late CutOffBoxes backend;

      setUp(() => backend = searchCutOff()..stagesTooSlow = 2);

      Future<void> staged(WidgetTester tester) async {
        await openSearch(
          tester,
          backend,
          words: efforts,
          overrides: cutOffStart(backend, sends: SendsOnDevice()),
        );
        await pressCtrlS(tester);
        await settle(tester);
      }

      testWidgets('when B it is. is sent, '
          'then it reaches the server at once.', (tester) async {
        await staged(tester);

        await send(tester, 'B it is.');

        expect(backend.reached, ['B it is.']);
      });

      testWidgets(
        'when Now this. is written in the box, '
        'then the server holds it as the draft once the draft pause passed.',
        (tester) async {
          await staged(tester);

          await writeInComposer(tester, 'Now this.');
          await tester.pump(draftPause);
          await deliver(tester);

          expect(backend.draftOf(ChatState.search.id)?.text, 'Now this.');
        },
      );
    },
  );

  group("Given Ask an agent's sheet open on the row of harbor's PR #5602,", () {
    late FakeBackend backend;

    setUp(() => backend = HarborAsk.backend());

    testWidgets(
      'when Docs pass is clicked, its answer lost, and again once the server took it, '
      'then Docs pass is given the review once.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);

        await clickInSheet(tester, 'Docs pass');
        tester.takeException();
        takes.complete();
        await deliver(tester);
        await clickInSheet(tester, 'Docs pass');

        expect(
          (given: backend.reviewsGiven.length, sends: sends(backend)),
          (given: 1, sends: (asked: 2, ids: 1)),
        );
      },
    );

    testWidgets(
      'when Docs pass is clicked, its answer lost, and again with Read only the tide parser. in the box once the server took the first, '
      'then Docs pass is given both.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);

        await clickInSheet(tester, 'Docs pass');
        tester.takeException();
        takes.complete();
        await deliver(tester);
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Read only the tide parser.',
        );
        await tester.pump();
        await clickInSheet(tester, 'Docs pass');

        expect(
          [for (final (_, _, ask) in backend.reviewsGiven) ask],
          [reviewAskOf(HarborAsk.pull.number), 'Read only the tide parser.'],
        );
      },
    );

    testWidgets(
      'when Docs pass is clicked, its answer lost, and again from the sheet closed and opened anew once the server took it, '
      'then Docs pass is given the review once.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);

        await clickInSheet(tester, 'Docs pass');
        tester.takeException();
        takes.complete();
        await deliver(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await askFromRow(tester, HarborAsk.pull.number);
        await clickInSheet(tester, 'Docs pass');

        expect(
          (given: backend.reviewsGiven.length, sends: sends(backend)),
          (given: 1, sends: (asked: 2, ids: 1)),
        );
      },
    );

    testWidgets(
      'when Docs pass is clicked, Undo on its toast is clicked, and Docs pass is asked the same again, '
      'then Docs pass is given the review twice.',
      (tester) async {
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);

        await clickInSheet(tester, 'Docs pass');
        await clickAndSettle(tester, find.text('Undo'));
        await askFromRow(tester, HarborAsk.pull.number);
        await clickInSheet(tester, 'Docs pass');

        expect(
          (given: backend.reviewsGiven.length, sends: sends(backend)),
          (given: 2, sends: (asked: 2, ids: 2)),
        );
      },
    );

    testWidgets(
      'when Start chat is clicked, its answer lost, and again once the server took it, '
      'then one chat starts.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');
        tester.takeException();
        takes.complete();
        await deliver(tester);
        await clickInSheet(tester, 'Start chat');

        expect(
          (started: backend.reviewersStarted.length, sends: sends(backend)),
          (started: 1, sends: (asked: 2, ids: 1)),
        );
      },
    );

    testWidgets(
      'when Start chat is clicked, its answer lost, and again with Read only the tide parser. in the box, '
      'then two chats start.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);
        await clickInSheet(tester, 'New chat');

        await clickInSheet(tester, 'Start chat');
        tester.takeException();
        await tester.enterText(
          inAskSheet(find.byType(EditableText)),
          'Read only the tide parser.',
        );
        await tester.pump();
        await clickInSheet(tester, 'Start chat');
        takes.complete();
        await deliver(tester);

        expect(
          (started: backend.reviewersStarted.length, sends: sends(backend)),
          (started: 2, sends: (asked: 2, ids: 2)),
        );
      },
    );

    testWidgets(
      'when Reviewer is picked and Start reviewer clicked, its answer lost, and again with sol picked on its card, '
      'then one reviewer starts on what its role names, and one on sol.',
      (tester) async {
        final takes = loseNextAnswer(backend);
        await startOnHarbor(tester, backend);
        await askFromRow(tester, HarborAsk.pull.number);
        await clickInSheet(tester, 'New chat');
        await pickRoleInAsk(tester, 'Reviewer');

        await clickInSheet(tester, 'Start reviewer');
        tester.takeException();
        await clickInSheet(tester, 'sol');
        await clickInSheet(tester, 'Start reviewer');
        takes.complete();
        await deliver(tester);

        // The first on its role's own, which nobody picked.
        expect(
          backend.launchedOn,
          unorderedEquals([(null, null), ('sol', 'high')]),
        );
      },
    );
  });

  group(
    "Given PR #212's Conversation at its foot, a comment of your review drafted and no word for the whole of it, the server at the app's build,",
    () {
      late FakeBackend backend;

      Future<void> opened(WidgetTester tester) async {
        await startWithReview(
          tester,
          backend,
          overrides: builds(backend, app: 1300, server: 1300),
        );
        await openReviewExpanded(tester);
        await openConversation(tester);
        await takeListToFoot(tester, conversation);
      }

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, PullReview.lineDrafted],
        ),
      );

      testWidgets(
        'when Draft comment is clicked, its answer lost, and again before the server takes the first, '
        'then its agent is asked once.',
        (tester) async {
          final takes = loseNextAnswer(backend);
          await opened(tester);

          await tester.tap(inConversation(find.text('Draft comment')));
          await letPageSettle(tester);
          await tester.tap(inConversation(find.text('Draft comment')));
          takes.complete();
          await letPageSettle(tester);

          expect(
            (asked: backend.pageNotes.length, sends: sends(backend)),
            (asked: 1, sends: (asked: 2, ids: 1)),
          );
        },
      );

      testWidgets(
        'when Draft comment is clicked, its answer lost, and 10 s pass, '
        'then On its way stands beside it, and it takes no click.',
        (tester) async {
          loseNextAnswer(backend);
          await opened(tester);

          await tester.tap(inConversation(find.text('Draft comment')));
          await tester.pump(Acts.wait);
          await letPageSettle(tester);

          expect(
            (
              onItsWay: yourReviewCard(
                find.text('On its way'),
              ).evaluate().length,
              pressed: tester
                  .widget<Button>(
                    yourReviewCard(
                      find.widgetWithText(Button, 'Draft comment'),
                    ),
                  )
                  .onPressed,
            ),
            (onItsWay: 1, pressed: null),
          );
        },
      );

      testWidgets('when Draft comment is clicked, and again once it was asked, '
          'then its agent is asked twice.', (tester) async {
        await opened(tester);

        await tester.tap(inConversation(find.text('Draft comment')));
        await letPageSettle(tester);
        await tester.tap(inConversation(find.text('Draft comment')));
        await letPageSettle(tester);

        expect(backend.pageNotes.length, 2);
      });
    },
  );

  group(
    "Given Send feedback's form open on Search's reply, Codex was never asked. written in it,",
    () {
      late FakeBackend backend;

      Future<void> opened(WidgetTester tester) async {
        await openChatOn(tester, backend, ChatState.search);
        await openSendFeedback(tester);
        await tester.enterText(wordsField, 'Codex was never asked.');
        await tester.pump();
      }

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search],
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );

      testWidgets(
        'when Send it is clicked, its answer lost, and again once the server took it, '
        'then it is reported once, the form closed.',
        (tester) async {
          await opened(tester);
          final takes = loseNextAnswer(backend);

          await clickAndSettle(tester, sendIt);
          final said = inAnswerSheet(
            find.text(serverOutOfReach),
          ).evaluate().length;
          takes.complete();
          await deliver(tester);
          await clickAndSettle(tester, sendIt);

          expect(
            (
              said: said,
              reported: backend.answersReported.length,
              open: sendIt.evaluate().length,
              sends: sends(backend),
            ),
            (said: 1, reported: 1, open: 0, sends: (asked: 2, ids: 1)),
          );
        },
      );

      testWidgets(
        'when Send it is clicked, its answer lost, and again with Codex was asked twice. in its place, '
        'then both are reported, what you changed among them.',
        (tester) async {
          await opened(tester);
          final takes = loseNextAnswer(backend);

          await clickAndSettle(tester, sendIt);
          takes.complete();
          await deliver(tester);
          await tester.enterText(wordsField, 'Codex was asked twice.');
          await tester.pump();
          await clickAndSettle(tester, sendIt);

          expect(
            [for (final report in backend.answersReported) report.words],
            ['Codex was never asked.', 'Codex was asked twice.'],
          );
        },
      );

      testWidgets(
        'when it is sent, and the same words are sent again from the form opened anew, '
        'then it is reported twice.',
        (tester) async {
          await opened(tester);

          await clickAndSettle(tester, sendIt);
          await openSendFeedback(tester);
          await tester.enterText(wordsField, 'Codex was never asked.');
          await tester.pump();
          await clickAndSettle(tester, sendIt);

          expect(
            [for (final report in backend.answersReported) report.words],
            ['Codex was never asked.', 'Codex was never asked.'],
          );
        },
      );
    },
  );

  group("Given your first note's Post as an issue open in kestrel,", () {
    late FakeBackend backend;

    Future<void> opened(WidgetTester tester, {required int server}) async {
      await issue.openNotes(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: server),
      );
      await issue.openPost(tester, issue.fidelityCard);
    }

    setUp(() => backend = issue.kestrelsNotes(issue.kestrelOnGitHub));

    testWidgets(
      "when Post is clicked and its answer lost, the server at the app's build, "
      'then nothing goes again by itself, and the sheet keeps your words, saying that posting again never makes a second issue.',
      (tester) async {
        await opened(tester, server: 1300);
        loseNextAnswer(backend);

        await tester.tap(issue.post);
        await deliver(tester);
        await settle(tester);
        tester.takeException();

        expect(
          (
            said: find.text(noAnswerToPost).evaluate().length,
            title: tester
                .widget<EditableText>(issue.fieldOf('Title'))
                .controller
                .text,
            asked: sends(backend).asked,
          ),
          (said: 1, title: issue.fidelity.title, asked: 1),
        );
      },
    );

    testWidgets(
      'when Post is clicked and its answer lost, the server older than the app, '
      'then the sheet says that no answer came, and nothing of posting again.',
      (tester) async {
        await opened(tester, server: 1200);
        loseNextAnswer(backend);

        await tester.tap(issue.post);
        await deliver(tester);
        await settle(tester);
        tester.takeException();

        expect(
          [
            find.text(noAnswerFromServer).evaluate().length,
            find.text(noAnswerToPost).evaluate().length,
          ],
          [1, 0],
        );
      },
    );

    testWidgets(
      'when Post is clicked, its answer lost, and again before the server takes the first, '
      'then one issue is made, sent under one id, and the sheet closes.',
      (tester) async {
        await opened(tester, server: 1300);
        final takes = loseNextAnswer(backend);

        await tester.tap(issue.post);
        await deliver(tester);
        tester.takeException();
        // A press at once would be the first's double (L639).
        await tester.pump(Clicks.within);
        await tester.tap(issue.post);
        await deliver(tester);
        takes.complete();
        await deliver(tester);
        await settle(tester);

        expect(
          (
            made: backend.postedIssues.length,
            open: issue.post.evaluate().length,
            sends: sends(backend),
          ),
          (made: 1, open: 0, sends: (asked: 2, ids: 1)),
        );
      },
    );
  });

  testWidgets(
    "Given v1 given the window, its threads beside it, n4 open among your notes, the server at the app's build, "
    "when n4's card is clicked and its Resolve pressed, its answer lost, and the server then takes it, "
    'then n4 is resolved once, sent under one id.',
    (tester) async {
      final backend = marginBackend();
      final takes = loseNextAnswer(backend);
      await startWithPage(
        tester,
        backend,
        marginWeb(),
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await openPageExpanded(tester);
      await openThreads(tester);
      await tester.tap(n4Card);
      await letPageSettle(tester);

      await tester.tap(resolveOf(n4Card));
      takes.complete();
      await letPageSettle(tester);

      expect(
        (resolved: backend.pageNotesResolved.length, sends: sends(backend)),
        (resolved: 1, sends: (asked: 2, ids: 1)),
      );
    },
  );

  testWidgets(
    "Given PR #212's review given the window, tvaldez's thread on GitHub opened, the server at the app's build, "
    'when Resolve here is clicked on its head, its answer lost, and the server then takes it, '
    'then it is resolved here once, sent under one id.',
    (tester) async {
      final backend = PullReview.backend();
      final takes = loseNextAnswer(backend);
      await startWithReview(
        tester,
        backend,
        overrides: builds(backend, app: 1300, server: 1300),
      );
      await openReviewOnFile(tester, 'picker.dart');
      await openGitHubThread(tester);
      await restOn(tester, inGitHubCard(find.text('Lines 42–43')));

      await tester.tap(inGitHubCard(find.bySemanticsLabel('Resolve here')));
      takes.complete();
      await letPageSettle(tester);

      expect(
        (resolved: backend.reviewThreadsResolved.length, sends: sends(backend)),
        (resolved: 1, sends: (asked: 2, ids: 1)),
      );
    },
  );
}
