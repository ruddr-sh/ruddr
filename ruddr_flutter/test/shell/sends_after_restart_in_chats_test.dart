import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/attention.dart' show AttentionPiece;
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/open_chat.dart' show openChatIdProvider;
import 'package:ruddr_flutter/src/widgets/pending_dim.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart' show desktopDrawing;
import '../support/cut_off.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show rowReads;
import '../support/handed_view.dart';
import '../support/issue_threads.dart';
import '../support/motion.dart';
import '../support/noted_lines.dart';
import '../support/phone.dart' show setWindowSize;
import '../support/pull_asks.dart' show HarborAsk;
import '../support/quiet_fixtures.dart' show QuietPage;
import '../support/semantics.dart';
import '../support/state_strip.dart' show inState, letMotionEnd;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/work_fixtures.dart';
import 'answer_lost_test.dart' show askAboutIt, openS25;
import 'file_note_on_its_way_test.dart' as file_note;
import 'files_test.dart' show socketPathRows;
import 'composer_test.dart' show written;
import 'new_chat_acts_test.dart'
    show openNewChat, sendFirst, shownInChatArea, words;
import 'page_notes_test.dart' show drawnAt;
import 'project_code_test.dart' show openCode;
import 'thread_acts_test.dart'
    show resolveTheContext, resolvedLine, startTheThread, threadsOn;

// What you sent in a chat beside its messages, or on a file or an issue,
// with no connection, goes by itself after a restart of the app too (A517;
// chat.md, *Your message shows as you send it*), in the order you made it,
// for a day. `sends_after_restart_test.dart` holds the decisions, the pages
// and the reviews, and `message_goes_again_test.dart` the messages (A515).

void main() {
  readsSemantics();

  group(
    'Given a thread titled "Release notes for round 4" started in Design pages with the server out of reach, and Ruddr closed on it,',
    () {
      late ThreadedBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = Threaded.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> startAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await startTheThread(tester);
        await deliver(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then the thread stands among Design pages' threads.", (
        tester,
      ) async {
        await startAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(threadsOn(tester, 'Release notes for round 4'), hasLength(1));
      });

      testWidgets('when it starts again with the server there, '
          'then the server started the one thread, and it stands once.', (
        tester,
      ) async {
        await startAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          (
            started: [for (final each in backend.threadsStarted) each.topic],
            stands: threadsOn(tester, 'Release notes for round 4').length,
          ).toString(),
          (started: ['Release notes for round 4'], stands: 1).toString(),
        );
      });
    },
  );

  group(
    "Given a thread of Design pages resolved with the server out of reach, and Ruddr closed on it,",
    () {
      late ThreadedBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = Threaded.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> resolveAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await resolveTheContext(tester);
        await deliver(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          'then its line reads Resolved.', (tester) async {
        await resolveAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(resolvedLine, findsOneWidget);
      });

      testWidgets('when it starts again with the server there, '
          'then the server resolved it once.', (tester) async {
        await resolveAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(backend.threadsResolved, [Threaded.context.id]);
      });
    },
  );

  group("Given S25 open in Round 2's state, and the server out of reach,", () {
    late FakeBackend backend;
    late SendsOnDevice sends;

    setUp(() {
      backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chatsAtRest),
      );
      sends = SendsOnDevice();
    });

    Future<void> open(WidgetTester tester) =>
        openS25(tester, backend, overrides: cutOffStart(backend, sends: sends));

    Finder asked() => inState(find.text('Why not first?', findRichText: true));

    testWidgets('when "Why not first?" is asked about it, '
        'then it stands in its thread at once, dimmed as on its way.', (
      tester,
    ) async {
      await open(tester);
      cutOff(backend);

      await askAboutIt(tester, 'Why not first?');
      await letMotionEnd(tester);

      expect(drawnAt(tester, asked()), PendingDim.dim);
    });

    testWidgets(
      'when "Why not first?" is asked about it, and Ruddr closed and started again, '
      'then it still stands in its thread, dimmed as on its way.',
      (tester) async {
        await open(tester);
        cutOff(backend);
        await askAboutIt(tester, 'Why not first?');
        await closeWindow(tester);

        await open(tester);
        await letMotionEnd(tester);

        expect(drawnAt(tester, asked()), PendingDim.dim);
      },
    );

    testWidgets(
      'when "Why not first?" is asked about it, and Ruddr closed and started again with the server there, '
      'then the server took the one question, and its thread shows it once.',
      (tester) async {
        await open(tester);
        cutOff(backend);
        await askAboutIt(tester, 'Why not first?');
        await closeWindow(tester);
        reachAgain(backend);

        await open(tester);
        await letMotionEnd(tester);

        expect(
          (
            taken: [for (final (_, _, entry) in backend.questions) entry.text],
            shown: asked().evaluate().length,
          ).toString(),
          (taken: ['Why not first?'], shown: 1).toString(),
        );
      },
    );
  });

  group(
    'Given a new chat sent its first message with the server out of reach, and Ruddr closed on it,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        setWindowSize(tester, desktopDrawing);
        await pumpApp(
          tester,
          backend: backend,
          frame: FakeFrame(),
          overrides: cutOffStart(backend, sends: sends),
        );
        await showChat(tester, ChatState.search.id);
      }

      Future<void> startAndClose(WidgetTester tester) async {
        setWindowSize(tester, desktopDrawing);
        await openNewChat(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        cutOff(backend);
        await sendFirst(tester);
        await deliver(tester);
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then its row stands among the chats, reading the message.", (
        tester,
      ) async {
        await startAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(rowReads(tester, 'New chat').line, words);
      });

      testWidgets('when it starts again with the server there, '
          'then the server started the one chat, whose row takes its place.', (
        tester,
      ) async {
        await startAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          (
            started: backend.chats.where((chat) => chat.seed == 'as56').length,
            rows: find.byType(ChatRow).evaluate().length,
          ),
          (started: 1, rows: ChatState.atRest.length + 1),
        );
      });
    },
  );

  group(
    'Given a new chat open, its first message sent with the server out of reach, and the power gone at once,',
    () {
      late FakeBackend backend;
      late FakeHandedView kept;
      late SendsOnDevice sends;

      setUp(() {
        backend = FakeBackend(chats: ChatState.atRest, projects: Projects.all);
        kept = FakeHandedView();
        sends = SendsOnDevice();
      });

      Future<void> start(WidgetTester tester) => startRuddr(
        tester,
        backend,
        kept: kept,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> sendAsThePowerGoes(WidgetTester tester) async {
        await start(tester);
        await showChat(tester, ChatState.search.id);
        await tapPlus(tester);
        await settle(tester);
        await letItRest(tester);
        cutOff(backend);
        await sendFirst(tester);
        await closeWindow(tester);
      }

      testWidgets(
        'when it starts again with the server still out of reach, '
        'then it opens on the new chat, its message in its thread, its box empty.',
        (tester) async {
          await sendAsThePowerGoes(tester);

          await start(tester);

          expect(
            (thread: shownInChatArea(words), box: written(tester)),
            (thread: 1, box: ''),
          );
        },
      );

      testWidgets('when it starts again with the server there, '
          'then the chat it started is open, its message in its thread once.', (
        tester,
      ) async {
        await sendAsThePowerGoes(tester);
        reachAgain(backend);

        await start(tester);
        await settle(tester);

        final container = containerOf(tester);
        final before = {for (final chat in ChatState.atRest) chat.id};
        final started = backend.chats
            .map((chat) => chat.id)
            .where((chat) => !before.contains(chat));
        expect(
          (
            open: [container.read(openChatIdProvider)].toString(),
            thread: shownInChatArea(words),
          ),
          (open: [...started].toString(), thread: 1),
        );
      });
    },
  );

  group(
    "Given a note on line 4 of kestrel's socket_path.dart sent with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        );
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) async {
        await startOnKestrel(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await openCode(tester);
        await showFiles(tester);
        await openInTree(tester, socketPathRows);
      }

      Future<void> noteAndClose(WidgetTester tester) async {
        await file_note.openNoteOnLine4(
          tester,
          backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        cutOff(backend);
        await file_note.send(tester, 'Name the session here too.');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then its thread stands on the file's lines.", (tester) async {
        await noteAndClose(tester);

        await open(tester);
        await settle(tester);

        expect(
          find.text('Name the session here too.', findRichText: true),
          findsOneWidget,
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server started the one thread on them.', (tester) async {
        await noteAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(file_note.fileThreads(backend), ['Name the session here too.']);
      });

      testWidgets(
        'when its agent writes two lines at the top of the file, and it starts again with the server there, '
        'then the note went on the same line, 6 now (A617).',
        (tester) async {
          await noteAndClose(tester);
          backend.tellFile(
            CodeFiles.dart(
              CodeFiles.socketPath,
              '// Where hc listens.\n\n${CodeFiles.socketPathText}',
            ),
          );
          reachAgain(backend);

          await open(tester);
          await settle(tester);

          expect(await notedOn(backend, saying: 'Name the session here too.'), (
            line: 6,
            reads: file_note.line4,
          ));
        },
      );
    },
  );

  testWidgets(
    "Given a note on line 4 of kestrel's socket_path.dart, titled Sessions and with Optimizer picked to answer it, sent with the server out of reach, and Ruddr closed on it, "
    "when it starts again with the server there, which refuses it as Optimizer is archived, and a new note is opened on the file's line 4, "
    'then its card holds your words, Sessions, and that Optimizer answers.',
    (tester) async {
      final backend = CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      );
      final sends = SendsOnDevice();
      await file_note.openNoteOnLine4(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await file_note.pickToAnswer(tester, 'Optimizer');
      await tester.enterText(file_note.titleOfNote, 'Sessions');
      await tester.pump();
      cutOff(backend);
      await file_note.send(tester, 'Name the session here too.');
      await closeWindow(tester);

      backend.threadRefusal = 'the chat is archived';
      reachAgain(backend);
      await file_note.openNoteOnLine4(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await settle(tester);

      expect(
        (
          card: file_note.cardReads(tester),
          words: tester.widget<EditableText>(newNoteBox).controller.text,
        ),
        (
          card: (title: 'Sessions', answers: 'Optimizer answers'),
          words: 'Name the session here too.',
        ),
      );
    },
  );

  group(
    "Given \"Say it needs a test of its own.\" noted on harbor's #6150, which Release notes works on, with the server out of reach, and Ruddr closed on it,",
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = backendOn(chat: HarborAsk.releaseNotes.id);
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => openLocalDatabase(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> noteAndClose(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await sendNoteInBox(tester, 'Say it needs a test of its own.');
        await closeWindow(tester);
      }

      testWidgets('when it starts again with the server still out of reach, '
          "then it stands in the issue's margin, its box empty.", (
        tester,
      ) async {
        await noteAndClose(tester);

        await open(tester);
        await tester.tap(threadsInHead);
        await settle(tester);

        expect(
          (
            margin: inMargin(
              find.textContaining(
                'Say it needs a test of its own.',
                findRichText: true,
              ),
            ).evaluate().length,
            box: boxShows(tester).words,
          ),
          (margin: 1, box: ''),
        );
      });

      testWidgets('when it starts again with the server there, '
          'then the server holds the one note, and its box is empty.', (
        tester,
      ) async {
        await noteAndClose(tester);
        reachAgain(backend);

        await open(tester);
        await settle(tester);

        expect(
          (notes: threadOf(backend).length, box: boxShows(tester).words),
          (notes: 1, box: ''),
        );
      });
    },
  );

  testWidgets(
    'Given P8 answered with A, then "Which build is it on?" noted on Observações\'s screen check, with the server out of reach, and Ruddr closed on both, '
    'when it starts again with the server there, '
    'then the server takes the answer, then the note.',
    (tester) async {
      final backend = DecisionsPage.backend();
      final sends = SendsOnDevice();
      Future<void> open() => showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      cutOff(backend);
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);
      await clickFoot(tester, 'Answer A');
      openDecision(tester, DecisionsPage.screenCheck.id);
      await tester.pump();
      await settle(tester);
      await writeInDecision(tester, 'Which build is it on?');
      await clickFoot(tester, 'Send');
      await closeWindow(tester);
      reachAgain(backend);

      await open();
      await settle(tester);

      expect(
        [
          for (final (decision, entry) in backend.decided)
            (decision, entry.kind),
        ],
        [
          (DecisionsPage.p8.id, DecisionEntryKind.answer),
          (DecisionsPage.screenCheck.id, DecisionEntryKind.note),
        ],
      );
    },
  );

  group(
    'Given P8 answered with A and "As today." with the server out of reach, and Ruddr closed on it over a day ago,',
    () {
      late FakeBackend backend;
      late SendsOnDevice sends;

      setUp(() {
        backend = DecisionsPage.backend();
        sends = SendsOnDevice();
      });

      Future<void> open(WidgetTester tester) => showDecision(
        tester,
        backend,
        DecisionsPage.p8.id,
        overrides: cutOffStart(backend, sends: sends),
      );

      Future<void> answerADayAgo(WidgetTester tester) async {
        await open(tester);
        cutOff(backend);
        await tester.tap(inPanel(find.text('Docked, with Pop out')));
        await settle(tester);
        await writeInDecision(tester, 'As today.');
        await clickFoot(tester, 'Answer A');
        await closeWindow(tester);
        sends.waitADay();
        reachAgain(backend);
      }

      ({String box, int answers, int why}) field(WidgetTester tester) => (
        box: tester.widget<EditableText>(decisionWords).controller.text,
        answers: footButton('Answer A').evaluate().length,
        why: inFoot(
          find.text('Not sent · It waited over a day.'),
        ).evaluate().length,
      );

      testWidgets(
        'when it starts again with the server there, '
        "then it doesn't go: A is picked and its words are in the field, saying why.",
        (tester) async {
          await answerADayAgo(tester);

          await open(tester);
          await settle(tester);

          expect(
            (field: field(tester), took: backend.decided.length),
            (field: (box: 'As today.', answers: 1, why: 1), took: 0),
          );
        },
      );

      testWidgets('when it starts again, and closes and starts once more, '
          'then the pick and the words are still in the field.', (
        tester,
      ) async {
        await answerADayAgo(tester);

        await open(tester);
        await settle(tester);
        await closeRuddr(tester);
        await open(tester);
        await settle(tester);

        final (:box, :answers, why: _) = field(tester);
        expect((box, answers), ('As today.', 1));
      });

      testWidgets(
        'when it starts again, and Answer A is clicked, '
        'then the server takes the one answer, and this device keeps nothing of it.',
        (tester) async {
          await answerADayAgo(tester);
          await open(tester);
          await settle(tester);

          await clickFoot(tester, 'Answer A');
          await settle(tester);

          expect(
            (took: backend.decided.length, kept: sends.holds),
            (took: 1, kept: null),
          );
        },
      );
    },
  );

  testWidgets(
    'Given a thread of Design pages resolved with the server out of reach, and Ruddr closed on it over a day ago, '
    'when it starts again with the server there, '
    "then the thread stands open, and the server isn't asked to resolve it.",
    (tester) async {
      final backend = Threaded.backend();
      final sends = SendsOnDevice();
      Future<void> open() => startThreaded(
        tester,
        backend,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open();
      cutOff(backend);
      await resolveTheContext(tester);
      await deliver(tester);
      await closeWindow(tester);
      sends.waitADay();
      reachAgain(backend);

      await open();
      await settle(tester);

      expect(
        (
          resolved: resolvedLine.evaluate().length,
          asked: backend.threadsResolved.length,
          kept: sends.holds,
        ),
        (resolved: 0, asked: 0, kept: null),
      );
    },
  );

  testWidgets(
    "Given Retry fix's Allow? of git push allowed with the server out of reach, and Ruddr closed on it, "
    'when it starts again with the server there, '
    'then the server is given no answer, and the Allow? asks you again.',
    (tester) async {
      final sends = SendsOnDevice();
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.asking),
      );
      Future<void> open() async {
        await pumpApp(
          tester,
          backend: backend,
          overrides: cutOffStart(backend, sends: sends),
        );
        await showChat(tester, FailedState.asking.id);
      }

      final allow = find.descendant(
        of: find.byType(AttentionPiece),
        matching: find.text('Allow'),
      );
      await open();
      // Its answer never reaches the server, nor comes back.
      backend.chatActsAfter = Completer<void>().future;
      cutOff(backend);
      await tester.tap(allow);
      await tester.pump(const Duration(seconds: 5));
      final given = backend.answered.length;
      await closeWindow(tester);
      backend.chatActsAfter = null;
      reachAgain(backend);

      await open();
      await settle(tester);

      expect(
        (again: backend.answered.length - given, asks: allow.evaluate().length),
        (again: 0, asks: 1),
      );
    },
  );

  testWidgets(
    'Given "Which build is it on?" noted on Observações\'s screen check with the server out of reach, and Ruddr closed on it, '
    'when it starts again paired with another computer, '
    'then that computer gets none of it, and this device keeps nothing of it.',
    (tester) async {
      final sends = SendsOnDevice();
      final first = DecisionsPage.backend();
      Future<void> open(FakeBackend backend) => showDecision(
        tester,
        backend,
        DecisionsPage.screenCheck.id,
        overrides: cutOffStart(backend, sends: sends),
      );
      await open(first);
      cutOff(first);
      await writeInDecision(tester, 'Which build is it on?');
      await clickFoot(tester, 'Send');
      final kept = sends.holds != null;
      await closeWindow(tester);
      final other = DecisionsPage.backend()
        ..pairedToken = 'token-of-another-computer';

      await open(other);
      await settle(tester);

      expect(
        (kept: kept, took: other.decided.length, left: sends.holds),
        (kept: true, took: 0, left: null),
      );
    },
  );
}
