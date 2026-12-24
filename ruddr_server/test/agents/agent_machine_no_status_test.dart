import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Any launch hc tells nothing of for 5 minutes is called, as a first one is
/// (SPEC §8.3; S604, S677): a fresh start's and a resume's too, which stood
/// on their way for good. It comes in once its agent reports, and Resume
/// starts it again.
void main() {
  /// Why [run]'s agent stopped, on which terminal, and whether its row says
  /// it comes back.
  ({AgentStop? stop, String? terminal, bool comesBack}) rowOf(AgentRun run) {
    final stop = AgentMachine.stopIdentityOf(run.record);
    return (
      stop: stop?.kind,
      terminal: stop?.terminal,
      comesBack: AgentMachine.wireOf(run.record).resuming,
    );
  }

  group('Given a Codex agent started fresh on "t2", no word of it yet,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([const StartFresh(), const ProcessEnded('t1')]);
      run.ask(Launched(run.attempt, 't2'));
    });

    // As the slowest of the starts measured did (S677).
    test('when 70 s pass, '
        'then its row says it comes back, and no stop.', () {
      run.pass(const Duration(seconds: 70));

      expect(rowOf(run), (stop: null, terminal: null, comesBack: true));
    });

    test('when its 5 minutes end, '
        'then it stopped on "t2" with no status, and comes back no more.', () {
      run
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt));

      expect(
        rowOf(run),
        (stop: AgentStop.noStatus, terminal: 't2', comesBack: false),
      );
    });

    test('when it reports idle in time and its 5 minutes end, '
        'then it rests, with no stop.', () {
      run
        ..ask(const Reported('t2', AgentState.idle))
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt));

      expect(
        (run.phase, rowOf(run)),
        (
          AgentPhase.resting,
          (stop: null, terminal: null, comesBack: false),
        ),
      );
    });

    test('when the server restarts 2 minutes on, '
        'then it waits 3 minutes more for its status.', () {
      run
        ..pass(const Duration(minutes: 2))
        ..effects.clear()
        ..restart([
          HcTerminal('t2', createdAt: machineEpoch, attempt: run.attempt),
        ]);

      expect(
        run.effects,
        contains(After(const Duration(minutes: 3), NoStatus(run.attempt))),
      );
    });
  });

  group('Given a Codex agent started fresh on "t2", '
      'and stopped there with no status in 5 minutes,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([const StartFresh(), const ProcessEnded('t1')]);
      run
        ..ask(Launched(run.attempt, 't2'))
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt))
        ..effects.clear();
    });

    // The machine's generated runs found it (S677).
    test('when you stop it, and it asks something that goes before it ends, '
        'then no limit is set for its start again.', () {
      run
        ..ask(const Stop())
        ..ask(const Reported('t2', AgentState.blocked, ownBlock: true))
        ..effects.clear()
        ..ask(const Reported('t2', AgentState.unknown));

      expect(run.effects, isEmpty);
    });

    test('when it reports idle late, '
        'then it rests, with no stop.', () {
      run.ask(const Reported('t2', AgentState.idle));

      expect(
        (run.phase, rowOf(run)),
        (
          AgentPhase.resting,
          (stop: null, terminal: null, comesBack: false),
        ),
      );
    });

    test('when you resume it and "t2" ends, '
        'then it starts fresh again, on a new attempt.', () {
      final before = run.attempt;
      run.askAll([const Resume(), const ProcessEnded('t2')]);

      expect(
        [run.effects, rowOf(run).stop],
        [
          [const EndTerminal('t2'), Launch(before + 1, LaunchKind.fresh)],
          null,
        ],
      );
    });

    test('when you archive it, '
        'then it is archived, and "t2" ends at once.', () {
      run.ask(const Archive());

      expect(
        [run.record.archived, run.effects],
        [
          true,
          [const EndTerminal('t2')],
        ],
      );
    });

    test('when you archive it and "t2" ends, '
        'then it ended, with no session to come back on.', () {
      run.askAll([const Archive(), const ProcessEnded('t2')]);

      expect(
        [run.record.archived, run.phase],
        [true, AgentPhase.ended],
      );
    });

    test('when you stop it and "t2" ends, '
        'then it ended, with nothing started again.', () {
      run.askAll([const Stop(), const ProcessEnded('t2')]);

      expect(
        [run.phase, run.effects],
        [
          AgentPhase.ended,
          [const EndTerminal('t2')],
        ],
      );
    });

    test('when you send it a message, '
        'then it is held, and nothing is typed into it.', () {
      run.ask(const YourMessage());

      expect(run.effects, [const Hold()]);
    });

    test('when another agent sends it a message, '
        'then it is held, and nothing is typed into it.', () {
      run.ask(const TheirMessage());

      expect(run.effects, [const Hold()]);
    });

    test('when its program exits with code 1, '
        'then it stopped by that exit, and comes back no more.', () {
      run.ask(const ProcessEnded('t2', exitCode: 1));

      expect(
        rowOf(run),
        (stop: AgentStop.exited, terminal: 't2', comesBack: false),
      );
    });

    test('when it is started again and reports nothing in 5 minutes more, '
        'then it stopped on its new terminal, "t3".', () {
      run.askAll([const Resume(), const ProcessEnded('t2')]);
      run
        ..ask(Launched(run.attempt, 't3'))
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt));

      expect(
        rowOf(run),
        (stop: AgentStop.noStatus, terminal: 't3', comesBack: false),
      );
    });
  });

  group('Given a Codex agent started fresh on "t2" 6 minutes ago, '
      'and no wait for its status, as before S604,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([const StartFresh(), const ProcessEnded('t1')]);
      run
        ..ask(Launched(run.attempt, 't2'))
        ..record = _withNoWait(run.record)
        ..pass(const Duration(minutes: 6))
        ..effects.clear();
    });

    test('when the server is updated and finds "t2" silent still, '
        'then its wait is over at once.', () {
      run.restart([
        HcTerminal('t2', createdAt: machineEpoch, attempt: run.attempt),
      ]);

      expect(
        run.effects,
        contains(After(Duration.zero, NoStatus(run.attempt))),
      );
    });

    test('when the server is updated and finds "t2" idle, '
        'then it rests, with nothing to wait for.', () {
      run.restart([
        HcTerminal(
          't2',
          createdAt: machineEpoch,
          attempt: run.attempt,
          status: AgentState.idle,
        ),
      ]);

      expect(
        [run.phase, run.effects.whereType<After>()],
        [AgentPhase.resting, isEmpty],
      );
    });
  });

  group('Given a paused Claude agent resumed on "t2" with Opus picked, '
      'and stopped there with no status in 5 minutes,', () {
    final opus = RunsOn(model: 'opus', effort: 'max');
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')
        ..askAll([
          Pick(opus),
          const Resume(),
        ]);
      run
        ..ask(Launched(run.attempt, 't2'))
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt))
        ..effects.clear();
    });

    test('when its row is read, '
        'then it says the stop, and neither a pause nor a way back.', () {
      final wire = AgentMachine.wireOf(run.record);

      expect(
        (AgentMachine.stopOf(run.record), wire.pausedAt, wire.resuming),
        (AgentStop.noStatus, null, false),
      );
    });

    test('when it reports idle, '
        'then it rests, its pause over.', () {
      run.ask(const Reported('t2', AgentState.idle));

      expect(
        (run.phase, run.record.donePause, rowOf(run).stop),
        (AgentPhase.resting, null, null),
      );
    });

    test('when you resume it and "t2" ends, '
        'then it resumes again on its session, with Opus still.', () {
      run.askAll([const Resume(), const ProcessEnded('t2')]);

      expect(run.effects, [
        const EndTerminal('t2'),
        Launch(run.attempt, LaunchKind.resume, pick: opus),
      ]);
    });

    test('when you pause it and "t2" ends, '
        'then it stands paused by you.', () {
      run.askAll([
        const Pause(why: PauseCause.you),
        const ProcessEnded('t2'),
      ]);

      expect(run.record.stand, const Paused(PauseCause.you));
    });

    test('when you pause it, "t2" ends and you resume it, '
        'then it resumes on its session, with Opus still.', () {
      run.askAll([
        const Pause(why: PauseCause.you),
        const ProcessEnded('t2'),
        const Resume(),
      ]);

      expect(
        run.effects.last,
        Launch(run.attempt, LaunchKind.resume, pick: opus),
      );
    });

    test('when you stop it and "t2" ends, '
        'then it ended, paused no more.', () {
      run.askAll([const Stop(), const ProcessEnded('t2')]);

      expect(run.phase, AgentPhase.ended);
    });
  });

  group('Given a Claude agent whose limit had it try again on "t2", '
      'and stopped there with no status in 5 minutes,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.interruptedOn(
        't1',
        Interruption(
          cause: InterruptionCause.usageLimit,
          since: machineEpoch,
          lastAt: machineEpoch,
          attempt: 0,
          switchingTo: 'Second',
        ),
      )..askAll([const NextTry(restart: true), const ProcessEnded('t1')]);
      run
        ..ask(Launched(run.attempt, 't2'))
        ..pass(const Duration(minutes: 5))
        ..ask(NoStatus(run.attempt))
        ..effects.clear();
    });

    // What its row holds: its stop, and the subscription a switch under way
    // goes to.
    List<Object?> held() => [
      AgentMachine.stopOf(run.record),
      AgentMachine.wireOf(run.record).interruption?.switchingTo,
    ];

    test('when its row is read, '
        'then it holds that stop alone, and no switch under way.', () {
      expect(held(), [AgentStop.noStatus, null]);
    });

    test('when you resume it and "t2" ends, '
        'then its try runs again.', () {
      run.askAll([const Resume(), const ProcessEnded('t2')]);

      expect(
        run.record.stand,
        isA<Moving>().having((it) => it.kind, 'kind', MoveKind.tryAgain),
      );
    });

    test('when you resume it, '
        'then its row is back on its switch to Second.', () {
      run.ask(const Resume());

      expect(held(), [null, 'Second']);
    });

    test('when it reports idle late, '
        'then its row is back on its switch to Second.', () {
      run.ask(const Reported('t2', AgentState.idle));

      expect(held(), [null, 'Second']);
    });

    group('when the server restarts, finding "t2" silent still,', () {
      setUp(() {
        run.restart([
          HcTerminal('t2', createdAt: machineEpoch, attempt: run.attempt),
        ]);
      });

      test('then its row holds that stop alone still.', () {
        expect(held(), [AgentStop.noStatus, null]);
      });
    });

    test('when the server restarts and you resume it, '
        'then its row is back on its switch to Second.', () {
      run
        ..restart([
          HcTerminal('t2', createdAt: machineEpoch, attempt: run.attempt),
        ])
        ..ask(const Resume());

      expect(held(), [null, 'Second']);
    });
  });
}

/// [record] as a server before S604 stored it: only a first launch waited
/// for its agent's first status.
AgentRecord _withNoWait(AgentRecord record) => record.copyWith(
  launches: [
    for (final it in record.launches)
      it.first ? it : it.copyWith(deadline: null),
  ],
);
