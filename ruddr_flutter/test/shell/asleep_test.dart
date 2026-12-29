import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/pause.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart' show AvatarMark;

import '../support/app.dart';
import '../support/asleep.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/mentions.dart';
import '../support/motion.dart';
import '../support/overview.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/semantics.dart';
import '../support/terminal.dart';
import 'chat_list_test.dart' show at, listedOrder;
import 'compaction_test.dart' show openAt;
import 'live_terminal_test.dart' show letItDraw, pressCtrlBackquote, screenView;
import 'pause_all_asks_test.dart' show clickPauseAll;
import 'pause_held_test.dart' show heldLineSaying;
import 'pause_strip_test.dart' show inStripRow, openStripAt;
import 'pause_test.dart' show headerAvatar, pauseButton, pauseIn;
import 'team_test.dart' show rowAvatar, stripAvatarOf;

// An agent at rest that Pause all or a restart ended with nothing under way
// (S783, A578; startup.md, *The agents after a restart*): it reads at rest,
// never Paused, and starts with your message or as its terminal opens.

/// Search's four members in the list @ opened, each with how it stands.
List<String> teamListed(WidgetTester tester) => [
  for (final line in linesListed(tester))
    if (const {
      'prototyper',
      'implementer',
      'reviewer',
      'tester',
      'Idle',
      'Paused',
    }.contains(line))
      line,
];

void main() {
  readsSemantics();

  final now = DateTime(2026, 11, 6, 15, 12);

  group(
    'Given Observações at rest with no process since a restart, its news at 14:31, Retry fix at rest in its terminal, its news at 14:30, and Home paused by you at 15:10, its news then,',
    () {
      final observacoes = asleep(
        ChatState.observacoes.copyWith(newsAt: at(14, 31)),
      );
      final retryFix = ChatState.retryFix.copyWith(
        approvals: const [],
        newsAt: at(14, 30),
      );
      final home = pausedAlone(
        ChatState.home.copyWith(newsAt: at(15, 10)),
        at: at(15, 10),
      );
      StartsLater server() => StartsLater(
        chats: [home, retryFix, observacoes],
        clock: drawingClock(now),
      );

      testWidgets(
        'when the list shows, '
        'then Observações stands by its news with those at rest, and Home last.',
        (tester) async {
          await pumpApp(tester, backend: server(), clock: drawingClock(now));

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
        await pumpApp(tester, backend: server(), clock: drawingClock(now));

        final (its, homes) = (
          rowAvatar(tester, observacoes),
          rowAvatar(tester, home),
        );
        expect((its.dim, its.working, homes.dim), (false, false, true));
      });

      testWidgets('when its agent starts, '
          'then Observações keeps its place and its whole face.', (
        tester,
      ) async {
        final backend = server();
        await pumpApp(tester, backend: backend, clock: drawingClock(now));

        backend.starts(observacoes.id);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(listedOrder(tester).first, 'Observações · field_notebook');
        expect(rowAvatar(tester, observacoes).dim, isFalse);
      });
    },
  );

  testWidgets(
    'Given Observações at rest with no process, and an answer of its agent that came since you saw it, '
    'when the list shows, '
    'then its row wears its dot.',
    (tester) async {
      final observacoes = asleep(
        ChatState.observacoes,
      ).copyWith(seenAt: at(14, 0), forYouAt: at(14, 31));
      await pumpApp(
        tester,
        backend: FakeBackend(chats: [observacoes]),
        clock: drawingClock(now),
      );

      expect(rowAvatar(tester, observacoes).mark, AvatarMark.need);
    },
  );

  group(
    "Given Search's team of five, its implementer and its reviewer at rest with no process, and its prototyper paused by you at 15:10,",
    () {
      final chats = [
        TeamOfFive.search,
        pausedAlone(TeamOfFive.prototyper, at: at(15, 10)),
        asleep(TeamOfFive.implementer),
        asleep(TeamOfFive.reviewer),
        TeamOfFive.tester,
      ];

      testWidgets(
        'when its strip opens, '
        'then the two read idle as the tester does, and the prototyper paused.',
        (tester) async {
          await openStripAt(
            tester,
            FakeBackend(chats: chats, clock: drawingClock(now)),
            now: now,
            chat: TeamOfFive.search.id,
          );

          expect(inStripRow('implementer', 'idle'), findsOneWidget);
          expect(inStripRow('reviewer', 'idle'), findsOneWidget);
          expect(inStripRow('tester', 'idle'), findsOneWidget);
          expect(inStripRow('prototyper', 'paused'), findsOneWidget);
        },
      );

      testWidgets('when its strip opens, '
          "then the two's faces are whole, and the prototyper's faded.", (
        tester,
      ) async {
        await openStripAt(
          tester,
          FakeBackend(chats: chats, clock: drawingClock(now)),
          now: now,
          chat: TeamOfFive.search.id,
        );

        expect(
          [
            for (final name in ['implementer', 'reviewer', 'prototyper'])
              stripAvatarOf(tester, name).dim,
          ],
          [false, false, true],
        );
      });

      testWidgets('when its strip opens, '
          "then the prototyper's row alone says since when it's paused.", (
        tester,
      ) async {
        await openStripAt(
          tester,
          FakeBackend(chats: chats, clock: drawingClock(now)),
          now: now,
          chat: TeamOfFive.search.id,
        );

        final since = find.textContaining('Since ');
        expect(since, findsOneWidget);
        expect(inStripRow('prototyper', 'Since 15:10'), findsOneWidget);
      });

      testWidgets("when the reviewer's agent starts with the strip open, "
          'then the reviewer reads resuming, its face whole.', (tester) async {
        final backend = StartsLater(chats: chats, clock: drawingClock(now));
        await openStripAt(
          tester,
          backend,
          now: now,
          chat: TeamOfFive.search.id,
        );

        backend.starts(TeamOfFive.reviewer.id);
        await deliver(tester);
        await settle(tester);

        expect(inStripRow('reviewer', 'resuming'), findsOneWidget);
        expect(stripAvatarOf(tester, 'reviewer').dim, isFalse);
      });

      testWidgets(
        "when you write @ in Search's box, "
        'then the two stand Idle in its list as the tester does, and the prototyper Paused.',
        (tester) async {
          await openAt(
            tester,
            FakeBackend(chats: chats, clock: drawingClock(now)),
            now: now,
            chat: TeamOfFive.search.id,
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
    },
  );

  group('Given Observações open, at rest with no process,', () {
    final observacoes = asleep(ChatState.observacoes);
    StartsLater server() =>
        StartsLater(chats: [observacoes], clock: drawingClock(now));

    testWidgets('when it shows, '
        "then its header's face is whole and still, and offers Pause.", (
      tester,
    ) async {
      await openAt(tester, server(), now: now, chat: observacoes.id);

      final face = headerAvatar(tester);
      expect((face.dim, face.working), (false, false));
      expect(pauseIn(tester).label, 'Pause Observações');
    });

    testWidgets('when you pause it, '
        'then it reads Paused: its face faded, and Resume offered.', (
      tester,
    ) async {
      await openAt(tester, server(), now: now, chat: observacoes.id);

      await tester.tap(pauseButton);
      await deliver(tester);
      await settle(tester);

      expect(headerAvatar(tester).dim, isTrue);
      expect(pauseIn(tester).label, 'Resume Observações');
    });

    testWidgets(
      'when you send it a message, '
      "then the message is sent once, and says its agent resumes and it's sent once that one is ready.",
      (tester) async {
        final backend = server();
        await openAt(tester, backend, now: now, chat: observacoes.id);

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
        await openAt(tester, backend, now: now, chat: observacoes.id);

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
      "when you choose Agent's terminal in its ⋯, "
      'then its Resume is asked once, and its terminal says resuming by its name.',
      (tester) async {
        final backend = server();
        await openAt(tester, backend, now: now, chat: observacoes.id);

        await chooseInChatMenu(tester, "Agent's terminal");
        await letItDraw(tester);

        expect(backend.resumes, [observacoes.id]);
        expect(
          find.descendant(
            of: screenView,
            matching: find.text('Observações · field_notebook · resuming'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when you press Ctrl+` and its terminal joins, '
        "then its agent's screen shows, and it says resuming no more.", (
      tester,
    ) async {
      final backend = server();
      await openAt(tester, backend, now: now, chat: observacoes.id);

      await pressCtrlBackquote(tester);
      backend.screens[observacoes.id] = '❯ ready';
      await backend.joins(observacoes.id);
      await deliver(tester);
      await letItDraw(tester);

      expect(terminalText(tester, screenView), '❯ ready');
      expect(find.textContaining('resuming'), findsNothing);
    });
  });

  testWidgets(
    'Given Observações open, at rest with no process and starting for your message, '
    "when you choose Agent's terminal in its ⋯, "
    'then its terminal shows, and no other Resume is asked.',
    (tester) async {
      final observacoes = asleep(ChatState.observacoes, resuming: true);
      final backend = StartsLater(
        chats: [observacoes],
        clock: drawingClock(now),
      );
      await openAt(tester, backend, now: now, chat: observacoes.id);

      await chooseInChatMenu(tester, "Agent's terminal");
      await letItDraw(tester);

      expect(find.byType(ScreenView), findsOneWidget);
      expect(backend.resumes, isEmpty);
    },
  );

  testWidgets(
    "Given Observações's terminal open, its agent paused by you and its Resume asked, "
    'when its row says it resumes, '
    'then its terminal says resuming by its name.',
    (tester) async {
      final backend = StartsLater(
        chats: [ChatState.observacoes.copyWith(agentId: 't4', word: 'idle')],
        clock: drawingClock(now),
      );
      await openAt(tester, backend, now: now, chat: ChatState.observacoes.id);
      await chooseInChatMenu(tester, "Agent's terminal");
      await backend.pause(ChatState.observacoes.id);
      await deliver(tester);

      await backend.resume(ChatState.observacoes.id);
      await deliver(tester);

      expect(
        find.descendant(
          of: screenView,
          matching: find.text('Observações · field_notebook · resuming'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given field_notebook at 14:31, Observações at rest with no process, its last turn over at 14:01, and Contagens paused by you at 14:11, '
    'when its Overview shows, '
    'then Observações reads idle for 30 min, and Contagens paused for 20 min.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: [
            asleep(ChatState.observacoes).copyWith(turnOverAt: at(14, 1)),
            pausedAlone(ChatState.contagens, at: at(14, 11)),
          ],
        ),
        clock: drawingClock(at(14, 31)),
      );

      await showProject(tester, Projects.fieldNotebook.id);

      expect(rowTexts(tester, 'Observações'), containsAll(['idle', '30 min']));
      expect(rowTexts(tester, 'Contagens'), containsAll(['paused', '20 min']));
    },
  );

  testWidgets(
    "Given Search, its prototyper and its tester at work, and its implementer and its reviewer at rest with no process, "
    'when Pause all is clicked, '
    'then its sheet asks about the three at work, the two at rest not among its faces.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await showSteps(tester, [
        atWork(TeamOfFive.search),
        atWork(TeamOfFive.prototyper),
        asleep(TeamOfFive.implementer),
        asleep(TeamOfFive.reviewer),
        atWork(TeamOfFive.tester),
      ], backend: PauseStepsPage.backend);

      await clickPauseAll(tester);

      expect(onSheet('3 agents in 1 chat'), findsOneWidget);
      expect(faceNames(tester), [
        'Search',
        'prototyper · Search',
        'tester · Search',
      ]);
    },
  );

  group(
    "Given Search's team of five held by Pause all since 15:10, its implementer and its reviewer taken at rest,",
    () {
      final held = TeamOfFive.heldAt(at(15, 10));
      final starts = [
        TeamOfFive.search.id,
        TeamOfFive.prototyper.id,
        TeamOfFive.tester.id,
      ];

      testWidgets(
        'when Resume all is pulled and the server has named nobody yet, '
        'then the bar says Resuming, with no number.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await showSteps(tester, held, backend: NamesLater.new);

          await pullHold(tester, holdButton('Resume all'));

          expect(barSays('Resuming'), findsOneWidget);
          expect(find.textContaining(RegExp(r'\d+ of \d+')), findsNothing);
        },
      );

      testWidgets(
        'when Resume all is pulled and the server names the three it brings back, '
        'then the bar counts none of three back.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = await showSteps(
            tester,
            held,
            backend: NamesLater.new,
          );

          await pullHold(tester, holdButton('Resume all'));
          backend.names(starts);
          await deliver(tester);

          expect(barSays('Resuming · 0 of 3 back'), findsOneWidget);
        },
      );

      testWidgets(
        "when its sheet's Resume all is held and the server has named nobody yet, "
        'then the sheet goes on to Coming back, with no number.',
        (tester) async {
          setDesktopDrawingSize(tester);
          await showSteps(tester, held, backend: NamesLater.new);
          await tester.tap(barSays('Paused at 15:10 · 5 agents in 1 chat'));
          await opens(tester);

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
          );
          await settle(tester);

          expect(onSheet('Coming back'), findsOneWidget);
          expect(
            sheetWords(tester).where(RegExp(r'\d+ of \d+').hasMatch),
            isEmpty,
          );
        },
      );

      testWidgets(
        "when its sheet's Resume all is held and the server names the three it brings back, "
        'then the sheet counts none of three back, the two at rest not among its faces.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = await showSteps(
            tester,
            held,
            backend: NamesLater.new,
          );
          await tester.tap(barSays('Paused at 15:10 · 5 agents in 1 chat'));
          await opens(tester);

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
          );
          backend.names(starts);
          await deliver(tester);
          await settle(tester);

          expect(countOnSheet(tester), '0 of 3 back');
          expect(faceNames(tester), [
            'Search',
            'prototyper · Search',
            'tester · Search',
          ]);
        },
      );

      testWidgets(
        'when the PC restarts and the two are let go of at rest, their rows saying so before the server names the three others alone, '
        'then the bar counts none of three back, neither of the two as back.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = await showSteps(
            tester,
            held,
            backend: LateReturn.new,
          );

          backend.restarts(at(15, 11));
          backend.chats = [
            for (final chat in held)
              starts.contains(chat.id)
                  ? chat.copyWith(inPauseAll: false, resuming: true)
                  : asleep(chat),
          ];
          await deliver(tester);

          expect(barSays('Resuming · 0 of 3 back'), findsOneWidget);
        },
      );
    },
  );
}
