import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/pause_all.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/pause_steps.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/kept_paint.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/held_fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/system.dart';

// Pause all's sheet on a server that stops each agent at its step (A489;
// design page 119, `#desk-a`, `#desk-go` and `#desk-back`; shell.md, *A
// handbrake, not a button*; handbrake/p1 A, p3 A): a count that only grows,
// every agent as a face, a row for who's still at work, the switch, all
// paused, and the same faces coming back. On a server from before it, the
// sheet is as pause_all_test.dart and resume_all_test.dart have it.

/// Starts the app on the desktop on [chats], on [backend], and holds Pause
/// all for its whole second.
Future<T> pullOnDesktop<T extends FakeBackend>(
  WidgetTester tester,
  List<Chat> chats, {
  required T Function(List<Chat> chats, Clock clock) backend,
}) async {
  setDesktopDrawingSize(tester);
  final made = await showSteps(tester, chats, backend: backend);
  await pullHold(tester, holdButton('Pause all'));
  return made;
}

/// Starts the app on the desktop with every agent paused by Pause all, on a
/// server that brings none back until a test says so.
Future<LateReturn> showPausedOnDesktop(WidgetTester tester) {
  setDesktopDrawingSize(tester);
  return showSteps(tester, PauseStepsPage.paused, backend: LateReturn.new);
}

/// Where each face of the sheet stands, in order.
List<Rect> facesAt(WidgetTester tester) => [
  for (final name in faceNames(tester)) tester.getRect(faceNamed(name)),
];

/// The page's 16 agents as their faces stand, each chat's team beside it, by
/// project.
const pageFaces = [
  'Search',
  'prototyper · Search',
  'implementer · Search',
  'reviewer · Search',
  'Home',
  'Observações',
  'Contagens',
  'implementer · Contagens',
  'reviewer · Contagens',
  'Cadernos',
  'Design pages',
  'Triage',
  'triager · Triage',
  'Retry fix',
  'tester · Retry fix',
  'implementer · Retry fix',
];

/// The page's five at work, in the faces' order.
const pageAtWork = [
  'prototyper · Search',
  'implementer · Contagens',
  'reviewer · Contagens',
  'triager · Triage',
  'tester · Retry fix',
];

void main() {
  group(
    'Given five of sixteen agents at work at 18:42, on a server that stops each at its step,',
    () {
      testWidgets(
        'when Pause all is held its whole second, '
        'then its sheet and the bar count eleven of sixteen stopped, and the sheet says each stops by 18:43 at the latest.',
        (tester) async {
          await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '11 of 16 stopped');
          expect(
            onSheet('Each finishes its current step, by 18:43 at the latest.'),
            findsOneWidget,
          );
          expect(barSays('Pausing · 11 of 16 stopped'), findsOneWidget);
        },
      );

      testWidgets(
        "when Pause all is held its whole second, "
        "then each agent is a face, its chat's team beside it, and only the five at work are lit, each as one at work.",
        (tester) async {
          await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          expect(faceNames(tester), pageFaces);
          expect(litFaces(tester), pageAtWork);
          expect([
            for (final name in pageFaces)
              if (avatarOn(tester, faceNamed(name)).working) name,
          ], pageAtWork);
        },
      );

      testWidgets(
        'when Pause all is held its whole second, '
        'then each of the five has a row with its chat, its step and for how long it has been on it.',
        (tester) async {
          await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          expect(atWorkRows(tester), [
            'prototyper · Search | flutter test test/search | 24 s',
            'implementer · Contagens | Thinking | 3 s',
            'reviewer · Contagens | count_page.dart | lib | 2 s',
            'triager · Triage | gh issue list --label bug | 5 s',
            'tester · Retry fix | dart test | 41 s',
          ]);
        },
      );

      testWidgets('when Pause all is held its whole second, '
          'then the sheet has Cancel and no Pause now.', (tester) async {
        await pullOnDesktop(
          tester,
          PauseStepsPage.running,
          backend: PauseStepsPage.backend,
        );

        expect(onSheet('Cancel'), findsOneWidget);
        expect(onSheet('Pause now'), findsNothing);
      });

      testWidgets(
        "when Pause all is held and then Retry fix's tester stops, "
        'then its face stands dark, its row is gone, and no face has moved.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );
          final before = facesAt(tester);

          backend.turnsEnd(of: {const ChatId(31)});
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(avatarOn(tester, faceNamed('tester · Retry fix')).dim, isTrue);
          expect(rowNamed('tester · Retry fix'), findsNothing);
          expect(facesAt(tester), before);
          expect(countOnSheet(tester), '12 of 16 stopped');
        },
      );

      testWidgets(
        "when Pause all is held, Retry fix's tester stops and half a short motion passes, "
        'then its row is folding away, and its face on its way to dark.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );
          final whole = tester.getSize(rowNamed('tester · Retry fix')).height;

          backend.turnsEnd(of: {const ChatId(31)});
          await deliver(tester);
          await tester.pump(midMotion);

          final row = uncutOf(
            tester,
            rowNamed('tester · Retry fix'),
          ).intersect(tester.getRect(rowNamed('tester · Retry fix'))).height;
          final face = drawnOpacityOf(
            tester,
            find.descendant(
              of: faceNamed('tester · Retry fix'),
              matching: find.byType(KeptPaint),
            ),
          );
          expect(row, inExclusiveRange(0, whole));
          expect(face, inExclusiveRange(0, 1));
        },
      );

      testWidgets(
        'when Pause all is held and a stopped agent reads at work for a moment, '
        'then the sheet and the bar still count it, and its face stays dark with no row.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          await tellRow(
            tester,
            backend,
            ChatState.home.id,
            (chat) => chat.copyWith(
              pausedAt: null,
              pausing: true,
              state: AgentState.working,
            ),
          );

          expect(countOnSheet(tester), '11 of 16 stopped');
          expect(barSays('Pausing · 11 of 16 stopped'), findsOneWidget);
          expect(avatarOn(tester, faceNamed('Home')).dim, isTrue);
          expect(rowNamed('Home'), findsNothing);
        },
      );

      testWidgets(
        'when Pause all is held and you resume a stopped agent by itself, '
        'then the count stays at eleven of sixteen.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          await backend.resume(ChatState.home.id);
          await deliver(tester);

          expect(countOnSheet(tester), '11 of 16 stopped');
        },
      );

      testWidgets(
        'when Pause all is held and an agent still starting joins it, '
        'then the count is of seventeen, and its face stands lit after its project\'s.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          backend.chats = [
            ...backend.chats,
            Chat(
              id: const ChatId(90),
              name: 'Late one',
              project: Projects.pebbleSync.name,
              projectId: Projects.pebbleSync.id,
              agentId: 't90',
              pausing: true,
              inPauseAll: true,
            ),
          ];
          await deliver(tester);

          expect(countOnSheet(tester), '11 of 17 stopped');
          expect(faceNames(tester), [...pageFaces, 'Late one']);
          expect(avatarOn(tester, faceNamed('Late one')).dim, isFalse);
        },
      );

      testWidgets(
        'when Pause all is held and every agent has stopped, '
        'then the sheet stays at All paused, every face dark, with Close and Resume all.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );

          backend.turnsEnd();
          await deliver(tester);
          await settle(tester);

          expect(onSheet('All paused'), findsOneWidget);
          expect(countOnSheet(tester), '16 of 16 stopped');
          expect(
            onSheet('Every session is kept, and nothing is running.'),
            findsOneWidget,
          );
          expect(litFaces(tester), isEmpty);
          expect(atWorkRows(tester), isEmpty);
          expect(onSheet('Close'), findsOneWidget);
          expect(
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Pause all is held, its sheet closed with Escape, Retry fix's tester stops and the bar's Pausing is clicked, "
        'then the sheet opens again at Pausing all, counting twelve of sixteen.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: PauseStepsPage.backend,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await opens(tester);
          backend.turnsEnd(of: {const ChatId(31)});
          await deliver(tester);

          await tester.tap(barSays('Pausing · 12 of 16 stopped'));
          await opens(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '12 of 16 stopped');
        },
      );

      testWidgets(
        'when Pause all is held and Cancel clicked, '
        'then Resume all is asked once, and the sheet goes, still at Pausing all on its way.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: LateReturn.new,
          );

          await tester.tap(onSheet('Cancel'));
          await tester.pump();
          await tester.pump(midMotion);
          final going = (
            title: onSheet('Pausing all').evaluate().length,
            count: countOnSheet(tester),
          );
          await opens(tester);

          expect(going, (title: 1, count: '11 of 16 stopped'));
          expect(backend.resumeAlls, 1);
          expect(pausingSheet, findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and five of sixteen agents at work, on a server that stops each at its step, Pause all held, '
    "when Retry fix's tester stops and a frame passes, "
    'then its row is gone, and its face dark at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = await pullOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: PauseStepsPage.backend,
      );

      backend.turnsEnd(of: {const ChatId(31)});
      await deliver(tester);
      await tester.pump();

      expect(rowNamed('tester · Retry fix'), findsNothing);
      expect(avatarOn(tester, faceNamed('tester · Retry fix')).dim, isTrue);
      expect(moving(tester), isFalse);
    },
  );

  testWidgets(
    'Given five of sixteen agents at work, on a server that stops each at its step, and the window away, '
    'when Pause all is held its whole second, '
    "then the ring of the first face at work stands whole, and so does its row's.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final frame = FakeFrame();
      await showPauseAll(
        tester,
        [
          for (final chat in PauseStepsPage.running)
            chat.id == ChatState.search.id
                ? chat.copyWith(state: AgentState.working, word: 'working')
                : chat,
        ],
        backend: PauseStepsPage.backend,
        frame: frame,
      );
      frame.focused.value = false;
      await tester.pump();

      await pullHold(tester, holdButton('Pause all'));

      bool whole(Finder held) {
        final face = find.descendant(of: held, matching: find.byType(Avatar));
        final drawn = tester.getRect(face).inflate(Avatar.reach);
        return uncutOf(tester, face).intersect(drawn) == drawn;
      }

      expect(whole(faceNamed('Search')), isTrue);
      expect(whole(rowNamed('Search')), isTrue);
    },
  );

  testWidgets(
    'Given every agent at rest, on a server that stops each at its step, '
    'when Pause all is held its whole second, '
    'then its sheet opens at All paused, as nothing was running.',
    (tester) async {
      await pullOnDesktop(
        tester,
        PauseStepsPage.atRest,
        backend: PauseStepsPage.backend,
      );

      expect(onSheet('All paused'), findsOneWidget);
      expect(countOnSheet(tester), '16 of 16 stopped');
    },
  );

  testWidgets(
    "Given Search's coordinator compacting for a minute and every other agent at rest, on a server that stops each at its step, "
    'when Pause all is held its whole second, '
    'then its row says Compacting, and for how long.',
    (tester) async {
      await pullOnDesktop(tester, [
        for (final chat in PauseStepsPage.atRest)
          chat.id == ChatState.search.id
              ? chat.copyWith(compactingSince: PauseStepsPage.reads(60))
              : chat,
      ], backend: PauseStepsPage.backend);

      expect(atWorkRows(tester), ['Search | Compacting | 1:00']);
    },
  );

  testWidgets(
    'Given two agents at work, one on a call and one thinking, on a server that says since when for neither, '
    'when Pause all is held its whole second, '
    "then the call's row counts from its own start, and the other's has no time.",
    (tester) async {
      await pullOnDesktop(tester, [
        for (final chat in PauseStepsPage.atRest)
          if (chat.id == ChatState.search.id)
            chat.copyWith(
              state: AgentState.working,
              step: StepCall(
                ToolCall(
                  id: 'call',
                  at: PauseStepsPage.reads(9),
                  name: 'Bash',
                  kind: ToolKind.run,
                  summary: 'dart analyze',
                  summaryCode: true,
                ),
              ),
            )
          else if (chat.id == ChatState.home.id)
            chat.copyWith(state: AgentState.working, step: const StepThinking())
          else
            chat,
      ], backend: PauseStepsPage.backend);

      expect(atWorkRows(tester), [
        'Search | dart analyze | 9 s',
        'Home | Thinking',
      ]);
    },
  );

  testWidgets(
    'Given two agents at work, each at the call that started a subagent, one with one at work and one with two, '
    'when Pause all is held its whole second, '
    "then the first's row says that call's own words, and the second's 2 subagents at work (held/p2 A).",
    (tester) async {
      await pullOnDesktop(tester, [
        for (final chat in PauseStepsPage.atRest)
          if (chat.id == ChatState.search.id)
            chat.copyWith(
              state: AgentState.working,
              step: HeldPage.starts(HeldPage.map),
              background: BackgroundRuns([HeldPage.map]),
            )
          else if (chat.id == ChatState.home.id)
            chat.copyWith(
              state: AgentState.working,
              step: HeldPage.starts(HeldPage.styles),
              background: BackgroundRuns([HeldPage.map, HeldPage.styles]),
            )
          else
            chat,
      ], backend: PauseStepsPage.backend);

      expect(
        [
          for (final row in atWorkRows(tester)) [...row.split(' | ').take(2)],
        ],
        [
          ['Search', 'Map the review pane as built'],
          ['Home', '2 subagents at work'],
        ],
      );
    },
  );

  testWidgets(
    'Given sixteen agents paused by a Pause all this app saw, on a server that stops each at its step, '
    'when the server tells another pull, five of them at work again, '
    'then the bar counts eleven of sixteen stopped, not the last pull\'s sixteen.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = await showSteps(
        tester,
        PauseStepsPage.paused,
        backend: PauseStepsPage.backend,
      );

      backend.pauseAllTold = PauseStepsPage.told.pausing(
        stopsBy: PauseStepsPage.drawnAt.add(const Duration(hours: 1)),
      );
      backend.chats = [
        for (final chat in PauseStepsPage.running)
          chat.state == AgentState.working
              ? chat.copyWith(pausing: true, inPauseAll: true)
              : chat.copyWith(
                  agentId: null,
                  pausedAt: PauseStepsPage.drawnAt,
                  inPauseAll: true,
                ),
      ];
      await deliver(tester);

      expect(barSays('Pausing · 11 of 16 stopped'), findsOneWidget);
    },
  );

  group(
    'Given every agent paused by Pause all, on a server that stops each at its step and brings none back yet,',
    () {
      testWidgets("when the bar's Paused is clicked, "
          'then the sheet opens at All paused, with its switch.', (
        tester,
      ) async {
        await showPausedOnDesktop(tester);

        await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
        await opens(tester);

        expect(onSheet('All paused'), findsOneWidget);
        expect(resumesSwitch, findsOneWidget);
      });

      testWidgets(
        "when the sheet's Resume all is held its whole second, "
        'then the sheet goes on to Coming back, every face dark, none of sixteen back, with no switch.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
          await opens(tester);

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
          );
          await settle(tester);

          expect(backend.resumeAlls, 1);
          expect(onSheet('Coming back'), findsOneWidget);
          expect(countOnSheet(tester), '0 of 16 back');
          expect(onSheet('Each resumes where it stopped.'), findsOneWidget);
          expect(litFaces(tester), isEmpty);
          expect(resumesSwitch, findsNothing);
        },
      );

      testWidgets(
        "when the bar's Resume all is held and seven agents come back, "
        'then their faces alone stand lit, in the places all sixteen had, and the sheet and the bar count seven of sixteen back.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await pullHold(tester, holdButton('Resume all'));
          final before = facesAt(tester);

          backend.comeBack(PauseStepsPage.paused, back: PauseStepsPage.back);
          await deliver(tester);
          await settle(tester);

          expect(litFaces(tester), [
            'Search',
            'implementer · Search',
            'reviewer · Search',
            'Home',
            'Observações',
            'Contagens',
            'Design pages',
          ]);
          expect(facesAt(tester), before);
          expect(countOnSheet(tester), '7 of 16 back');
          expect(barSays('Resuming · 7 of 16 back'), findsOneWidget);
        },
      );

      testWidgets(
        "when the bar's Resume all is held, seven agents come back and one of them reads paused for a moment, "
        'then the sheet still counts seven of sixteen back.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await pullHold(tester, holdButton('Resume all'));
          backend.comeBack(PauseStepsPage.paused, back: PauseStepsPage.back);
          await deliver(tester);

          await tellRow(
            tester,
            backend,
            ChatState.home.id,
            (chat) => chat.copyWith(pausedAt: PauseStepsPage.drawnAt),
          );

          expect(countOnSheet(tester), '7 of 16 back');
        },
      );

      testWidgets(
        "when the bar's Resume all is held and every agent comes back, "
        'then the sheet goes, counting all sixteen on its way, and Pause all stands in the bar again.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await pullHold(tester, holdButton('Resume all'));

          backend.comeBack(
            PauseStepsPage.paused,
            back: {for (final chat in PauseStepsPage.paused) chat.id},
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final going = countOnSheet(tester);
          await settle(tester);

          expect(going, '16 of 16 back');
          expect(pausingSheet, findsNothing);
          expect(holdButton('Pause all'), findsOneWidget);
        },
      );

      testWidgets(
        "when the bar's Resume all is held, all but one agent come back and the server says that one can't, "
        'then the sheet goes, and the bar says that one is paused.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await pullHold(tester, holdButton('Resume all'));

          backend.chats = [
            for (final chat in returnedOf(
              PauseStepsPage.paused,
              back: {for (final chat in PauseStepsPage.paused) chat.id},
            ))
              chat.id == ChatState.home.id
                  ? chat.copyWith(
                      agentId: null,
                      pausedAt: PauseStepsPage.drawnAt,
                      inPauseAll: true,
                    )
                  : chat,
          ];
          backend.pauseAllTold = PauseStepsPage.told;
          await deliver(tester);
          await settle(tester);

          expect(pausingSheet, findsNothing);
          expect(
            barSays('Paused at 18:42 · 1 agent in 1 chat'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the PC restarts at 18:51 and seven agents are back, '
        'then the bar counts them with no sheet open, and its click opens it, saying when the PC restarted.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          backend
            ..restarts(PauseStepsPage.restartedAt)
            ..comeBack(PauseStepsPage.paused, back: PauseStepsPage.back);
          await deliver(tester);
          await settle(tester);
          final alone = pausingSheet.evaluate().length;

          await tester.tap(barSays('Resuming · 7 of 16 back'));
          await opens(tester);

          expect(alone, 0);
          expect(onSheet('Coming back'), findsOneWidget);
          expect(
            onSheet(
              'This PC restarted at 18:51. Each resumes where it stopped.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the PC restarts at 18:51 with the sheet open at All paused, '
        'then the sheet goes on to Coming back, saying when the PC restarted.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
          await opens(tester);

          backend.restarts(PauseStepsPage.restartedAt);
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Coming back'), findsOneWidget);
          expect(
            onSheet(
              'This PC restarted at 18:51. Each resumes where it stopped.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Resume all is pulled on another device with the sheet open, and the agents' rows arrive before the server tells whom it brings back, "
        'then the sheet goes on to Coming back, none of sixteen back.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
          await opens(tester);

          backend.chats = returnedOf(PauseStepsPage.paused, back: const {});
          await deliver(tester);
          backend.pauseAllTold = PauseStepsPage.told.bringing([
            for (final chat in PauseStepsPage.paused) chat.id,
          ]);
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Coming back'), findsOneWidget);
          expect(countOnSheet(tester), '0 of 16 back');
          expect(barSays('Resuming · 0 of 16 back'), findsOneWidget);
        },
      );

      testWidgets(
        'when the PC restarts with the sheet open, and its server names nobody yet as it starts, '
        'then the sheet stays at All paused, sixteen of sixteen stopped.',
        (tester) async {
          final backend = await showPausedOnDesktop(tester);
          await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
          await opens(tester);

          backend.namesWhom = false;
          backend.pauseAllTold = const PauseAllTold();
          await deliver(tester);
          await settle(tester);

          expect(onSheet('All paused'), findsOneWidget);
          expect(countOnSheet(tester), '16 of 16 stopped');
        },
      );

      testWidgets('when you resume one agent by itself with the sheet open, '
          'then the sheet stays at All paused.', (tester) async {
        final backend = await showPausedOnDesktop(tester);
        await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
        await opens(tester);

        await tellRow(
          tester,
          backend,
          ChatState.home.id,
          (chat) => chat.copyWith(inPauseAll: false, resuming: true),
        );
        await settle(tester);

        expect(onSheet('All paused'), findsOneWidget);
      });
    },
  );

  group(
    'Given fifteen of sixteen agents back after the PC restarted at 18:51, the last one still resuming, and the sheet open,',
    () {
      /// Starts the app on the desktop so.
      Future<LateReturn> showAllButOneBack(WidgetTester tester) async {
        final backend = await showPausedOnDesktop(tester);
        await tester.tap(barSays('Paused at 18:42 · 16 agents in 8 chats'));
        await opens(tester);
        backend
          ..restarts(PauseStepsPage.restartedAt)
          ..comeBack(
            PauseStepsPage.paused,
            back: {
              for (final chat in PauseStepsPage.paused)
                if (chat.id != ChatState.home.id) chat.id,
            },
          );
        await deliver(tester);
        await settle(tester);
        return backend;
      }

      testWidgets(
        "when the server tells the return over before the last one's row, "
        'then the sheet stands at fifteen of sixteen back, still saying when the PC restarted.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.told;
          await deliver(tester);
          await settle(tester);

          expect(countOnSheet(tester), '15 of 16 back');
          expect(
            onSheet(
              'This PC restarted at 18:51. Each resumes where it stopped.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the server tells the return over and then the last one back, '
        'then the sheet goes, counting all sixteen on its way.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.told;
          await deliver(tester);
          backend.chats = returnedOf(
            PauseStepsPage.paused,
            back: {for (final chat in PauseStepsPage.paused) chat.id},
          );
          await deliver(tester);
          await tester.pump(midMotion);
          final going = countOnSheet(tester);
          await settle(tester);

          expect(going, '16 of 16 back');
          expect(pausingSheet, findsNothing);
        },
      );

      testWidgets(
        "when the server tells the return over and then that the last one can't come back, "
        'then the sheet goes, and the bar says that one is paused.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.told;
          await deliver(tester);
          await tellRow(
            tester,
            backend,
            ChatState.home.id,
            (chat) => chat.copyWith(resuming: false, inPauseAll: true),
          );
          await settle(tester);

          expect(pausingSheet, findsNothing);
          expect(
            barSays('Paused at 18:42 · 1 agent in 1 chat'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Pause all is pulled on another device, five of them at work again, '
        'then the sheet goes on to Pausing all, eleven of sixteen stopped.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.told.pausing(
            stopsBy: DateTime(2026, 11, 6, 18, 53),
          );
          await deliver(tester);
          backend.chats = [
            for (final chat in PauseStepsPage.running)
              PauseStepsPage.steps.containsKey(chat.id)
                  ? chat.copyWith(pausing: true, inPauseAll: true)
                  : PauseStepsPage.paused.firstWhere(
                      (paused) => paused.id == chat.id,
                    ),
          ];
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '11 of 16 stopped');
        },
      );

      testWidgets(
        'when Pause all is pulled on another device, five of the others at work again and the last one still resuming, '
        'then the sheet goes on to Pausing all, ten of the fifteen it holds stopped.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.told.pausing(
            stopsBy: DateTime(2026, 11, 6, 18, 53),
          );
          await deliver(tester);
          backend.chats = [
            for (final chat in PauseStepsPage.running)
              if (chat.id == ChatState.home.id)
                backend.chats.firstWhere((last) => last.id == chat.id)
              else if (PauseStepsPage.steps.containsKey(chat.id))
                chat.copyWith(pausing: true, inPauseAll: true)
              else
                PauseStepsPage.paused.firstWhere(
                  (paused) => paused.id == chat.id,
                ),
          ];
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '10 of 15 stopped');
        },
      );

      testWidgets(
        'when Pause all is pulled on another device to compact first, five of the others at work again and the last one still resuming, '
        'then the sheet goes on to Pausing all, ten of the fifteen it holds stopped.',
        (tester) async {
          final backend = await showAllButOneBack(tester);

          backend.pauseAllTold = PauseStepsPage.toldCompacts.pausing(
            stopsBy: null,
            compactFirst: true,
          );
          await deliver(tester);
          backend.chats = [
            for (final chat in PauseStepsPage.running)
              if (chat.id == ChatState.home.id)
                backend.chats.firstWhere((last) => last.id == chat.id)
              else if (PauseStepsPage.steps.containsKey(chat.id))
                chat.copyWith(pausing: true, inPauseAll: true)
              else
                PauseStepsPage.paused.firstWhere(
                  (paused) => paused.id == chat.id,
                ),
          ];
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '10 of 15 stopped');
        },
      );
    },
  );

  group(
    'Given Search on an older Claude Code and Design pages at capacity, five of sixteen agents at work, on a server that stops each at its step, Pause all held,',
    () {
      late List<Chat> chats;

      setUp(() {
        chats = [
          for (final chat in PauseStepsPage.running)
            if (chat.id == ChatState.search.id)
              chat.copyWith(
                agentVersion: const AgentVersion(
                  runs: '2.1.300',
                  newer: '2.1.330',
                ),
              )
            else if (chat.id == ChatState.designPages.id)
              chat.copyWith(
                interruption: Interruption(
                  cause: InterruptionCause.capacity,
                  since: PauseStepsPage.reads(60),
                  nextTryAt: PauseStepsPage.drawnAt.add(
                    const Duration(minutes: 9),
                  ),
                ),
              )
            else
              chat,
        ];
      });

      testWidgets('when its sheet stands at Pausing all, '
          'then no agent is listed on an older version.', (tester) async {
        await pullOnDesktop(tester, chats, backend: PauseStepsPage.backend);

        expect(onSheet('Pausing all'), findsOneWidget);
        expect(onSheet('On an older version'), findsNothing);
      });

      testWidgets(
        'when every agent has stopped and Resume all has brought them all back, '
        'then the sheet stands at the interrupted, Search under them on an older version.',
        (tester) async {
          final backend = await pullOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.backend,
          );
          backend.turnsEnd();
          await deliver(tester);
          await settle(tester);

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
          );
          await settle(tester);

          expect(onSheet('Interrupted'), findsOneWidget);
          expect(onSheet('On an older version'), findsOneWidget);
          expect(find.byType(PauseSteps), findsNothing);
        },
      );
    },
  );

  group(
    'Given every agent at rest and Pause all held, its sheet at All paused, the switch on,',
    () {
      testWidgets('when you turn the switch off, '
          'then it reads off, and the server is asked so once.', (
        tester,
      ) async {
        final backend = await pullOnDesktop(
          tester,
          PauseStepsPage.atRest,
          backend: PauseStepsPage.backend,
        );

        await tester.tap(resumesSwitch);
        await settle(tester);

        expect(resumesReadsOn(tester), isFalse);
        expect(backend.resumesAfterRestartAsks, [false]);
      });

      testWidgets('when it is turned off on another device, '
          'then it reads off here.', (tester) async {
        final backend = await pullOnDesktop(
          tester,
          PauseStepsPage.atRest,
          backend: PauseStepsPage.backend,
        );

        backend.pauseAllTold = backend.pauseAllTold!.resumingAfterRestart(
          false,
        );
        await deliver(tester);

        expect(resumesReadsOn(tester), isFalse);
      });

      testWidgets("when you turn it off and the server doesn't take it, "
          'then it reads on again, and the failure is reported.', (
        tester,
      ) async {
        final backend = await pullOnDesktop(
          tester,
          PauseStepsPage.atRest,
          backend: PauseStepsPage.backend,
        );
        backend.resumesAfterRestartFails = const FormatException('cut');

        await tester.tap(resumesSwitch);
        await settle(tester);
        final reported = tester.takeException();

        expect(resumesReadsOn(tester), isTrue);
        expect(reported, isA<FormatException>());
      });
    },
  );

  testWidgets(
    'Given every agent at rest, on a server that stops each at its step but has no such switch, '
    'when Pause all is held its whole second, '
    'then its sheet stands at All paused with no switch.',
    (tester) async {
      await pullOnDesktop(
        tester,
        PauseStepsPage.atRest,
        backend: (chats, clock) => FakeBackend(
          chats: chats,
          projects: Projects.all,
          clock: clock,
          pauseAllTold: const PauseAllTold(),
        ),
      );

      expect(onSheet('All paused'), findsOneWidget);
      expect(find.byType(ToggleSwitch), findsNothing);
    },
  );
}
