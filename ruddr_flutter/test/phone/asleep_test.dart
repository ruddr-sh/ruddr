import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart' show PhoneAppBar;
import 'package:ruddr_flutter/src/shell/pause.dart' show HeldLine;
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../shell/asleep_test.dart' show teamListed;
import '../shell/chat_list_test.dart' show at, listedOrder;
import '../shell/live_terminal_test.dart' show letItDraw;
import '../shell/pause_held_test.dart' show heldLineSaying;
import '../shell/team_test.dart' show rowAvatar, stripAvatarOf;
import '../support/app.dart';
import '../support/asleep.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/motion.dart';
import '../support/overview.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/terminal.dart';
import 'compaction_test.dart' show openOnPhone;
import 'emergency_test.dart' show emergency, onScreen;
import 'project_overview_test.dart' show openOverview;
import 'team_test.dart' show openTeamSheet, sheetTextsOf;

// An agent at rest with no process on the phone (S783, A578), which shows
// what the desktop does.
void main() {
  readsSemantics();

  final now = DateTime(2026, 11, 6, 15, 12);

  group(
    'Given the phone, Observações at rest with no process since a restart, its news at 14:31, Retry fix at rest in its terminal, its news at 14:30, and Home paused by you at 15:10, its news then,',
    () {
      final observacoes = asleep(
        ChatState.observacoes.copyWith(newsAt: at(14, 31)),
      );
      final home = pausedAlone(
        ChatState.home.copyWith(newsAt: at(15, 10)),
        at: at(15, 10),
      );
      final chats = [
        home,
        ChatState.retryFix.copyWith(approvals: const [], newsAt: at(14, 30)),
        observacoes,
      ];

      testWidgets(
        'when the list shows, '
        'then Observações stands by its news with those at rest, and Home last.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(chats: chats, clock: drawingClock(now)),
            clock: drawingClock(now),
          );

          expect(listedOrder(tester), [
            'Observações · field_notebook',
            'Retry fix · pebble_sync',
            'Home · Larch',
          ]);
        },
      );

      testWidgets('when the list shows, '
          "then Observações's face is whole and still, and Home's faded.", (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(
          tester,
          backend: FakeBackend(chats: chats, clock: drawingClock(now)),
          clock: drawingClock(now),
        );

        final (its, homes) = (
          rowAvatar(tester, observacoes),
          rowAvatar(tester, home),
        );
        expect((its.dim, its.working, homes.dim), (false, false, true));
      });
    },
  );

  testWidgets(
    'Given the phone, Observações at rest with no process, and an answer of its agent that came since you saw it, '
    'when the list shows, '
    'then its row wears its dot.',
    (tester) async {
      final observacoes = asleep(
        ChatState.observacoes,
      ).copyWith(seenAt: at(14, 0), forYouAt: at(14, 31));
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [observacoes]),
        clock: drawingClock(now),
      );

      expect(rowAvatar(tester, observacoes).mark, AvatarMark.need);
    },
  );

  testWidgets(
    "Given the phone, Search open, its implementer and its reviewer at rest with no process, and its prototyper paused by you, "
    'when you write @ in its box, '
    'then the two stand Idle in its list as the tester does, and the prototyper Paused.',
    (tester) async {
      await openOnPhone(
        tester,
        FakeBackend(
          chats: [
            TeamOfFive.search,
            pausedAlone(TeamOfFive.prototyper, at: at(14, 10)),
            asleep(TeamOfFive.implementer),
            asleep(TeamOfFive.reviewer),
            TeamOfFive.tester,
          ],
          clock: drawingClock(now),
        ),
        now: now,
        row: 'Search · Larch',
      );

      await writeInComposer(tester, '@');
      await settle(tester);

      expect(teamListed(tester), [
        'prototyper',
        'Paused',
        'implementer',
        'Idle',
        'reviewer',
        'Idle',
        'tester',
        'Idle',
      ]);
    },
  );

  testWidgets(
    "Given the phone, Search's team of five, its implementer and its reviewer at rest with no process, and its prototyper paused by you, "
    "when Search's team sheet opens, "
    'then the two read idle, their faces whole, and the prototyper paused, its face faded.',
    (tester) async {
      setPhoneDrawingSize(tester);

      await openTeamSheet(
        tester,
        row: 'Search · Larch',
        chats: [
          TeamOfFive.search,
          pausedAlone(TeamOfFive.prototyper, at: at(14, 10)),
          asleep(TeamOfFive.implementer),
          asleep(TeamOfFive.reviewer),
          TeamOfFive.tester,
        ],
      );

      expect(
        [
          for (final name in ['implementer', 'reviewer', 'prototyper'])
            (
              name,
              sheetTextsOf(tester, name).contains('idle'),
              sheetTextsOf(tester, name).contains('paused'),
              stripAvatarOf(tester, name).dim,
            ),
        ],
        [
          ('implementer', true, false, false),
          ('reviewer', true, false, false),
          ('prototyper', false, true, true),
        ],
      );
    },
  );

  group('Given the phone, Observações open, at rest with no process,', () {
    final observacoes = asleep(ChatState.observacoes);
    StartsLater server() =>
        StartsLater(chats: [observacoes], clock: drawingClock(now));

    testWidgets('when it opens, '
        "then its app bar's face is whole and still.", (tester) async {
      await openOnPhone(
        tester,
        server(),
        now: now,
        row: 'Observações · field_notebook',
      );

      final face = tester.widget<Avatar>(
        find.descendant(
          of: find.byType(PhoneAppBar),
          matching: find.byType(Avatar),
        ),
      );
      expect((face.dim, face.working), (false, false));
    });

    testWidgets(
      'when its ⋮ is opened, '
      "then it offers Agent's terminal and Pause…, as for any chat at rest.",
      (tester) async {
        await openOnPhone(
          tester,
          server(),
          now: now,
          row: 'Observações · field_notebook',
        );

        await tester.tap(headerMenu);
        await settle(tester);

        expect(menuItem("Agent's terminal"), findsOneWidget);
        expect(menuItem('Pause…'), findsOneWidget);
      },
    );

    testWidgets(
      'when you send it a message, '
      "then the message is sent once, and says its agent resumes and it's sent once that one is ready.",
      (tester) async {
        final backend = server();
        await openOnPhone(
          tester,
          backend,
          now: now,
          row: 'Observações · field_notebook',
        );

        await sendFromComposer(tester, 'Carry on with the counts.');
        await deliver(tester);
        backend.starts(observacoes.id);
        await deliver(tester);
        await settle(tester);

        expect(backend.sent, [(observacoes.id, 'Carry on with the counts.')]);
        expect(
          heldLineSaying(
            "Resuming Observações. This is sent once it's ready. · ",
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you send it a message and its terminal joins, '
      'then the message is in, once, with no line that it paused or resumed.',
      (tester) async {
        final backend = server();
        await openOnPhone(
          tester,
          backend,
          now: now,
          row: 'Observações · field_notebook',
        );

        await sendFromComposer(tester, 'Carry on with the counts.');
        await deliver(tester);
        backend.starts(observacoes.id);
        await deliver(tester);
        await backend.joins(observacoes.id);
        await deliver(tester);
        await settle(tester);

        expect(messageOf('Carry on with the counts.'), findsOneWidget);
        expect(find.byType(HeldLine), findsNothing);
        expect(find.textContaining(RegExp('^(Paused|Resumed)')), findsNothing);
      },
    );

    testWidgets(
      "when you choose Agent's terminal in its ⋮, "
      'then its Resume is asked once, and its terminal says resuming under its name.',
      (tester) async {
        final backend = server();
        await openOnPhone(
          tester,
          backend,
          now: now,
          row: 'Observações · field_notebook',
        );

        await chooseInChatMenu(tester, "Agent's terminal");
        await letItDraw(tester);

        expect(backend.resumes, [observacoes.id]);
        expect(
          onScreen(find.text('Observações · field_notebook · resuming')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when you choose Agent's terminal in its ⋮ and its terminal joins, "
      "then its agent's screen shows, and it says resuming no more.",
      (tester) async {
        final backend = server();
        await openOnPhone(
          tester,
          backend,
          now: now,
          row: 'Observações · field_notebook',
        );

        await chooseInChatMenu(tester, "Agent's terminal");
        backend.screens[observacoes.id] = '❯ ready';
        await backend.joins(observacoes.id);
        await deliver(tester);
        await letItDraw(tester);

        expect(terminalText(tester, emergency), '❯ ready');
        expect(onScreen(find.textContaining('resuming')), findsNothing);
      },
    );
  });

  testWidgets(
    "Given the phone, Retry fix opened over Observações's terminal, and Observações let go of at rest with no process since, "
    'when you go Back to its terminal, '
    'then its Resume is asked once.',
    (tester) async {
      final observacoes = ChatState.observacoes.copyWith(
        agentId: 't4',
        word: 'idle',
      );
      final retryFix = ChatState.retryFix.copyWith(approvals: const []);
      final backend = StartsLater(
        chats: [observacoes, retryFix],
        clock: drawingClock(now),
      );
      await openOnPhone(
        tester,
        backend,
        now: now,
        row: 'Observações · field_notebook',
      );
      await chooseInChatMenu(tester, "Agent's terminal");
      await showChat(tester, retryFix.id);
      backend.chats = [asleep(observacoes), retryFix];
      await deliver(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(emergency, findsOneWidget);
      expect(backend.resumes, [observacoes.id]);
    },
  );

  testWidgets(
    'Given the phone, field_notebook at 14:31, Observações at rest with no process, its last turn over at 14:01, and Contagens paused by you at 14:11, '
    'when its Overview shows, '
    'then Observações says 30 min and never paused, and Contagens paused for 20 min.',
    (tester) async {
      await openOverview(
        tester,
        FakeBackend(
          projects: [Projects.fieldNotebook],
          chats: [
            asleep(ChatState.observacoes).copyWith(turnOverAt: at(14, 1)),
            pausedAlone(ChatState.contagens, at: at(14, 11)),
          ],
        ),
      );

      expect(
        (
          its: rowTexts(tester, 'Observações').contains('30 min'),
          paused: rowTexts(tester, 'Observações').contains('paused'),
          contagens: rowTexts(tester, 'Contagens').contains('20 min'),
        ),
        (its: true, paused: false, contagens: true),
      );
    },
  );

  testWidgets(
    'Given the phone, Search, its prototyper and its tester at work, and its implementer and its reviewer at rest with no process, '
    "when Pause all is tapped at the machine's sheet's foot, "
    'then its sheet asks about the three at work, the two at rest not among its faces.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await showSteps(tester, [
        atWork(TeamOfFive.search),
        atWork(TeamOfFive.prototyper),
        asleep(TeamOfFive.implementer),
        asleep(TeamOfFive.reviewer),
        atWork(TeamOfFive.tester),
      ], backend: PauseStepsPage.backend);
      await openMachineSheet(tester);

      await tester.tap(inMachinePanel(holdButton('Pause all')));
      await settle(tester);

      expect(onSheet('3 agents in 1 chat'), findsOneWidget);
      expect(faceNames(tester), [
        'Search',
        'prototyper · Search',
        'tester · Search',
      ]);
    },
  );

  group(
    "Given the phone, Search's team of five held by Pause all since 15:10, its implementer and its reviewer taken at rest, and the machine's sheet open,",
    () {
      Future<NamesLater> open(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        final backend = await showSteps(
          tester,
          TeamOfFive.heldAt(at(15, 10)),
          backend: NamesLater.new,
        );
        // The foot's line folds open first.
        await settle(tester);
        await openMachineSheet(tester);
        return backend;
      }

      testWidgets(
        'when Resume all is held at its foot and the server has named nobody yet, '
        "then Home's foot says Resuming, with no number.",
        (tester) async {
          await open(tester);

          await pullHold(
            tester,
            inMachinePanel(holdButton('Hold to resume all')),
            kind: PointerDeviceKind.touch,
          );
          await settle(tester);

          expect(onFoot(find.text('Resuming')), findsOneWidget);
          expect(find.textContaining(RegExp(r'\d+ of \d+')), findsNothing);
        },
      );

      testWidgets(
        'when Resume all is held at its foot and the server names the three it brings back, '
        "then Home's foot counts none of three back.",
        (tester) async {
          final backend = await open(tester);

          await pullHold(
            tester,
            inMachinePanel(holdButton('Hold to resume all')),
            kind: PointerDeviceKind.touch,
          );
          backend.names([
            TeamOfFive.search.id,
            TeamOfFive.prototyper.id,
            TeamOfFive.tester.id,
          ]);
          await deliver(tester);
          await settle(tester);

          expect(onFoot(find.text('Resuming · 0 of 3 back')), findsOneWidget);
        },
      );
    },
  );
}
