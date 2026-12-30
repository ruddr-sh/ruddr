import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart' show DraftPlace;
import 'package:ruddr_flutter/src/model/machine.dart' show Machine;
import 'package:ruddr_flutter/src/shell/ask_agent.dart' show reviewAskOf;
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/draft_in_place.dart' show DraftInPlace;
import 'package:ruddr_flutter/src/shell/issue_glance.dart'
    show IssueBox, IssueReplyCard, PostReplyButton;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show BoxSwitch;
import 'package:ruddr_flutter/src/model/pull_request.dart' show IssueReply;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewBox;

import '../support/app.dart' show FakeFrame, deliver, pumpApp, showChat;
import '../support/begun.dart' show heldIn;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/cut_off.dart';
import '../support/fixtures.dart' show ChatState, MadeUp;
import '../support/handed_view.dart' show closeRuddr;
import '../support/issue_threads.dart';
import '../support/issues.dart' show HarborIssues, clickInStart, inStartSheet;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show settle;
import '../support/phone_issues.dart' show openLocalDatabaseOnPhone;
import '../support/pressed.dart';
import '../support/pull_asks.dart';
import '../support/pull_requests.dart' show inIssue;
import '../support/semantics.dart';
import '../support/sign_in.dart' show clickAndSettle;
import 'feedback_test.dart'
    show formFields, inAnswerSheet, openSendFeedback, sendIt, wordsField;

// An ask you give an agent, and an agent's answer you report, are known by the
// id this device keeps of them (A646), so that Ruddr closed before they were
// answered makes no second of either: their words are back in their box, which
// says that your PC may have them, and nothing goes by itself. The phone's:
// `test/phone/pressed_after_restart_test.dart`.

const _ask = 'Read only the tide parser.';
const _words = 'Codex was never asked.';

void main() {
  readsSemantics();

  group(
    "Given Read only the tide parser. given to Docs pass from harbor's PR #5602's row, which the server took, its answer on its way as Ruddr closed,",
    () {
      late FakeBackend server;
      late Asks ruddr;

      setUp(() {
        server = harborOnStudioPc();
        ruddr = Asks(server);
      });

      Future<void> given(WidgetTester tester) async {
        await ruddr.opensAsk(tester);
        await writesAsk(tester, _ask);
        server.answersHeld.add(Completer<void>().future);
        await clickInSheet(tester, 'Docs pass');
        await tester.pump(const Duration(seconds: 2));
        await ruddr.quits(tester);
      }

      testWidgets(
        'when Ruddr starts again, and Ask an agent is opened on the PR, '
        'then its box holds the ask, saying that the PC may have it, and nothing went again.',
        (tester) async {
          await given(tester);

          await ruddr.opensAsk(tester);

          expect(
            (holds: askHolds(tester), asked: askedOf(server).asked),
            (holds: (words: _ask, says: true), asked: 1),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again, and Docs pass is clicked once more, '
        'then it was given the review once.',
        (tester) async {
          await given(tester);

          await ruddr.opensAsk(tester);
          await clickInSheet(tester, 'Docs pass');

          expect(
            (given: server.reviewsGiven.length, sends: askedOf(server)),
            (given: 1, sends: (asked: 2, ids: 1)),
          );
        },
      );

      testWidgets(
        'when Ruddr starts again, and Docs pass is clicked with Read the chart too. in the box, '
        'then it was given both.',
        (tester) async {
          await given(tester);

          await ruddr.opensAsk(tester);
          await writesAsk(tester, 'Read the chart too.');
          await clickInSheet(tester, 'Docs pass');

          expect(
            [for (final (_, _, ask) in server.reviewsGiven) ask],
            [_ask, 'Read the chart too.'],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Read only the tide parser. given to Docs pass from harbor's PR #5602's row, its answer lost, and Read the chart too. written in its place as the sheet closed, "
    'when Ruddr is closed and starts again, and Ask an agent is opened on the PR, '
    'then its box holds Read the chart too., and says nothing of the one before.',
    (tester) async {
      final server = harborOnStudioPc();
      final ruddr = Asks(server);
      await ruddr.opensAsk(tester);
      await writesAsk(tester, _ask);
      server.answersLost.add(Future.value());
      await clickInSheet(tester, 'Docs pass');
      tester.takeException();
      await writesAsk(tester, 'Read the chart too.');
      await pressKey(tester, LogicalKeyboardKey.escape);
      await settle(tester);

      await ruddr.quits(tester);
      await ruddr.opensAsk(tester);

      expect(askHolds(tester), (words: 'Read the chart too.', says: false));
    },
  );

  testWidgets(
    "Given Read only the tide parser. given to Docs pass from harbor's PR #5602's row with the server out of reach, which never got it, and Ruddr closed, "
    'when the server is back, Ruddr starts again, and Docs pass is clicked once more, '
    'then it is given the review once, under the id it had.',
    (tester) async {
      final server = harborOnStudioPc();
      final ruddr = Asks(server);
      await ruddr.opensAsk(tester);
      await writesAsk(tester, _ask);
      cutOff(server);
      await clickInSheet(tester, 'Docs pass');
      tester.takeException();
      await ruddr.quits(tester);

      reachAgain(server);
      await ruddr.opensAsk(tester);
      await clickInSheet(tester, 'Docs pass');

      expect(
        (given: server.reviewsGiven.length, ids: askedOf(server).ids),
        (given: 1, ids: 1),
      );
    },
  );

  testWidgets(
    "Given the ask as it stands on harbor's PR #5602, New reviewer started on it, its answer on its way as Ruddr closed, "
    'when Ruddr starts again, and Start reviewer is clicked once more, '
    'then one reviewer started.',
    (tester) async {
      final server = harborOnStudioPc();
      final ruddr = Asks(server);
      await ruddr.opensAsk(tester);
      server.sendsWait.add(Completer<void>().future);
      await clickInSheet(tester, 'New reviewer');
      await clickInSheet(tester, 'Start reviewer');
      await tester.pump(const Duration(seconds: 2));
      await ruddr.quits(tester);

      await ruddr.opensAsk(tester);
      final words = askHolds(tester).words;
      await clickInSheet(tester, 'New reviewer');
      await clickInSheet(tester, 'Start reviewer');

      expect(
        (
          words: words,
          started: server.reviewersStarted.length,
          ids: askedOf(server).ids,
        ),
        (words: reviewAskOf(HarborAsk.pull.number), started: 1, ids: 1),
      );
    },
  );

  testWidgets(
    "Given the ask as it stands on harbor's PR #5602 given to Docs pass on your PC, which the server took, its answer lost, "
    'when Ruddr starts on another device, and Docs pass is clicked there, '
    'then it was given the review once.',
    (tester) async {
      final server = harborOnStudioPc();
      final here = Asks(server);
      await here.opensAsk(tester);
      final takes = Completer<void>.sync();
      server.answersLost.add(takes.future);
      await clickInSheet(tester, 'Docs pass');
      tester.takeException();
      takes.complete();
      await tester.pump(draftPause);
      await deliver(tester);
      await here.quits(tester);

      final there = Asks(server);
      await there.opensAsk(tester);
      await clickInSheet(tester, 'Docs pass');

      expect(
        (given: server.reviewsGiven.length, ids: askedOf(server).ids),
        (given: 1, ids: 1),
      );
    },
  );

  group("Given Search's reply on screen, and Send feedback's form open on it,", () {
    late FakeBackend server;
    late SendsOnDevice device;

    setUp(() {
      server = FakeBackend(
        chats: [ChatState.search],
        threads: {ChatState.search.id: ChatState.searchThread},
      )..machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');
      device = SendsOnDevice();
    });

    Future<void> opensForm(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: server,
        frame: FakeFrame(),
        overrides: cutOffStart(server, sends: device),
      );
      await showChat(tester, ChatState.search.id);
      await settle(tester);
      await openSendFeedback(tester);
    }

    /// Reports it with [words], and closes Ruddr before the answer comes.
    Future<void> reports(WidgetTester tester, String words) async {
      await opensForm(tester);
      await tester.enterText(wordsField, words);
      await tester.pump();
      server.answersHeld.add(Completer<void>().future);
      await clickAndSettle(tester, sendIt);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
    }

    testWidgets(
      'when Codex was never asked. is reported, Ruddr closed on its answer and started again, and the form opened, '
      'then it holds your words, saying that the PC may have them, and nothing went again.',
      (tester) async {
        await reports(tester, _words);

        await opensForm(tester);

        expect(
          (
            words: formFields(tester).words,
            says: inAnswerSheet(
              find.textContaining(notAnswered),
            ).evaluate().length,
            asked: askedOf(server).asked,
          ),
          (words: _words, says: 1, asked: 1),
        );
      },
    );

    testWidgets(
      'when Codex was never asked. is reported, Ruddr closed on its answer and started again, and Send it is clicked again, '
      'then it is reported once.',
      (tester) async {
        await reports(tester, _words);

        await opensForm(tester);
        await clickAndSettle(tester, sendIt);

        expect(
          (reported: server.answersReported.length, sends: askedOf(server)),
          (reported: 1, sends: (asked: 2, ids: 1)),
        );
      },
    );

    testWidgets(
      'when Codex was never asked. is reported and its answer lost, the words cleared, Ruddr closed and started again, and the form opened, '
      'then it holds no words.',
      (tester) async {
        await opensForm(tester);
        await tester.enterText(wordsField, _words);
        await tester.pump();
        server.answersLost.add(Future.value());
        await clickAndSettle(tester, sendIt);
        tester.takeException();
        await tester.enterText(wordsField, '');
        await tester.pump(draftPause);
        await closeWindow(tester);

        await opensForm(tester);

        expect(formFields(tester).words, '');
      },
    );

    testWidgets(
      'when it is reported with no words, Ruddr closed on its answer and started again, and Send it is clicked again, '
      'then it is reported once.',
      (tester) async {
        await reports(tester, '');

        await opensForm(tester);
        await clickAndSettle(tester, sendIt);

        expect(
          (reported: server.answersReported.length, sends: askedOf(server)),
          (reported: 1, sends: (asked: 2, ids: 1)),
        );
      },
    );
  });

  group("Given harbor's #6150 open, no chat on it,", () {
    const note = 'Say it needs a test of its own.';
    late FakeBackend server;
    late SendsOnDevice device;

    setUp(() {
      server = HarborIssues.backend()
        ..machine = const Machine(host: 'Studio-PC', name: 'Studio-PC');
      device = SendsOnDevice();
    });

    Future<void> opensIssue(WidgetTester tester) => openLocalDatabase(
      tester,
      server,
      overrides: cutOffStart(server, sends: device),
    );

    /// Sends the note from its card, gives it to Release notes, and closes
    /// Ruddr before the answer comes.
    Future<void> givesInMargin(WidgetTester tester) async {
      await sendInMargin(tester, note);
      server.answersHeld.add(Completer<void>().future);
      await clickInStart(tester, HarborAsk.releaseNotes.name);
      await tester.pump(const Duration(seconds: 2));
      await closeWindow(tester);
    }

    /// What the new note's card holds, and how often the margin says to check
    /// the issue first.
    ({String words, int says}) marginHolds(WidgetTester tester) => (
      words: heldIn(tester, marginField),
      says: inMargin(find.textContaining(noteNotAnswered)).evaluate().length,
    );

    testWidgets(
      'when your first note on it is given to Release notes, Ruddr closed on its answer and started again, and the issue opened, '
      'then its box holds the note on Note, saying to check the issue before it goes again.',
      (tester) async {
        await opensIssue(tester);
        await sendNoteInBox(tester, note);
        server.answersHeld.add(Completer<void>().future);
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        await tester.pump(const Duration(seconds: 2));
        await closeWindow(tester);

        await opensIssue(tester);

        expect(
          (
            box: boxShows(tester),
            says: inIssue(
              find.textContaining(noteNotAnswered),
            ).evaluate().length,
          ),
          (box: (on: ReviewBox.note, words: note), says: 1),
        );
      },
    );

    testWidgets(
      "when your first note on socket path is too long, in quayside's comment, is given to Release notes, Ruddr closed on its answer and started again, and the issue opened, "
      'then its card holds the note, saying to check the issue before it goes again.',
      (tester) async {
        await opensIssue(tester);
        await noteOnWords(tester, 'socket path is too long');
        await givesInMargin(tester);

        await opensIssue(tester);

        expect(marginHolds(tester), (words: note, says: 1));
      },
    );

    testWidgets(
      "when your first note on a line of quayside's comment, clicked with Ctrl held, is given to Release notes, Ruddr closed on its answer and started again, and the issue opened, "
      'then its card holds the note, saying to check the issue before it goes again.',
      (tester) async {
        await opensIssue(tester);
        await ctrlClickIssueWords(tester, commentText);
        await givesInMargin(tester);

        await opensIssue(tester);

        expect(marginHolds(tester), (words: note, says: 1));
      },
    );

    testWidgets(
      "when your first note on socket path is too long, in quayside's comment, is given to Release notes, Ruddr closed on its answer as a version before this one, which kept a page's new note in one box, and started again as this one, and the issue opened, "
      'then its card holds the note, saying to check the issue before it goes again.',
      (tester) async {
        await opensIssue(tester);
        await noteOnWords(tester, 'socket path is too long');
        await givesInMargin(tester);
        device.namesBox(DraftPlace.page(FakeBackend.issuePageOf(number)));

        await opensIssue(tester);

        expect(marginHolds(tester), (words: note, says: 1));
      },
    );

    testWidgets(
      'when your first note on it, given to Release notes, never reaches the server, and its words are posted as your reply, Ruddr closed and started again, '
      'then its box holds nothing.',
      (tester) async {
        await opensIssue(tester);
        await sendNoteInBox(tester, note);
        server.answersLost.add(Completer<void>().future);
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        tester.takeException();
        await pressKey(tester, LogicalKeyboardKey.escape);
        await settle(tester);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await tester.tap(inIssue(find.text(PostReplyButton.label)));
        await settle(tester);
        await closeRuddr(tester);

        await opensIssue(tester);

        expect(
          (
            words: boxShows(tester).words,
            replies: repliesWaiting(tester).join(' / '),
          ),
          (words: '', replies: note),
        );
      },
    );

    testWidgets(
      'when your comment is written there and the server has it, it is kept as your reply, Ruddr closed on that and started again, '
      'then its box holds nothing.',
      (tester) async {
        await opensIssue(tester);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await writeInBox(tester, note);
        await tester.pump(draftPause);
        await tester.tap(inIssue(find.text(PostReplyButton.label)));
        await deliver(tester);
        await closeWindow(tester);

        await opensIssue(tester);

        expect(
          (
            words: boxShows(tester).words,
            replies: repliesWaiting(tester).join(' / '),
          ),
          (words: '', replies: note),
        );
      },
    );

    testWidgets(
      'when your comment is kept as your reply there, the connection lost right after, and the issue is opened on the phone, '
      'then the box holds nothing there, and the reply waits (A784).',
      (tester) async {
        await opensIssue(tester);
        await turnBoxTo(tester, BoxSwitch.commentLabel);
        await writeInBox(tester, note);
        await tester.pump(draftPause);
        server.issueDraftsUnreached = true;
        await tester.tap(inIssue(find.text(PostReplyButton.label)));
        await deliver(tester);
        await closeWindow(tester);

        await openLocalDatabaseOnPhone(
          tester,
          server,
          overrides: cutOffStart(server, sends: SendsOnDevice()),
        );

        expect(
          (
            rests: inIssue(find.text(IssueBox.hint)).evaluate().length,
            replies: repliesWaiting(tester).join(' / '),
          ),
          (rests: 1, replies: note),
        );
      },
    );

    testWidgets(
      'when your reply that waits is edited there and saved, the connection lost right after, and the issue is opened on the phone, '
      'then the box holds nothing there, and the reply waits as edited (A784).',
      (tester) async {
        server.tellIssue(
          MadeUp.harbor.id,
          HarborIssues.localDatabaseGlance.replied(
            IssueReply(
              words: 'It needs a test.',
              at: DateTime(2026, 11, 6, 14),
            ),
          ),
        );
        await opensIssue(tester);
        await editReply(tester);
        final card = inIssue(find.byType(IssueReplyCard));
        await tester.enterText(
          find.descendant(of: card, matching: find.byType(EditableText)),
          note,
        );
        await tester.pump(draftPause);
        server.issueDraftsUnreached = true;
        await tester.tap(
          find.descendant(
            of: card,
            matching: find.text(DraftInPlace.saveLabel),
          ),
        );
        await deliver(tester);
        await closeWindow(tester);

        await openLocalDatabaseOnPhone(
          tester,
          server,
          overrides: cutOffStart(server, sends: SendsOnDevice()),
        );

        expect(
          (
            rests: inIssue(find.text(IssueBox.hint)).evaluate().length,
            replies: repliesWaiting(tester).join(' / '),
          ),
          (rests: 1, replies: note),
        );
      },
    );

    testWidgets(
      'when Read only the socket path. is given to Release notes from its Start with the server out of reach, Ruddr closed and started again once it is back, and Release notes clicked in its Start once more, '
      'then it is given the issue once, under the id it had.',
      (tester) async {
        await opensIssue(tester);
        await clickStartInHead(tester);
        await tester.enterText(
          inStartSheet(find.byType(EditableText)),
          'Read only the socket path.',
        );
        await tester.pump();
        cutOff(server);
        await clickInStart(tester, HarborAsk.releaseNotes.name);
        tester.takeException();
        await closeWindow(tester);

        reachAgain(server);
        await opensIssue(tester);
        await clickStartInHead(tester);
        final asks = askInStart(tester);
        await clickInStart(tester, HarborAsk.releaseNotes.name);

        expect(
          (
            asks: asks,
            given: server.issuesGiven.length,
            ids: askedOf(server).ids,
          ),
          (asks: 'Read only the socket path.', given: 1, ids: 1),
        );
      },
    );
  });
}
