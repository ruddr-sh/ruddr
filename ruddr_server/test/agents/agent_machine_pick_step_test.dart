import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A member's row names what waits for its agent, a pick or a role, until
/// it runs on it, and where it stands as it applies (S237; polish.md, *A
/// model or effort on its way*): compacting while the compaction its pick
/// asked for runs, then switching while the move that applies it is open. One
/// hc loses its terminal under waits again, for its resume (S989).
void main() {
  /// What [run]'s row says of its pick: what comes, and where it stands.
  (RunsOn?, PickPhase?) pickOf(AgentRun run) => (
    AgentMachine.rowOf(run.record).pick,
    AgentMachine.pickStepOf(run.record),
  );

  final opusHigh = RunsOn(model: 'opus', effort: 'high');

  group('Given an agent working on "t1", a turn behind it,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')..hadTurn = true;
    });

    test('when you pick opus high, '
        'then its row names opus high, waiting, with no step.', () {
      run.ask(Pick(opusHigh));

      expect(pickOf(run), (opusHigh, null));
    });

    test('when you pick opus high and its turn ends, '
        'then its row reads compacting, opus high still to come.', () {
      run.askAll([
        Pick(opusHigh),
        const TurnEnded('t1'),
        const Reported('t1', AgentState.idle),
      ]);
      run.ask(Handed('t1', ask: run.lastAsk, at: run.now));

      expect(pickOf(run), (opusHigh, PickPhase.compacting));
    });

    test(
      'when you pick opus high, its turn ends and its compaction ends, '
      'then its row reads switching while the pick is typed, opus high still to come.',
      () {
        run.askAll([
          Pick(opusHigh),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
        ]);
        run.askAll([
          Handed('t1', ask: run.lastAsk, at: run.now),
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ]);

        expect(pickOf(run), (opusHigh, PickPhase.switching));
      },
    );

    test(
      'when you pick opus high, its compaction switched off, and its turn ends, '
      'then its row reads switching, opus high still to come.',
      () {
        run.compacts = false;
        run.askAll([
          Pick(opusHigh),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
        ]);

        expect(pickOf(run), (opusHigh, PickPhase.switching));
      },
    );

    test('when you give it the role "coordinator" and its turn ends, '
        'then its row reads switching, the role still to come.', () {
      run.askAll([
        const TakeRole('coordinator'),
        const TurnEnded('t1'),
        const Reported('t1', AgentState.idle),
      ]);

      expect(
        (
          AgentMachine.rowOf(run.record).takesRole,
          AgentMachine.pickStepOf(run.record),
        ),
        (const RoleChoice('coordinator'), PickPhase.switching),
      );
    });

    test(
      'when you give it the role "coordinator", its turn ends and its new agent is in on "t2", '
      'then its row names no role to come, and no step.',
      () {
        run.askAll([
          const TakeRole('coordinator'),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          (
            AgentMachine.rowOf(run.record).takesRole,
            AgentMachine.pickStepOf(run.record),
          ),
          (null, null),
        );
      },
    );
  });

  group(
    'Given an agent resting on "t1" whose pick of opus high is typed in, its compaction switched off,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..compacts = false;
        run.ask(Pick(opusHigh));
      });

      test('when its session names opus high, '
          'then its row names no pick to come, and no step.', () {
        run.ask(PickTaken(run.attempt));

        expect(pickOf(run), (null, null));
      });

      test(
        'when hc loses "t1" before its session names it, '
        'then its row names opus high, waiting, and its resume launches on it.',
        () {
          run.ask(const TerminalLost('t1'));
          final waiting = pickOf(run);
          run.ask(const Resume());

          expect(
            [waiting, run.effects.last],
            [
              (opusHigh, null),
              Launch(run.attempt, LaunchKind.resume, pick: opusHigh),
            ],
          );
        },
      );

      test(
        'when its session names opus high, and hc then loses "t1", '
        'then its row names no pick to come.',
        () {
          run.askAll([PickTaken(run.attempt), const TerminalLost('t1')]);

          expect(pickOf(run), (null, null));
        },
      );

      test(
        'when you pick sonnet low as it goes in, and hc then loses "t1", '
        'then its row names sonnet low, your newest, waiting.',
        () {
          final sonnetLow = RunsOn(model: 'sonnet', effort: 'low');
          run.askAll([Pick(sonnetLow), const TerminalLost('t1')]);

          expect(pickOf(run), (sonnetLow, null));
        },
      );

      test('when its session never names opus high, '
          'then its row names no pick to come, and no step.', () {
        run.ask(
          PickRefused(run.attempt, 'its session named no opus · high'),
        );

        expect(pickOf(run), (null, null));
      });

      test('when its state goes on the wire, '
          'then the wire names opus high, switching, as its row does.', () {
        final wire = AgentMachine.wireOf(run.record);

        expect((wire.pick, wire.pickStep), (opusHigh, PickPhase.switching));
      });
    },
  );
}
