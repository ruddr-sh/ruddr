import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart' show UsageWindowKind;
import 'package:ruddr_flutter/src/model/routine.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/state_panel.dart' show StateHistory;
import 'package:ruddr_flutter/src/shell/state_today.dart' show TodayAndNext;
import 'package:ruddr_flutter/src/shell/time.dart' show Hours;

import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/changes_fixtures.dart' show PageChanges;
import '../support/fixtures.dart';
import '../support/hours.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/project_terminals.dart';
import '../support/quiet_fixtures.dart';
import '../support/routines.dart';
import '../support/routines_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../fidelity/machine_test.dart' show showSearchWithMachine;
import 'agent_names_test.dart' show resolveContext, threadedAs;
import 'team_test.dart' show openStrip, stripRowOf, withMember;
import 'whats_new_test.dart' show inOrder, startWith;

// Every kind of place that says an hour, on a system set to 12 hours (A676).
// At 24 hours, as the drawings have them, each is in its own tests:
// state_strip, state_today, project_decisions, project_terminals, whats_new,
// limit_wait, agent_names, routines and ../fidelity/machine_panels.

void main() {
  readsSemantics();

  setUp(() => setHours(Hours.twelve));

  testWidgets(
    "Given Round 2's headline written at 16:57, on a system set to 12 hours, "
    'when its strip shows, '
    'then it says 4:57 PM.',
    (tester) async {
      final backend = QuietPage.backend(
        state: QuietPage.beforeRest,
        chats: QuietPage.chatsAtRest,
      );
      await showRound2(tester, backend);

      await tellRound2(tester, backend, QuietPage.atRest);

      expect(onStrip(find.text('4:57\u00A0PM')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Round 2 working alone, its state open, on a system set to 12 hours, "
    "when S24's history opens, "
    'then each step has its hour whole on one line, before its words.',
    (tester) async {
      final backend = QuietPage.backend(
        chats: QuietPage.alone(QuietPage.chats),
      );
      await showRound2(tester, backend);
      await openState(tester);

      await tapAndLetEnd(tester, inState(find.text('S24 · Pause one agent')));

      final hours = hoursIn(tester, find.byType(StateHistory));
      final words = tester.getRect(
        inStateHistory(find.text('Review round 3 · server-reviewer')),
      );
      final ends = [
        for (final hour in hours.say)
          tester.getRect(inStateHistory(find.text(hour)).first).right,
      ];
      expect(hours.say, isNotEmpty);
      expect(hours.cut, isEmpty);
      expect(ends, everyElement(lessThan(words.left)));
    },
  );

  testWidgets(
    "Given Sync v2's day, read at 16:30, on a system set to 12 hours, "
    'when its state opens, '
    'then its axis says 4:30 PM and its hours, none over another.',
    (tester) async {
      await showStatePage(
        tester,
        StatePage.backend(state: StatePage.today),
        StatePage.syncV2.id,
      );

      await openState(tester);

      final hours = hoursIn(tester, find.byType(TodayAndNext));
      final stand = [
        for (final hour in hours.say)
          for (final each in inToday(find.text(hour)).evaluate())
            tester.getRect(find.byElementPredicate((at) => at == each)),
      ];
      expect(hours.say, contains('4:30\u00A0PM'));
      expect(hours.cut, isEmpty);
      expect([
        for (final (index, one) in stand.indexed)
          for (final other in stand.skip(index + 1))
            if (one != other && one.overlaps(other)) (one, other),
      ], isEmpty);
    },
  );

  testWidgets("Given kestrel's settled decisions, on a system set to 12 hours, "
      "when its Decisions show and the Review page's topic opens, "
      'then the topic says 2:20 AM, and each hour stands whole.', (
    tester,
  ) async {
    await showDecisionsView(
      tester,
      DecisionsView.backend(),
      Projects.kestrel.id,
    );

    await clickRow(tester, 'Review page');

    expect(inView(find.text('7 · 2:20\u00A0AM')), findsOneWidget);
    expect(hoursIn(tester, find.byType(ProjectDecisions)).cut, isEmpty);
  });

  testWidgets(
    "Given field_notebook's terminals, the first printed at 14:06, on a system set to 12 hours, "
    'when its Terminals show, '
    'then each says when in hours of 12, whole.',
    (tester) async {
      final backend = FieldNotebookTerminals.backend([
        FieldNotebookTerminals.flutterRun,
        FieldNotebookTerminals.bash,
        FieldNotebookTerminals.dartTest,
      ]);

      await startOnFieldNotebook(tester, backend, page: ProjectPage.terminals);

      final hours = hoursIn(tester, terminalsTree);
      expect(hours.say, contains('Printed at 2:06\u00A0PM'));
      expect(hours.cut, isEmpty);
    },
  );

  testWidgets(
    'Given builds first run at 14:20 and 12:45 today and 20:26 yesterday, on a system set to 12 hours, '
    'when All changes opens, '
    'then it dates them Today 2:20 PM, Today 12:45 PM and Yesterday 8:26 PM.',
    (tester) async {
      await startWith(tester, PageChanges.afterReopen);

      await tester.tap(find.text('All changes'));
      await waitOutMotion(tester);

      expect(
        inOrder(tester, [
          find.text('Today 2:20\u00A0PM'),
          find.text('Today 12:45\u00A0PM'),
          find.text('Yesterday 8:26\u00A0PM'),
        ]),
        isTrue,
      );
    },
  );

  testWidgets(
    "Given Search's prototyper held by a usage limit until 16:01, in a window as wide as a desktop drawing, on a system set to 12 hours, "
    'when its strip opens, '
    'then its word stands whole, waits · 4:01 PM.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: withMember(
          TeamState.atRest,
          TeamState.prototyper.copyWith(
            state: AgentState.idle,
            word: 'error',
            interruption: Interruption(
              cause: InterruptionCause.usageLimit,
              since: DateTime(2026, 11, 6, 14, 20),
              nextTryAt: DateTime(2026, 11, 6, 16, 1),
              window: UsageWindowKind.fiveHours,
              waitsFor: LimitWait.itsReset,
              waitsOn: 'Second',
            ),
          ),
        ),
      );

      await openStrip(tester, TeamState.search.id, backend: backend);

      final hours = hoursIn(tester, stripRowOf('prototyper'));
      expect(hours.say, contains('waits · 4:01\u00A0PM'));
      expect(hours.cut, isEmpty);
    },
  );

  testWidgets(
    "Given Codex's 2 resets, the first expiring Thursday at 18:00, on a system set to 12 hours, "
    'when Providers opens with every agent, '
    'then they read 2 available · first expires Thu 6:00 PM.',
    (tester) async {
      await showSearchWithMachine(
        tester,
        codexResetsExpiring(
          PlansDrawn.machineWith(),
          DateTime(2026, 11, 12, 18),
        ),
      );

      await shiftClickProviders(tester, claudeMark);

      expect(
        inProvidersPanel(
          find.text('2 available · first expires Thu 6:00\u00A0PM'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Given a thread of Design pages, its agent answering at 15:21, on a system set to 12 hours, '
    'when its agent resolves it at 15:40, its card open, '
    'then its answer is headed 3:21 PM, and its band says it was resolved at 3:40 PM.',
    (tester) async {
      final backend = threadedAs(Threaded.chat);
      await startThreaded(tester, backend);

      await resolveContext(tester, backend);

      expect(
        (
          answered: find
              .descendant(
                of: cardOf(Threaded.context),
                matching: find.text('Design pages · 3:21\u00A0PM'),
              )
              .evaluate()
              .length,
          resolved: find
              .text(
                'Resolved by Design pages at 3:40\u00A0PM. Write to reopen it.',
              )
              .evaluate()
              .length,
        ),
        (answered: 1, resolved: 1),
      );
    },
  );

  group(
    "Given Marketing's routine on Sundays at 10:00 and 20:00, on a system set to 12 hours,",
    () {
      late FakeBackend backend;

      setUp(() {
        const times = RoutineTimes('Sundays', [10 * 60, 20 * 60]);
        const runs = 'Sundays at 10:00 and 20:00';
        backend = FakeBackend(
          chats: [RoutinesPage.marketing],
          routines: [
            Routine(
              id: const RoutineId(1),
              chat: RoutinesPage.marketing.id,
              name: "The week's posts",
              instructions: "Write the week's posts.",
              runs: runs,
              times: times,
              nextAt: DateTime(2027, 1, 3, 10),
            ),
          ],
          threads: {
            RoutinesPage.marketing.id: [
              RoutineLine(
                id: 'm1',
                at: DateTime(2026, 12, 25, 16, 33),
                step: RoutineStep.changed,
                name: "The week's posts",
                runs: runs,
                times: times,
              ),
            ],
          },
        );
      });

      testWidgets('when you click its clock, '
          'then it opens on when it runs and its next run in hours of 12.', (
        tester,
      ) async {
        await startOnRoutines(
          tester,
          backend,
          chat: RoutinesPage.marketing.id,
          at: RoutinesPage.drawnAt,
        );

        await openRoutines(tester);

        expect(
          textsIn(tester, routineOpened),
          containsAllInOrder([
            'Sundays at 10:00\u00A0AM and 8:00\u00A0PM',
            '3 January, 10:00\u00A0AM',
          ]),
        );
      });

      testWidgets('when the chat shows, '
          'then its line says when it runs in hours of 12.', (tester) async {
        await startOnRoutines(
          tester,
          backend,
          chat: RoutinesPage.marketing.id,
          at: RoutinesPage.drawnAt,
        );

        expect(
          textsIn(tester, routineLines).join('\n'),
          contains('Sundays at 10:00\u00A0AM and 8:00\u00A0PM'),
        );
      });
    },
  );

  testWidgets(
    'Given a routine whose server says when it runs in words alone, Sundays at 10:00, on a system set to 12 hours, '
    'when you click its clock, '
    'then it opens on those words as they came.',
    (tester) async {
      await startOnRoutines(
        tester,
        FakeBackend(
          chats: [RoutinesPage.marketing],
          routines: [RoutinesPage.posts],
        ),
        chat: RoutinesPage.marketing.id,
        at: RoutinesPage.drawnAt,
      );

      await openRoutines(tester);

      expect(textsIn(tester, routineOpened), contains('Sundays at 10:00'));
    },
  );
}
