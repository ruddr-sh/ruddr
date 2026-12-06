import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A unit that waits for a paused member wakes it (S344): a unit is a write
/// to its member, which resumes it on its session as another agent's
/// message does (§21), and wakes nothing that message wouldn't: none Pause
/// all holds, none while its coordinator's pause takes its team, none
/// archived, none ended, and none still pausing, which waits for its pause.
void main() {
  group('Given a member paused from "t1" by your Pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1');
    });

    test(
      'when a unit waits for it, '
      'then it is Moving to a resume, launching on its session, for its unit.',
      () {
        run.ask(const Resume(why: ResumeCause.unit));

        expect(
          [run.record.stand, run.effects.last, run.record.cause],
          [
            const Moving(
              MoveKind.resume,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
            Launch(run.attempt, LaunchKind.resume),
            const Cause(Asker.server, 'a unit waits'),
          ],
        );
      },
    );
  });

  group(
    'Given a member paused from "t1" by your Pause, while its coordinator\'s pause takes its team,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..teamPausing = true;
      });

      test(
        'when a unit waits for it, '
        'then it is refused, and the member stays paused as it was.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Resume(why: ResumeCause.unit));

          expect(
            [asked is Refused, run.record.toFullJson()],
            [true, before],
          );
        },
      );
    },
  );

  group('Given a member paused from "t1" by Pause all,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll);
    });

    test(
      'when a unit waits for it, '
      'then it is refused, and the member stays paused as it was.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume(why: ResumeCause.unit));

        expect(
          [asked is Refused, run.record.toFullJson()],
          [true, before],
        );
      },
    );
  });

  group('Given a member paused from "t1" by your Pause, then archived,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..ask(const Archive());
    });

    test(
      'when a unit waits for it, '
      'then it is refused, and the member stays archived as it was.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume(why: ResumeCause.unit));

        expect(
          [asked is Refused, run.record.toFullJson()],
          [true, before],
        );
      },
    );
  });

  group('Given a member whose process on "t1" ended, its session kept,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.endedFrom('t1', exitCode: 0);
    });

    test(
      'when a unit waits for it, '
      'then it is refused, and the member stays ended as it was.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume(why: ResumeCause.unit));

        expect(
          [asked is Refused, run.record.toFullJson()],
          [true, before],
        );
      },
    );
  });

  group('Given a member working on "t1", pausing for your Pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')..ask(const Pause());
    });

    test(
      'when a unit waits for it, '
      'then it is refused, and the member goes on pausing as it was.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume(why: ResumeCause.unit));

        expect(
          [asked is Refused, run.phase, run.record.toFullJson()],
          [true, AgentPhase.pausing, before],
        );
      },
    );
  });
}
