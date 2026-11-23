import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

void main() {
  test(
    'Given a new chat on Claude, '
    'when it is launched, '
    'then it is Starting and hc is asked to run attempt 1.',
    () {
      final run = AgentRun.launched();

      expect(
        [run.phase, run.effects],
        [
          AgentPhase.starting,
          [const Launch(1, LaunchKind.first)],
        ],
      );
    },
  );

  test(
    'Given a session on Claude running outside Ruddr, '
    'when it is brought in, waiting while it loads, '
    'then it is Starting, its row coming in, and nothing is launched.',
    () {
      final run = AgentRun.broughtIn(ComingIn.loading);

      expect(
        [run.phase, AgentMachine.wireOf(run.record).comingIn, run.effects],
        [AgentPhase.starting, ComingIn.loading, isEmpty],
      );
    },
  );

  group('Given a chat launched on Claude, its launch sent to hc,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched();
    });

    test(
      'when hc answers with its terminal "t1", '
      'then it is Starting with its terminal up, its first report awaited for 20 s.',
      () {
        run.ask(const Launched(1, 't1'));

        expect(
          [run.phase, run.record.live?.terminal, run.effects.last],
          [
            AgentPhase.starting,
            't1',
            After(AgentMachine.noStatusAfter, const NoStatus(1)),
          ],
        );
      },
    );

    test('when hc refuses it, '
        'then it is Ended.', () {
      run.ask(const LaunchRefused(1, 'no such folder'));

      expect(run.phase, AgentPhase.ended);
    });

    test(
      'when hc\'s answer is lost and 20 s pass with no terminal, '
      'then it is Ended.',
      () {
        run.ask(const LaunchLost(1));
        run.pass(AgentMachine.noTerminalAfter);
        run.ask(const NoTerminal(1));

        expect(
          [run.effects.last, run.phase],
          [
            After(AgentMachine.noTerminalAfter, const NoTerminal(1)),
            AgentPhase.ended,
          ],
        );
      },
    );

    test(
      'when hc\'s answer is lost and its terminal "t1" comes, '
      'then it is Starting with its terminal up.',
      () {
        run.askAll([const LaunchLost(1), const Launched(1, 't1')]);

        expect(
          [run.phase, run.record.live?.terminal],
          [AgentPhase.starting, 't1'],
        );
      },
    );

    test('when your message comes, '
        'then it waits, held.', () {
      run.ask(const YourMessage());

      expect([run.effects.last, run.record.held], [const Hold(), 1]);
    });

    test(
      'when you pick opus high, '
      'then the pick waits for its next rest.',
      () {
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

        expect(
          [run.record.pending.pick?.model, run.record.pending.pick?.effort],
          ['opus', 'high'],
        );
      },
    );

    test(
      'when you pause it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Pause());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'no agent running to pause yet',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you resume it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'it runs'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you archive it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Archive());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: archive it once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you reopen it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Reopen());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not archived'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you delete it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Delete());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: delete it once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you give it the role "coordinator", '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const TakeRole('coordinator'));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: give it a role once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you stop it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Stop());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'no agent running to stop'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you compact it now, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const CompactNow());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'no agent running at rest or at work to compact',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you start it fresh, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const StartFresh());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: start it fresh once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when auto resume asks for its next try, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the server gives up on its interruption, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const GiveUp());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you detach it from its team, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Detach());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'it isn\'t ended: it stays as it is',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you cancel its pause, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const CancelPause());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'no pause to cancel'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when hc reports idle for a different terminal "t9", '
      'then it refuses the stale outcome and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Reported('t9', AgentState.idle));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.stale)
              .having((it) => it.reason, 'reason', 'not its terminal now'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when hc answers a different launch attempt 2, '
      'then it ends that untracked terminal and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Launched(2, 't2'));

        expect((asked as Moved).effects, [const EndTerminal('t2')]);
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group('Given a chat launched on Claude, its terminal "t1" up,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched()..ask(const Launched(1, 't1'));
    });

    test('when it reports idle, '
        'then it is Resting.', () {
      run.ask(const Reported('t1', AgentState.idle));

      expect(run.phase, AgentPhase.resting);
    });

    test('when it reports working, '
        'then it is Working.', () {
      run.ask(const Reported('t1', AgentState.working));

      expect(run.phase, AgentPhase.working);
    });

    test('when it reports a dialog that asks, '
        'then it is Blocked.', () {
      run.ask(const Reported('t1', AgentState.idle, asks: true));

      expect(run.phase, AgentPhase.blocked);
    });

    test('when it reports an error, '
        'then it is Stopped.', () {
      run.ask(const Reported('t1', AgentState.error));

      expect(
        [run.phase, run.record.stand],
        [AgentPhase.stopped, const Stopped(StopWhy.error)],
      );
    });

    test(
      'when 20 s pass with no report, '
      'then it is Stopped for no status.',
      () {
        run.pass(AgentMachine.noStatusAfter);
        run.ask(const NoStatus(1));

        expect(run.record.stand, const Stopped(StopWhy.noStatus));
      },
    );

    test('when its process ends, '
        'then it is Ended.', () {
      run.ask(const ProcessEnded('t1'));

      expect(run.phase, AgentPhase.ended);
    });

    test(
      'when you pause it, '
      'then it is Pausing, waiting a minute for its session.',
      () {
        run.ask(const Pause());

        expect(
          [run.phase, run.effects.last],
          [
            AgentPhase.pausing,
            After(AgentMachine.noSessionAfter, NoSession(run.attempt)),
          ],
        );
      },
    );

    test(
      'when you pause it and a minute passes with no session, '
      'then its terminal ends and it is Ended.',
      () {
        run.ask(const Pause());
        run.pass(AgentMachine.noSessionAfter);
        run.ask(NoSession(run.attempt));

        expect(
          [run.effects.last, run.phase],
          [const EndTerminal('t1'), AgentPhase.ended],
        );
      },
    );

    test(
      'when you archive it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Archive());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: archive it once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you delete it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Delete());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: delete it once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you give it the role "coordinator", '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const TakeRole('coordinator'));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'on its way: give it a role once it stands',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you resume it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'it runs'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the no-status timer of attempt 0 fires, '
      'then it refuses the stale outcome and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NoStatus(0));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.stale)
              .having(
                (it) => it.reason,
                'reason',
                'attempt 0 is over: 1 is under way',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group('Given a bring-in on Claude, waiting while it loads,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.broughtIn(ComingIn.loading);
    });

    test(
      'when its wait moves to after its turn, '
      'then its row comes in after its turn.',
      () {
        run.ask(const ComingInStep(1, ComingIn.afterTurn));

        expect(AgentMachine.wireOf(run.record).comingIn, ComingIn.afterTurn);
      },
    );

    test(
      'when its terminal "t1" comes in, '
      'then it is Starting with its terminal up, its row in.',
      () {
        run.ask(const Launched(1, 't1'));

        expect(
          [
            run.phase,
            run.record.live?.terminal,
            AgentMachine.wireOf(run.record).comingIn,
          ],
          [AgentPhase.starting, 't1', null],
        );
      },
    );

    test('when it doesn\'t come in, '
        'then it is Ended.', () {
      run.ask(const DidNotComeIn(1, 'its session ended'));

      expect(run.phase, AgentPhase.ended);
    });
  });

  group('Given a project a rename holds,', () {
    test('when a chat is launched into it, '
        'then the launch is refused.', () {
      final asked = AgentMachine.first(
        const FirstLaunch(AgentKind.claude),
        AgentWorld(now: machineEpoch, projectHeld: true),
      );

      expect(
        asked,
        isA<Refused>().having(
          (it) => it.reason,
          'reason',
          'its project is being renamed: start it once its folder moved',
        ),
      );
    });

    test(
      'when a session is brought into it, '
      'then the bring-in is refused.',
      () {
        final asked = AgentMachine.first(
          const BringIn(AgentKind.codex),
          AgentWorld(now: machineEpoch, projectHeld: true),
        );

        expect(asked, isA<Refused>());
      },
    );
  });

  group('Given an agent resting on "t1" whose session it never named,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched()
        ..askAll([
          const Launched(1, 't1'),
          const Reported('t1', AgentState.idle),
        ]);
    });

    test(
      'when a new CLI comes, '
      'then its relaunch waits for its session.',
      () {
        run.ask(const Relaunch(RelaunchCause.newCli));

        expect(
          [run.phase, run.record.pending.relaunch],
          [AgentPhase.resting, RelaunchCause.newCli],
        );
      },
    );

    test(
      'when a new CLI comes and its session is named, '
      'then it relaunches.',
      () {
        run.askAll([
          const Relaunch(RelaunchCause.newCli),
          const SessionKnown('t1'),
        ]);

        expect(run.record.stand.toJson()['kind'], 'relaunch');
      },
    );
  });

  group('Given an agent at work on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    test(
      'when hc says idle after a send entered its lane, '
      'then it is still Working.',
      () {
        run.askAll([
          const Typed('t1'),
          const LaneAnswered('t1'),
          const Reported('t1', AgentState.idle),
        ]);

        expect(run.phase, AgentPhase.working);
      },
    );

    test(
      'when hc says idle and the transcript marks its turn\'s end, '
      'then it is Resting.',
      () {
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(
          [run.phase, run.record.lastTurn],
          [AgentPhase.resting, LastTurn.resting],
        );
      },
    );

    test(
      'when its turn ends but Claude\'s queue holds a message, '
      'then it is still Working.',
      () {
        run.askAll([
          const Queued('t1', queued: true),
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(run.phase, AgentPhase.working);
      },
    );

    test('when an Allow? asks, '
        'then it is Blocked.', () {
      run.ask(const Reported('t1', AgentState.blocked, asks: true));

      expect(run.phase, AgentPhase.blocked);
    });

    test(
      'when its turn ends short on capacity, '
      'then it is Interrupted with that interruption.',
      () {
        run.ask(
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.capacity, run.now),
          ),
        );

        expect(
          [run.phase, run.record.interruption?.cause],
          [AgentPhase.interrupted, InterruptionCause.capacity],
        );
      },
    );

    test('when hc says it is in error, '
        'then it is Stopped.', () {
      run.ask(const Reported('t1', AgentState.error));

      expect(run.record.stand, const Stopped(StopWhy.error));
    });

    test(
      'when you pause it, '
      'then it is Pausing for you, waiting for its turn\'s end.',
      () {
        run.ask(const Pause());

        expect(
          run.record.stand,
          const Pausing(
            PauseCause.you,
            goal: PauseGoal.paused,
            step: PauseStep.turnEnd,
            back: Running(),
          ),
        );
      },
    );

    test(
      'when you pause it, '
      'then its row says pausing from the request on.',
      () {
        run.ask(const Pause());

        expect(AgentMachine.wireOf(run.record).pausing, true);
      },
    );

    test(
      'when you pause it now, '
      'then it is Pausing and its turn is interrupted.',
      () {
        run.ask(const Pause(now: true));

        expect(
          [run.phase, run.effects.last],
          [AgentPhase.pausing, const Interrupt('t1')],
        );
      },
    );

    test(
      'when Pause all takes it, '
      'then it is Pausing, held by Pause all.',
      () {
        run.ask(const Pause(why: PauseCause.pauseAll));

        expect(
          [run.phase, AgentMachine.wireOf(run.record).inPauseAll],
          [AgentPhase.pausing, true],
        );
      },
    );

    test(
      'when you archive it, '
      'then it is marked archived and Pausing for it.',
      () {
        run.ask(const Archive());

        expect(
          [
            run.record.archivedAt,
            (run.record.stand as Pausing).goal,
          ],
          [run.now, PauseGoal.archived],
        );
      },
    );

    test(
      'when you compact it now, '
      'then it is Compacting, its /compact waiting for its turn\'s end.',
      () {
        run.ask(const CompactNow());

        expect(
          [run.record.stand, run.effects.last],
          [const Compacting(CompactCause.you), isNot(isA<TypeIn>())],
        );
      },
    );

    test(
      'when you compact it now and its turn ends, '
      'then its /compact goes in.',
      () {
        run.ask(const CompactNow());
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(
          [
            (run.record.stand as Compacting).typedAt,
            run.effects.last,
          ],
          [run.now, TypeIn('t1', Typing.compact, ask: run.lastAsk)],
        );
      },
    );

    test(
      'when you start it fresh, '
      'then it is Moving to a fresh start and its terminal ends.',
      () {
        run.ask(const StartFresh());

        expect(
          [run.record.stand, run.effects.last],
          [
            const Moving(
              MoveKind.fresh,
              from: Running(),
              step: MoveStep.stopping,
            ),
            const EndTerminal('t1'),
          ],
        );
      },
    );

    test(
      'when you stop it, '
      'then its terminal ends while it is still Working.',
      () {
        run.ask(const Stop());

        expect(
          [run.effects.last, run.phase],
          [const EndTerminal('t1'), AgentPhase.working],
        );
      },
    );

    test('when your message comes, '
        'then it is typed in.', () {
      run.ask(const YourMessage());

      expect(run.effects.last, TypeIn('t1', Typing.message, ask: run.lastAsk));
    });

    test(
      'when hc loses its terminal, '
      'then it is Interrupted with its terminal gone, never Paused.',
      () {
        run.ask(const TerminalLost('t1'));

        expect(
          [run.phase, run.record.live, run.record.pausedAt],
          [AgentPhase.interrupted, null, run.now],
        );
      },
    );

    test('when its process ends, '
        'then it is Ended.', () {
      run.ask(const ProcessEnded('t1'));

      expect(
        [run.phase, run.record.endedAt],
        [AgentPhase.ended, run.now],
      );
    });

    test(
      'when you resume it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'it runs'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you reopen it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Reopen());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not archived'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the idle rule asks to compact it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const IdleCompact());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not at rest'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when auto resume asks for its next try, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the server gives up on its interruption, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const GiveUp());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you detach it from its team, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Detach());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'it isn\'t ended: it stays as it is',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the weekly rule asks to pause it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Pause(why: PauseCause.weekly));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'its turn goes on: the weekly pause leaves it',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you drop its pending pick, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const DropPick());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'no pick waits'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you cancel its pause, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const CancelPause());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'no pause to cancel'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when auto resume asks to keep a capacity interruption, '
      'then it refuses the stale outcome and keeps the record.',
      () {
        final before = run.record.toFullJson();

        // An id no record has: none is open.
        final asked = run.ask(
          InterruptionKept(
            run.record.nextId,
            interruptionOf(InterruptionCause.capacity, run.now),
          ),
        );

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.stale)
              .having((it) => it.reason, 'reason', 'no interruption'),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group('Given an agent on "t1" whose Allow? waits,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.blockedOn('t1');
    });

    test('when you answer it, '
        'then it is Working.', () {
      run.ask(const Reported('t1', AgentState.working));

      expect(run.phase, AgentPhase.working);
    });

    test(
      'when you deny it and its turn ends, '
      'then it is Resting.',
      () {
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(run.phase, AgentPhase.resting);
      },
    );

    test(
      'when Pause all takes it, '
      'then it is Pausing for Pause all, waiting for the answer (rule 3).',
      () {
        run.ask(const Pause(why: PauseCause.pauseAll));

        expect(
          [run.phase, (run.record.stand as Pausing).step],
          [AgentPhase.pausing, PauseStep.turnEnd],
        );
      },
    );

    test(
      'when you pause it now, '
      'then its turn is interrupted.',
      () {
        run.ask(const Pause(now: true));

        expect(run.effects.last, const Interrupt('t1'));
      },
    );

    test(
      'when a rename pauses it, '
      'then the rename is refused, naming it.',
      () {
        final asked = run.ask(const Pause(why: PauseCause.rename));

        expect(
          [asked, run.phase],
          [
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'it waits on you: answer it before the rename',
            ),
            AgentPhase.blocked,
          ],
        );
      },
    );
  });

  group(
    'Given an agent resting on "t1" whose own dialog comes up, hc saying blocked,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Reported('t1', AgentState.blocked));
      });

      test(
        'when Pause all takes it, '
        'then its pause waits at its turn\'s end for the dialog\'s answer.',
        () {
          run.ask(const Pause(why: PauseCause.pauseAll));

          expect(
            [run.phase, (run.record.stand as Pausing).step],
            [AgentPhase.pausing, PauseStep.turnEnd],
          );
        },
      );

      test(
        'when Pause all takes it and the dialog is answered, '
        'then its pause goes on to ask whether it compacts.',
        () {
          run.askAll([
            const Pause(why: PauseCause.pauseAll),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [(run.record.stand as Pausing).step, run.effects.last],
            [PauseStep.compaction, CheckPauseCompaction(run.attempt)],
          );
        },
      );
    },
  );

  group('Given an agent resting on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    test(
      'when your message is typed into its lane, '
      'then it is Working.',
      () {
        run.ask(const YourMessage());
        run.ask(Typed('t1', ask: run.lastAsk));

        expect(
          [run.effects.last, run.phase, run.record.lastTurn],
          [
            TypeIn('t1', Typing.message, ask: run.lastAsk),
            AgentPhase.working,
            LastTurn.working,
          ],
        );
      },
    );

    test(
      'when you compact it now, '
      'then it is Compacting, its /compact in.',
      () {
        run.ask(const CompactNow());

        expect(
          [run.record.stand, run.effects.last],
          [
            Compacting(CompactCause.you, typedAt: run.now),
            TypeIn('t1', Typing.compact, ask: run.lastAsk),
          ],
        );
      },
    );

    test('when the idle rule compacts it, '
        'then it is Compacting.', () {
      run.ask(const IdleCompact());

      expect(
        run.record.stand,
        Compacting(CompactCause.idle, typedAt: run.now),
      );
    });

    test(
      'when a new CLI, 2.1.330, comes, '
      'then it is Moving to a relaunch and its terminal ends.',
      () {
        run.ask(const Relaunch(RelaunchCause.newCli, detail: '2.1.330'));

        expect(
          [run.record.stand, run.record.cause, run.effects.last],
          [
            const Moving(
              MoveKind.relaunch,
              from: Running(),
              step: MoveStep.stopping,
            ),
            const Cause(Asker.server, 'new CLI 2.1.330'),
            const EndTerminal('t1'),
          ],
        );
      },
    );

    test(
      'when a new CLI comes, '
      'then its row says pausing while its old terminal ends.',
      () {
        run.ask(const Relaunch(RelaunchCause.newCli));

        expect(AgentMachine.wireOf(run.record).pausing, true);
      },
    );

    test(
      'when you give it the role "coordinator", '
      'then it is Moving to a relaunch for it at once.',
      () {
        run.ask(const TakeRole('coordinator'));

        expect(
          [run.record.stand, run.record.cause, run.effects.last],
          [
            const Moving(
              MoveKind.relaunch,
              from: Running(),
              step: MoveStep.stopping,
            ),
            const Cause(Asker.you, 'role coordinator'),
            const EndTerminal('t1'),
          ],
        );
      },
    );

    test(
      'when you pick opus high, '
      'then it is Moving to type the pick.',
      () {
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

        expect(
          [run.record.stand.toJson()['kind'], run.effects.last],
          [
            'pick',
            TypeIn(
              't1',
              Typing.pick,
              attempt: run.attempt,
              ask: run.lastAsk,
            ),
          ],
        );
      },
    );

    test(
      'when you pause it, '
      'then its pause asks at once whether it compacts.',
      () {
        run.ask(const Pause());

        expect(
          [(run.record.stand as Pausing).step, run.effects.last],
          [PauseStep.compaction, CheckPauseCompaction(run.attempt)],
        );
      },
    );

    test('when the weekly pause takes it, '
        'then it is Pausing.', () {
      run.ask(const Pause(why: PauseCause.weekly));

      expect(run.phase, AgentPhase.pausing);
    });

    test(
      'when its role starts it fresh, '
      'then it is Moving to a fresh start at once.',
      () {
        run.ask(const StartFresh(byRole: true));

        expect(
          [run.record.stand, run.record.cause],
          [
            const Moving(
              MoveKind.fresh,
              from: Running(),
              step: MoveStep.stopping,
            ),
            const Cause(Asker.server, 'its role starts fresh'),
          ],
        );
      },
    );

    test(
      'when you resume it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'it runs'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you reopen it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Reopen());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not archived'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when auto resume asks for its next try, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the server gives up on its interruption, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const GiveUp());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you detach it from its team, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Detach());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'it isn\'t ended: it stays as it is',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you cancel its pause, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const CancelPause());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'no pause to cancel'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when hc answers the earlier launch attempt 1, '
      'then it ends that untracked terminal and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Launched(1, 't2'));

        expect((asked as Moved).effects, [const EndTerminal('t2')]);
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the agent reports a pick taken for attempt 1, '
      'then it refuses the stale outcome and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const PickTaken(1));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.stale)
              .having((it) => it.reason, 'reason', 'no pick goes in'),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group('Given an agent resting on "t1" whose /compact went in,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const CompactNow());
    });

    test('when its compaction\'s line comes, '
        'then it is Resting.', () {
      run.ask(const Compacted('t1'));

      expect(run.phase, AgentPhase.resting);
    });

    test(
      'when it works on it and hc says idle, '
      'then it is Resting.',
      () {
        run.askAll([
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ]);

        expect(run.phase, AgentPhase.resting);
      },
    );

    test(
      'when a new CLI comes, '
      'then it waits, and relaunches once compacted.',
      () {
        run.ask(const Relaunch(RelaunchCause.newCli));
        final waiting = run.phase;
        run.ask(const Compacted('t1'));

        expect(
          [waiting, run.record.stand.toJson()['kind']],
          [AgentPhase.compacting, 'relaunch'],
        );
      },
    );

    test(
      'when you pause it, '
      'then its pause waits for the compaction\'s end.',
      () {
        run.ask(const Pause());
        final waiting = (run.record.stand as Pausing).step;
        run.ask(const Compacted('t1'));

        expect(
          [waiting, (run.record.stand as Pausing).step],
          [PauseStep.turnEnd, PauseStep.compaction],
        );
      },
    );

    test(
      'when you compact it now, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const CompactNow());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'a compaction goes on'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when the idle rule asks to compact it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const IdleCompact());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'a compaction goes on'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you resume it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'it runs'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when auto resume asks for its next try, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group(
    'Given an agent on "t1" whose turn ended short on capacity, hc saying idle,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
      });

      test(
        'when its next try comes, '
        'then "Continue where you stopped." is typed into its session.',
        () {
          run.ask(const NextTry());

          expect(
            [run.record.stand.toJson()['kind'], run.effects.last],
            [
              'tryAgain',
              TypeIn(
                't1',
                Typing.resumeNote,
                attempt: run.attempt,
                ask: run.lastAsk,
              ),
            ],
          );
        },
      );

      test(
        'when its next try is typed in, '
        'then it is Working, its interruption kept until it gets through.',
        () {
          run.ask(const NextTry());
          run.ask(Typed('t1', ask: run.lastAsk));

          expect(
            [run.phase, run.record.interruption?.cause],
            [AgentPhase.working, InterruptionCause.capacity],
          );
        },
      );

      test(
        'when its next try\'s turn ends unfailed, '
        'then its interruption goes.',
        () {
          run.ask(const NextTry());
          run.askAll([
            Typed('t1', ask: run.lastAsk),
            LaneAnswered('t1', ask: run.lastAsk),
            const TurnEnded('t1'),
          ]);

          expect(run.record.interruption, isNull);
        },
      );

      test('when you resume it, '
          'then it is tried now.', () {
        run.ask(const Resume());

        expect(run.record.stand.toJson()['kind'], 'tryAgain');
      });

      test('when Resume all comes, '
          'then it is tried now.', () {
        run.ask(const Resume(why: ResumeCause.all));

        expect(run.record.stand.toJson()['kind'], 'tryAgain');
      });

      test(
        'when 6 hours pass without getting through, '
        'then it is Stopped and waits for you.',
        () {
          run.pass(const Duration(hours: 6));
          run.ask(const GiveUp());

          expect(
            [run.record.stand, run.record.interruption?.waitsForYouSince],
            [const Stopped(StopWhy.gaveUp), run.now],
          );
        },
      );

      test(
        'when auto resume keeps it, '
        'then its interruption is the kept one.',
        () {
          final kept = interruptionOf(
            InterruptionCause.capacity,
            machineEpoch,
          ).copyWith(attempt: 2);
          run.ask(InterruptionKept(run.record.openInterruption!.id, kept));

          expect(run.record.interruption?.attempt, 2);
        },
      );

      test(
        'when you pause it, '
        'then it is Pausing and its interruption goes.',
        () {
          run.ask(const Pause());

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.pausing, null],
          );
        },
      );

      test(
        'when hc loses its terminal, '
        'then it is still Interrupted, its terminal gone.',
        () {
          run.ask(const TerminalLost('t1'));

          expect(
            [run.phase, run.record.live],
            [AgentPhase.interrupted, null],
          );
        },
      );

      test(
        'when the idle rule asks to compact it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const IdleCompact());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having((it) => it.reason, 'reason', 'not at rest'),
          );
          expect(run.record.toFullJson(), before);
        },
      );

      test(
        'when you compact it now, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const CompactNow());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having(
                  (it) => it.reason,
                  'reason',
                  'no agent running at rest or at work to compact',
                ),
          );
          expect(run.record.toFullJson(), before);
        },
      );

      test(
        'when you reopen it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Reopen());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having((it) => it.reason, 'reason', 'not archived'),
          );
          expect(run.record.toFullJson(), before);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose turn ended short on capacity, still working,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.capacity, machineEpoch),
            ),
          );
      });

      test(
        'when its next try comes, '
        'then it waits for its turn\'s end.',
        () {
          final asked = run.ask(const NextTry());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its turn goes on: the try waits for its end',
            ),
          );
        },
      );
    },
  );

  group('Given an agent on "t1" that hc says is in error,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const Reported('t1', AgentState.error));
    });

    test('when hc says idle, '
        'then it is Resting.', () {
      run.ask(const Reported('t1', AgentState.idle));

      expect(run.phase, AgentPhase.resting);
    });

    test(
      'when your message is typed in, '
      'then it is Working.',
      () {
        run.ask(const YourMessage());
        run.ask(Typed('t1', ask: run.lastAsk));

        expect(run.phase, AgentPhase.working);
      },
    );

    test('when you pause it, '
        'then it is Pausing.', () {
      run.ask(const Pause());

      expect(run.phase, AgentPhase.pausing);
    });

    test('when you stop it, '
        'then its terminal ends.', () {
      run.ask(const Stop());

      expect(run.effects.last, const EndTerminal('t1'));
    });

    test(
      'when you resume it, '
      'then it is Moving to a resume on its session, its terminal ending first (unbuilt/p1 (4)).',
      () {
        run.ask(const Resume());

        expect(
          [run.record.stand, run.effects.last],
          [
            const Moving(
              MoveKind.resume,
              from: Stopped(StopWhy.error),
              step: MoveStep.stopping,
            ),
            const EndTerminal('t1'),
          ],
        );
      },
    );

    test(
      'when you resume it and its terminal ends, '
      'then it launches on its session, as a paused agent resumes.',
      () {
        run.askAll([const Resume(), const ProcessEnded('t1')]);

        expect(run.effects.last, Launch(run.attempt, LaunchKind.resume));
      },
    );

    test(
      'when you resume it, its terminal ends and its new one "t2" reports idle, '
      'then it is Resting on "t2".',
      () {
        run.askAll([const Resume(), const ProcessEnded('t1')]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          [run.phase, run.record.live?.terminal],
          [AgentPhase.resting, 't2'],
        );
      },
    );

    test(
      'when auto resume asks for its next try, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'not interrupted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group('Given an agent launched on "t1" that reported no status in 20 s,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched()
        ..ask(const Launched(1, 't1'))
        ..ask(const SessionKnown('t1'))
        ..pass(AgentMachine.noStatusAfter)
        ..ask(const NoStatus(1));
    });

    test(
      'when you resume it, '
      'then it is Moving to a resume on its session, its terminal ending first.',
      () {
        run.ask(const Resume());

        expect(
          [run.record.stand.toJson()['kind'], run.effects.last],
          ['resume', const EndTerminal('t1')],
        );
      },
    );
  });

  group(
    'Given an agent launched on "t1" that is in error with no session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..ask(const Launched(1, 't1'))
          ..ask(const Reported('t1', AgentState.error));
      });

      test('when you resume it, '
          'then it is refused: it has no session.', () {
        final asked = run.ask(const Resume());

        expect(
          [asked.toString(), run.phase],
          [
            'Refused(refused: stopped with no session to resume)',
            AgentPhase.stopped,
          ],
        );
      });
    },
  );

  group(
    'Given an agent on "t1" stopped after 6 hours of its interruption,',
    () {
      late AgentRun run;

      setUp(() {
        run =
            AgentRun.interruptedOn(
                't1',
                interruptionOf(InterruptionCause.connection, machineEpoch),
              )
              ..pass(const Duration(hours: 6))
              ..ask(const GiveUp());
      });

      test('when you resume it, '
          'then it is tried now.', () {
        run.ask(const Resume());

        expect(
          [run.record.stand.toJson()['kind'], run.effects.last],
          [
            'tryAgain',
            TypeIn(
              't1',
              Typing.resumeNote,
              attempt: run.attempt,
              ask: run.lastAsk,
            ),
          ],
        );
      });

      test('when auto resume\'s next try comes, '
          'then it is refused.', () {
        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Refused>().having(
            (it) => it.reason,
            'reason',
            'it waits for you',
          ),
        );
      });
    },
  );
}
