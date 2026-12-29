import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// What would start a process in a project a rename holds waits for the
/// rename (S156, ruling 4): a launch under the hold, by each way an agent
/// launches (S169, row (c)).
void main() {
  group(
    'Given an agent stopped on an error on "t1", its transcript read up to it, its project held by a rename,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const Reported('t1', AgentState.error))
          ..ask(const ErrorRead('t1'))
          ..projectHeld = true;
      });

      test(
        'when you resume it, '
        'then it is refused while the rename holds.',
        () {
          final asked = run.ask(const Resume());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its project is being renamed: the rename resumes it once its '
                  'folder moved',
            ),
          );
        },
      );
    },
  );

  group(
    'Given a chat launched on Claude whose answer hc lost, Ended once 5 minutes passed with no terminal, its project held by a rename,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(kind: AgentKind.claude)
          ..ask(const LaunchLost(1));
        run.pass(AgentMachine.noTerminalAfter);
        run
          ..ask(const NoTerminal(1))
          ..projectHeld = true;
      });

      test(
        'when its session is brought in again, '
        'then it is refused while the rename holds.',
        () {
          final asked = run.ask(const Rerun());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its project is being renamed: the rename resumes it once its '
                  'folder moved',
            ),
          );
        },
      );
    },
  );

  group(
    'Given an agent ended on "t1" with code 0, with its session, its project held by a rename,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.endedFrom('t1', exitCode: 0)..projectHeld = true;
      });

      test(
        'when you send it a message, '
        'then it is refused while the rename holds.',
        () {
          final asked = run.ask(const YourMessage());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its project is being renamed: the rename resumes it once its '
                  'folder moved',
            ),
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" you paused and cancelled after its mark, its project held by a rename,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const Pause());
        run
          ..askAll([
            PauseCompacts(run.attempt, compacts: false),
            const CancelPause(),
          ])
          ..projectHeld = true;
      });

      test(
        'when its terminal ends, '
        'then it is Paused, launching nothing.',
        () {
          final mark = run.effects.length;
          run.ask(const ProcessEnded('t1'));

          expect(
            [run.phase, run.effects.sublist(mark).whereType<Launch>()],
            [AgentPhase.paused, isEmpty],
          );
        },
      );
    },
  );

  group(
    'Given an agent working on "t1" whose relaunch for a new CLI waits for its rest, its project held by a rename,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const Relaunch(RelaunchCause.newCli))
          ..projectHeld = true;
      });

      test(
        'when its turn ends, '
        'then it rests on "t1", ending nothing, its relaunch waiting still.',
        () {
          final mark = run.effects.length;
          run.askAll([
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
          ]);

          expect(
            [
              run.phase,
              run.effects.sublist(mark),
              run.record.pending.relaunch,
            ],
            [AgentPhase.resting, isEmpty, RelaunchCause.newCli],
          );
        },
      );
    },
  );
}
