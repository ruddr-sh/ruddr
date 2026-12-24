import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentKind, AgentState;
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A run of a routine wakes an agent Ruddr itself paused (S682;
/// routines.md, *A run*): after a week without a turn, or by a restart.
/// Your pause holds the run, Pause all's and a coordinator's among it, and
/// so do an archive, a rename and a turn cut short, which goes on first.
/// One that starts its chat fresh (S705) does so at the agent's rest alone,
/// with nothing it left running, and is owed nothing where it can't.
void main() {
  test(
    'Given an agent Ruddr paused from "t1" after a week without a turn, '
    'when its routine runs, '
    'then it is Moving to a resume, launching on its session, for its routine.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.weekly);

      run.ask(const Resume(why: ResumeCause.routine));

      expect(
        [run.record.stand, run.effects.last, run.record.cause],
        [
          const Moving(
            MoveKind.resume,
            from: Paused(PauseCause.weekly),
            step: MoveStep.launching,
          ),
          Launch(run.attempt, LaunchKind.resume),
          const Cause(Asker.server, 'its routine runs'),
        ],
      );
    },
  );

  test(
    'Given an agent a restart paused from "t1" at rest, '
    'when its routine runs, '
    'then it is Moving to a resume, launching on its session.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.server);

      run.ask(const Resume(why: ResumeCause.routine));

      expect(
        run.record.stand,
        const Moving(
          MoveKind.resume,
          from: Paused(PauseCause.server),
          step: MoveStep.launching,
        ),
      );
    },
  );

  test(
    'Given an agent you paused from "t1", '
    'when its routine runs, '
    'then it stays paused as it was.',
    () {
      final run = AgentRun.pausedFrom('t1');
      final before = run.record.toFullJson();

      final asked = run.ask(const Resume(why: ResumeCause.routine));

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given an agent Pause all paused from "t1", '
    'when its routine runs, '
    'then it stays paused as it was.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll);
      final before = run.record.toFullJson();

      final asked = run.ask(const Resume(why: ResumeCause.routine));

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given an archived agent Ruddr paused from "t1" after a week without a turn, '
    'when its routine runs, '
    'then it stays archived as it was.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.weekly)
        ..ask(const Archive());
      final before = run.record.toFullJson();

      final asked = run.ask(const Resume(why: ResumeCause.routine));

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given an agent Ruddr paused from "t1" after a week without a turn, whose project a rename holds, '
    'when its routine runs, '
    'then it stays paused as it was.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.weekly)
        ..projectHeld = true;
      final before = run.record.toFullJson();

      final asked = run.ask(const Resume(why: ResumeCause.routine));

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  group(
    'Given an agent at rest on "t1", which hc lost as it restarted,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const TerminalLost('t1'));
      });

      test(
        'when its routine runs before its transcript is read for a turn that loss cut short, '
        'then it stays as it was.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Resume(why: ResumeCause.routine));

          expect([asked is Refused, run.record.toFullJson()], [true, before]);
        },
      );

      test(
        'when its transcript tells its turn had ended, and its routine runs, '
        'then it is Moving to a resume, launching on its session.',
        () {
          run
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const Resume(why: ResumeCause.routine));

          expect(
            run.record.stand,
            const Moving(
              MoveKind.resume,
              from: Paused(PauseCause.server),
              step: MoveStep.launching,
            ),
          );
        },
      );

      test(
        'when its transcript tells its turn was open, and its routine runs, '
        'then it stays as it was: its turn goes on first.',
        () {
          run.ask(
            const TranscriptsRead(
              lost: 't1',
              atRest: false,
              left: (running: {}, wakes: {}, crons: {}),
              forLoss: true,
            ),
          );
          final before = run.record.toFullJson();

          final asked = run.ask(const Resume(why: ResumeCause.routine));

          expect([asked is Refused, run.record.toFullJson()], [true, before]);
        },
      );
    },
  );

  test(
    'Given an agent resting on "t1", '
    'when its routine starts it fresh, '
    'then it is Moving to a fresh start at once, its terminal ended, for its routine.',
    () {
      final run = AgentRun.restingOn('t1');

      run.ask(const StartFresh.forRoutine());

      expect(
        [run.record.stand, run.effects.last, run.record.cause],
        [
          const Moving(
            MoveKind.fresh,
            from: Running(),
            step: MoveStep.stopping,
          ),
          const EndTerminal('t1'),
          const Cause(Asker.server, 'its routine starts fresh'),
        ],
      );
    },
  );

  test(
    'Given an agent at work on "t1", '
    'when its routine starts it fresh, '
    'then it works on as it did, owed no fresh start.',
    () {
      final run = AgentRun.restingOn('t1')
        ..askAll([
          const Typed('t1'),
          const LaneAnswered('t1'),
          const Reported('t1', AgentState.working),
        ]);
      final before = run.record.toFullJson();

      final asked = run.ask(const StartFresh.forRoutine());

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given a Claude agent resting on "t1" that left its command "b1" running, '
    'when its routine starts it fresh, '
    'then it rests on as it did, owed no fresh start.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const BackgroundRead('t1', running: {'b1'}));
      final before = run.record.toFullJson();

      final asked = run.ask(const StartFresh.forRoutine());

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given a Codex agent resting on "t1" that left its command "b1" running, '
    'when its routine starts it fresh, '
    'then it rests on as it did, owed no fresh start.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..ask(const BackgroundRead('t1', running: {'b1'}));
      final before = run.record.toFullJson();

      final asked = run.ask(const StartFresh.forRoutine());

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );

  test(
    'Given an agent resting on "t1", whose project a rename holds, '
    'when its routine starts it fresh, '
    'then it rests on as it did, owed no fresh start.',
    () {
      final run = AgentRun.restingOn('t1')..projectHeld = true;
      final before = run.record.toFullJson();

      final asked = run.ask(const StartFresh.forRoutine());

      expect([asked is Refused, run.record.toFullJson()], [true, before]);
    },
  );
}
