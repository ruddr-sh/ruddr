import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A start is judged by what hc tells, never by how long it takes (SPEC
/// §8.3; S677): an agent that asks something as it starts, or ends, says so
/// at once, and one that's slow only says since when it starts. What hc tells
/// nothing of for 5 minutes is agent_machine_no_status_test.dart's.
void main() {
  /// Why [run]'s agent stopped, on which terminal, and when.
  (AgentStop, String?, DateTime?)? stopOf(AgentRun run) =>
      switch (AgentMachine.stopIdentityOf(run.record)) {
        (:final kind, :final terminal, :final at) => (kind, terminal, at),
        null => null,
      };

  /// Since when [run]'s agent starts, as its chat's row says it.
  DateTime? startingSince(AgentRun run) =>
      AgentMachine.wireOf(run.record).startingSince;

  /// What [run]'s typing and holding asked for.
  List<AgentEffect> typedOrHeld(AgentRun run) => [
    for (final it in run.effects)
      if (it is TypeIn || it is Hold) it,
  ];

  group(
    'Given a Claude agent launched at 9:00 on "t1", no word of it yet,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()..ask(const Launched(1, 't1'));
      });

      test('when 60 s pass, '
          'then it starts since 9:00, with no stop.', () {
        run.pass(const Duration(seconds: 60));

        expect(
          (run.phase, startingSince(run), stopOf(run)),
          (AgentPhase.starting, DateTime.utc(2026, 11, 21, 9), null),
        );
      });

      test('when 60 s pass and it reports idle, '
          'then it rests, and starts no more.', () {
        run
          ..pass(const Duration(seconds: 60))
          ..ask(const Reported('t1', AgentState.idle));

        expect(
          (run.phase, startingSince(run), stopOf(run)),
          (AgentPhase.resting, null, null),
        );
      });

      test('when its program ends with code 1, '
          'then it stopped by that exit at once, and starts no more.', () {
        run.ask(const ProcessEnded('t1', exitCode: 1));

        expect(
          (stopOf(run), startingSince(run)),
          ((AgentStop.exited, 't1', null), null),
        );
      });

      test('when its 5 minutes end, '
          'then it starts no more.', () {
        run
          ..pass(const Duration(minutes: 5))
          ..ask(const NoStatus(1));

        expect(startingSince(run), isNull);
      });

      test('when the server restarts a minute on, '
          'then it starts since 9:00 still.', () {
        run
          ..pass(const Duration(minutes: 1))
          ..restart([
            HcTerminal('t1', createdAt: machineEpoch, attempt: run.attempt),
          ]);

        expect(startingSince(run), DateTime.utc(2026, 11, 21, 9));
      });
    },
  );

  test('Given a paused agent, '
      'when you resume it at 9:10 and its terminal comes 2 s later, '
      'then it starts since 9:10.', () {
    final run = AgentRun.pausedFrom('t1')
      ..pass(const Duration(minutes: 10))
      ..ask(const Resume())
      ..pass(const Duration(seconds: 2));
    run.ask(Launched(run.attempt, 't2'));

    expect(startingSince(run), DateTime.utc(2026, 11, 21, 9, 10));
  });

  group('Given a session you bring in at 9:00, busy where it runs,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.broughtIn(ComingIn.afterTurn);
    });

    test('when an hour passes, '
        'then it hasn\'t begun to start.', () {
      run.pass(const Duration(hours: 1));

      expect(startingSince(run), isNull);
    });

    test('when an hour passes and its terminal comes, '
        'then it starts since 10:00.', () {
      run
        ..pass(const Duration(hours: 1))
        ..ask(const Launched(1, 't1'));

      expect(startingSince(run), DateTime.utc(2026, 11, 21, 10));
    });
  });

  group('Given a Codex agent launched at 9:00 on "t1", '
      'and asking about its folder at 9:01,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched(kind: AgentKind.codex)
        ..ask(const Launched(1, 't1'))
        ..pass(const Duration(minutes: 1))
        ..ask(const Reported('t1', AgentState.blocked, ownBlock: true))
        ..effects.clear();
    });

    test(
      'when its row is read, '
      'then it stopped at its own dialog since 9:01, and starts no more.',
      () {
        expect(
          (run.phase, stopOf(run), startingSince(run)),
          (
            AgentPhase.blocked,
            (AgentStop.ownDialog, 't1', DateTime.utc(2026, 11, 21, 9, 1)),
            null,
          ),
        );
      },
    );

    test('when its launch\'s 5 minutes end, '
        'then it stands at its own dialog still.', () {
      run
        ..pass(const Duration(minutes: 4))
        ..ask(const NoStatus(1));

      expect(stopOf(run)?.$1, AgentStop.ownDialog);
    });

    test(
      'when the server restarts, finding it asking still, and you send it a message, '
      'then it is held, and nothing is typed at its question.',
      () {
        run
          ..restart([
            HcTerminal(
              't1',
              createdAt: machineEpoch,
              attempt: 1,
              status: AgentState.blocked,
              ownBlock: true,
            ),
          ])
          ..ask(const YourMessage());

        expect(typedOrHeld(run), [const Hold()]);
      },
    );

    test('when the server restarts, finding it asking still, '
        'then it stands at that same dialog, since 9:01.', () {
      run
        ..pass(const Duration(minutes: 1))
        ..restart([
          HcTerminal(
            't1',
            createdAt: machineEpoch,
            attempt: 1,
            status: AgentState.blocked,
            ownBlock: true,
          ),
        ]);

      expect(
        stopOf(run),
        (AgentStop.ownDialog, 't1', DateTime.utc(2026, 11, 21, 9, 1)),
      );
    });

    test('when you send it a message, '
        'then it is held, and nothing is typed at its question.', () {
      run.ask(const YourMessage());

      expect(typedOrHeld(run), [const Hold()]);
    });

    test('when another agent sends it a message, '
        'then it is held, and nothing is typed at its question.', () {
      run.ask(const TheirMessage());

      expect(typedOrHeld(run), [const Hold()]);
    });

    test('when you type into its terminal by hand, '
        'then it stands at its question still.', () {
      run.ask(const Typed('t1'));

      expect(run.record.stand, const Stopped(StopWhy.asks));
    });

    test('when its program ends with code 1, '
        'then it stopped by that exit.', () {
      run.ask(const ProcessEnded('t1', exitCode: 1));

      expect(stopOf(run), (AgentStop.exited, 't1', null));
    });

    group('when you answer it 4 minutes on, no word of it yet,', () {
      setUp(() {
        run
          ..pass(const Duration(minutes: 4))
          ..ask(const Reported('t1', AgentState.unknown));
      });

      test('then it starts again, since 9:00, with no stop.', () {
        expect(
          (run.phase, startingSince(run), stopOf(run)),
          (AgentPhase.starting, DateTime.utc(2026, 11, 21, 9), null),
        );
      });

      test('then it is given 5 minutes from there.', () {
        expect(
          run.effects,
          contains(const After(Duration(minutes: 5), NoStatus(1))),
        );
      });
    });

    test('when you answer it and it reports idle, '
        'then it rests, with no stop.', () {
      run
        ..ask(const Reported('t1', AgentState.unknown))
        ..ask(const Reported('t1', AgentState.idle));

      expect((run.phase, stopOf(run)), (AgentPhase.resting, null));
    });

    test('when you send it a message, answer it and it reports idle, '
        'then that message goes in.', () {
      run
        ..ask(const YourMessage())
        ..ask(const Reported('t1', AgentState.unknown))
        ..ask(const Reported('t1', AgentState.idle));

      expect(
        run.effects.whereType<TypeIn>().map((it) => (it.terminal, it.what)),
        [('t1', Typing.held)],
      );
    });
  });

  group('Given a launch hc told nothing of for 5 minutes, '
      'and whose Codex then asks about its folder,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched(kind: AgentKind.codex)
        ..ask(const Launched(1, 't1'))
        ..pass(const Duration(minutes: 5))
        ..ask(const NoStatus(1))
        ..ask(const Reported('t1', AgentState.blocked, ownBlock: true));
    });

    test('when its row is read, '
        'then it stopped at its own dialog.', () {
      expect(stopOf(run)?.$1, AgentStop.ownDialog);
    });

    test('when you answer it, '
        'then it starts again, with no stop.', () {
      run.ask(const Reported('t1', AgentState.unknown));

      expect((run.phase, stopOf(run)), (AgentPhase.starting, null));
    });
  });

  group('Given a Codex agent started fresh on "t2", '
      'and asking about its folder there,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..askAll([const StartFresh(), const ProcessEnded('t1')]);
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked, ownBlock: true))
        ..effects.clear();
    });

    test('when its row is read, '
        'then it stopped at its own dialog, and comes back no more.', () {
      expect(
        (stopOf(run)?.$1, AgentMachine.wireOf(run.record).resuming),
        (AgentStop.ownDialog, false),
      );
    });

    test('when you archive it, '
        'then "t2" ends at once.', () {
      run.ask(const Archive());

      expect(run.effects, [const EndTerminal('t2')]);
    });

    test('when you stop it, and hc tells nothing of its question any more, '
        'then no limit is set for its start again.', () {
      run
        ..ask(const Stop())
        ..effects.clear()
        ..ask(const Reported('t2', AgentState.unknown));

      expect(run.effects, isEmpty);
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

    test('when you resume it and "t2" ends, '
        'then it starts fresh again, on a new attempt.', () {
      final before = run.attempt;
      run.askAll([const Resume(), const ProcessEnded('t2')]);

      expect(run.effects, [
        const EndTerminal('t2'),
        Launch(before + 1, LaunchKind.fresh),
      ]);
    });

    test('when you answer it and it reports idle, '
        'then it rests, its fresh start done.', () {
      run
        ..ask(const Reported('t2', AgentState.unknown))
        ..ask(const Reported('t2', AgentState.idle));

      expect((run.phase, stopOf(run)), (AgentPhase.resting, null));
    });
  });

  // Claude's is a card of its own, as any permission it asks for (S612).
  group('Given a paused Claude agent resumed on "t2", '
      'and asking for a permission as it starts,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..ask(const Resume());
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked))
        ..ask(const Reported('t2', AgentState.blocked, asks: true))
        ..effects.clear();
    });

    test('when its row is read, '
        'then it waits on you, with no stop beside its card.', () {
      expect((run.phase, stopOf(run)), (AgentPhase.blocked, null));
    });

    test('when you send it a message, '
        'then it is held, and nothing is typed at its question.', () {
      run.ask(const YourMessage());

      expect(typedOrHeld(run), [const Hold()]);
    });

    test('when you pause it and "t2" ends, '
        'then it stands paused by you.', () {
      run.askAll([
        const Pause(why: PauseCause.you),
        const ProcessEnded('t2'),
      ]);

      expect(run.record.stand, const Paused(PauseCause.you));
    });
  });

  group(
    'Given a Claude agent whose limit had it try again on "t2", '
    'and asking something of its own as it starts,',
    () {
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
          ..ask(const Reported('t2', AgentState.blocked, ownBlock: true))
          ..ask(const BlockLooked('t2'));
      });

      test('when its row is read, '
          'then it holds its own dialog alone, and no switch under way.', () {
        expect(
          [stopOf(run)?.$1, AgentMachine.wireOf(run.record).interruption],
          [AgentStop.ownDialog, null],
        );
      });

      test('when you answer it and it reports idle, '
          'then its row is back on its switch to Second.', () {
        run
          ..ask(const Reported('t2', AgentState.unknown))
          ..ask(const Reported('t2', AgentState.idle));

        expect(
          [
            stopOf(run)?.$1,
            AgentMachine.wireOf(run.record).interruption?.switchingTo,
          ],
          [null, 'Second'],
        );
      });
    },
  );
}
