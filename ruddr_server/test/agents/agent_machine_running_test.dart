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
      'then it is Starting with its terminal up, its first report awaited for 5 minutes.',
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
      'when hc\'s answer is lost and 5 minutes pass with no terminal, '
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
      'when hc\'s answer is lost and 5 minutes pass with no terminal, '
      'then its row still says its launch is unanswered, as hc may still run it.',
      () {
        run.ask(const LaunchLost(1));
        run.pass(AgentMachine.noTerminalAfter);
        run.ask(const NoTerminal(1));

        expect(AgentMachine.rowOf(run.record).launchUnanswered, isTrue);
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
      'when your message comes and its terminal "t1" first reports working, '
      'then the message still waits for its first ready (SPEC §8.3).',
      () {
        run.askAll([
          const YourMessage(),
          const Launched(1, 't1'),
          const Reported('t1', AgentState.working),
        ]);

        expect(
          [run.phase, run.effects.whereType<TypeIn>(), run.record.held],
          [AgentPhase.working, isEmpty, 1],
        );
      },
    );

    test(
      'when your message comes, and its terminal "t1" first reports working, then idle, '
      'then the message is typed in.',
      () {
        run.askAll([
          const YourMessage(),
          const Launched(1, 't1'),
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ]);

        expect(
          run.effects.whereType<TypeIn>().map((it) => (it.terminal, it.what)),
          [('t1', Typing.held)],
        );
      },
    );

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
      'then it refuses with its reason, says to you when to delete it, and keeps the record.',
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
              )
              .having(
                (it) => it.says,
                'says',
                'Its agent is starting. Delete it once it\'s ready.',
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
                'no agent is running to compact',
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

  group(
    'Given a chat launched on Claude whose terminal "t1" ended with code 0 before hc\'s answer came,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..ask(const AttemptEnded(1, terminal: 't1', exitCode: 0));
      });

      test(
        'when nothing else comes, '
        'then it is Ended, its row keeping "t1"\'s address.',
        () {
          expect(
            [run.phase, AgentMachine.rowOf(run.record).hcAddress],
            [AgentPhase.ended, 't1'],
          );
        },
      );

      test(
        'when hc\'s answer then names "t1", '
        'then it changes nothing and ends nothing again.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Launched(1, 't1'));

          expect(
            [
              asked is Refused || (asked as Moved).effects.isEmpty,
              run.record.toFullJson(),
            ],
            [true, before],
          );
        },
      );
    },
  );

  group(
    'Given a chat launched on Claude whose answer hc lost, Ended once 5 minutes passed with no terminal,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()..ask(const LaunchLost(1));
        run.pass(AgentMachine.noTerminalAfter);
        run.ask(const NoTerminal(1));
      });

      test(
        'when its session is brought in again, '
        'then it is Starting again, attempt 1 waiting for hc\'s answer.',
        () {
          run.ask(const Rerun());

          expect(
            [run.phase, run.record.starting?.attempt, run.record.endedAt],
            [AgentPhase.starting, 1, isNull],
          );
        },
      );

      test(
        'when its session is brought in again and hc answers with "t2", '
        'then it is Starting with "t2" up.',
        () {
          run.askAll([const Rerun(), const Launched(1, 't2')]);

          expect(
            [run.phase, run.record.live?.terminal],
            [AgentPhase.starting, 't2'],
          );
        },
      );

      test(
        'when it is brought in again twice, '
        'then the second is refused, its launch no longer stuck.',
        () {
          run.ask(const Rerun());

          final asked = run.ask(const Rerun());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its launch isn\'t stuck',
            ),
          );
        },
      );
    },
  );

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
        'and its transcript, read up to it, tells no failure Ruddr resumes, '
        'then it is Stopped.', () {
      run
        ..ask(const Reported('t1', AgentState.error))
        ..ask(const ErrorRead('t1'));

      expect(
        [run.phase, run.record.stand],
        [AgentPhase.stopped, const Stopped(StopWhy.error)],
      );
    });

    test('when it reports an error its transcript isn\'t read up to yet, '
        'then it is no stop yet: a usage limit\'s line may come (S219).', () {
      run.ask(const Reported('t1', AgentState.error));

      expect(
        [run.record.stand, AgentMachine.stopOf(run.record)],
        [const Running(), null],
      );
    });

    test(
      'when 5 minutes pass with no report, '
      'then it is Stopped for no status.',
      () {
        run.pass(AgentMachine.noStatusAfter);
        run.ask(const NoStatus(1));

        expect(run.record.stand, const Stopped(StopWhy.noStatus));
      },
    );

    test('when its process exits with code 0, '
        'then it is Ended.', () {
      run.ask(const ProcessEnded('t1', exitCode: 0));

      expect(run.phase, AgentPhase.ended);
    });

    /// What was typed into its terminals, in order.
    List<(String, Typing)> typed() => [
      for (final it in run.effects.whereType<TypeIn>()) (it.terminal, it.what),
    ];

    test(
      'when your message comes, '
      'then it waits, nothing typed into "t1" before its first word (S899).',
      () {
        run.ask(const YourMessage());

        expect((typed().length, run.record.held), (0, 1));
      },
    );

    test(
      'when your message comes, and "t1" first rests, '
      'then it is typed in, once (S899).',
      () {
        run.askAll([
          const YourMessage(),
          const Reported('t1', AgentState.idle),
        ]);

        expect(typed(), [('t1', Typing.held)]);
      },
    );

    test(
      'when another agent\'s message comes, '
      'then it waits, nothing typed into "t1" before its first word (S899).',
      () {
        run.ask(const TheirMessage());

        expect((typed().length, run.record.held), (0, 1));
      },
    );

    test(
      'when another agent\'s message comes, and "t1" first rests, '
      'then it is typed in, once (S899).',
      () {
        run.askAll([
          const TheirMessage(),
          const Reported('t1', AgentState.idle),
        ]);

        expect(typed(), [('t1', Typing.held)]);
      },
    );

    test(
      'when 5 minutes pass with no word of its agent\'s, and your message comes, '
      'then it waits, its chat stopped for no status (S899).',
      () {
        run.pass(AgentMachine.noStatusAfter);
        run.askAll([const NoStatus(1), const YourMessage()]);

        expect(
          (typed().length, run.record.held, run.record.stand),
          (0, 1, const Stopped(StopWhy.noStatus)),
        );
      },
    );

    test(
      'when you pause it before its first word, and your message comes, '
      'then it waits, nothing typed into "t1" (S899).',
      () {
        run.askAll([const Pause(), const YourMessage()]);

        expect((typed().length, run.record.held), (0, 1));
      },
    );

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

    // Today's behaviour (S168, the blanket rule): stopped as Stop stops
    // one, it reads ended once its process ended (pause_one_test).
    test(
      'when you pause it, a minute passes with no session, and its process ends, '
      'then its terminal was ended, and it is Ended.',
      () {
        run.ask(const Pause());
        run.pass(AgentMachine.noSessionAfter);
        final mark = run.effects.length;
        run.ask(NoSession(run.attempt));
        final ended = run.effects.sublist(mark);
        run.ask(const ProcessEnded('t1'));

        expect(
          [ended, run.phase],
          [
            [const EndTerminal('t1')],
            AgentPhase.ended,
          ],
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

    // Today's behaviour (S168, the coordinator's ruling 2026-11-24): one
    // whose launch hc answered is no longer on its way, as chat_delete_test
    // deletes a chat whose agent hasn't reported yet.
    test(
      'when you delete it, '
      'then it is deleted, its terminal ended.',
      () {
        final asked = run.ask(const Delete());

        expect(
          [
            run.record.deleted,
            (asked as Moved).effects.whereType<EndTerminal>().single.terminal,
          ],
          [true, 't1'],
        );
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

    test(
      'when you pause it and hc, coming back, has its session named, '
      'then its pause goes on past its turn\'s end, its terminal ended.',
      () {
        run
          ..ask(const Pause())
          ..hcBack([
            HcTerminal(
              't1',
              createdAt: run.now,
              status: AgentState.idle,
              named: true,
            ),
          ]);

        expect(
          [(run.record.stand as Pausing).step, run.effects.last],
          [PauseStep.stop, const EndTerminal('t1')],
        );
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
        'and its transcript, read up to it, tells no failure Ruddr resumes, '
        'then it is Stopped.', () {
      run
        ..ask(const Reported('t1', AgentState.error))
        ..ask(const ErrorRead('t1'));

      expect(run.record.stand, const Stopped(StopWhy.error));
    });

    test(
      'when its turn ends short on a lost connection, and hc then says it is in error, '
      'then it is Interrupted with that interruption, hc telling the same failure.',
      () {
        run.askAll([
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.connection, run.now),
          ),
          const Reported('t1', AgentState.error),
        ]);

        expect(
          [run.record.stand, run.record.interruption?.cause],
          [const Interrupted(), InterruptionCause.connection],
        );
      },
    );

    test(
      'when hc says it is in error, and its turn then ends short on a lost connection, '
      'then it is Interrupted with that interruption.',
      () {
        run.askAll([
          const Reported('t1', AgentState.error),
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.connection, run.now),
          ),
        ]);

        expect(
          [run.record.stand, run.record.interruption?.cause],
          [const Interrupted(), InterruptionCause.connection],
        );
      },
    );

    test(
      'when its turn ends short on a lost connection, hc then says it is in error, and its try is asked, '
      'then the try is taken, typing "Continue where you stopped." into "t1".',
      () {
        run.askAll([
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.connection, run.now),
          ),
          const Reported('t1', AgentState.error),
        ]);

        final asked = run.ask(const NextTry());

        expect(
          asked,
          isA<Moved>().having((it) => it.effects, 'effects', [
            TypeIn(
              't1',
              Typing.resumeNote,
              attempt: run.attempt,
              ask: run.lastAsk,
            ),
          ]),
        );
      },
    );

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

    // Row 16 corrected (S99, the coordinator's ruling 2026-11-24): a
    // terminal lost after its first report pauses its agent on its session.
    test(
      'when hc loses its terminal, '
      'then it is Paused on its session, its terminal gone.',
      () {
        run.ask(const TerminalLost('t1'));

        expect(
          [run.phase, run.record.live, run.record.pausedAt],
          [AgentPhase.paused, null, run.now],
        );
      },
    );

    test('when its process exits with code 0, '
        'then it is Ended.', () {
      run.ask(const ProcessEnded('t1', exitCode: 0));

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

    // The turn it works on began after the stretch the idle rule was timed
    // from: the stretch ended (compaction.md, Each compactor).
    test(
      'when the idle rule asks to compact it, '
      'then it refuses, its stretch ended, and nothing is typed.',
      () {
        final asked = run.ask(const IdleCompact());

        expect(
          [
            asked,
            run.record.compactions,
            run.effects.whereType<TypeIn>().where(
              (it) => it.what == Typing.compact,
            ),
          ],
          [isA<Refused>(), isEmpty, isEmpty],
        );
      },
    );

    test(
      'when its turn ends, hc still saying it works, and the idle rule then asks to compact it, '
      'then its ask is owed till its rest, nothing typed (compaction.md, Each compactor).',
      () {
        run.askAll([const TurnEnded('t1'), const IdleCompact()]);

        expect(
          [
            for (final it in run.record.compactions) (it.phase, it.terminal),
            run.effects.whereType<TypeIn>().where(
              (it) => it.what == Typing.compact,
            ),
          ],
          [(CompactionPhase.owed, 't1'), isEmpty],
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

  group('Given an agent at work on "t1", pausing for your Pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')..ask(const Pause());
    });

    test(
      'when you start it fresh, '
      'then it says to you that it\'s pausing, and when to start it fresh.',
      () {
        final asked = run.ask(const StartFresh());

        expect(
          asked,
          isA<Refused>().having(
            (it) => it.says,
            'says',
            'It\'s pausing. Start it fresh once it\'s paused.',
          ),
        );
      },
    );

    test(
      'when you give it the role "coordinator", '
      'then it says to you that it\'s pausing, and when to give it one.',
      () {
        final asked = run.ask(const TakeRole('coordinator'));

        expect(
          asked,
          isA<Refused>().having(
            (it) => it.says,
            'says',
            'It\'s pausing. Give it a role once it\'s paused.',
          ),
        );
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
      'then its terminal ends as it stands (S751).',
      () {
        run.ask(const Pause(now: true));

        expect(run.effects.last, const EndTerminal('t1'));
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
        'then its pause ends its terminal.',
        () {
          run.askAll([
            const Pause(why: PauseCause.pauseAll),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [(run.record.stand as Pausing).step, run.effects.last],
            [PauseStep.stop, const EndTerminal('t1')],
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
      'when a message is held for it and your message then comes, '
      'then yours waits behind it, held, in its line (§22).',
      () {
        run.ask(const Held());
        final typed = run.effects.whereType<TypeIn>().length;

        run.ask(const YourMessage());

        expect(
          [run.effects.whereType<TypeIn>().length, run.record.held],
          [typed, 2],
        );
      },
    );

    test(
      'when a message is held for it and another agent\'s then comes, '
      'then theirs waits behind it, held, in its line (§22).',
      () {
        run.ask(const Held());
        final typed = run.effects.whereType<TypeIn>().length;

        run.ask(const TheirMessage());

        expect(
          [run.effects.whereType<TypeIn>().length, run.record.held],
          [typed, 2],
        );
      },
    );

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
      'then its terminal is ended at once.',
      () {
        run.ask(const Pause());

        expect(
          [(run.record.stand as Pausing).step, run.effects.last],
          [PauseStep.stop, const EndTerminal('t1')],
        );
      },
    );

    test(
      'when it leaves `sleep 300` running and Pause all takes it, compacting large contexts first, '
      'then its pause asks at once whether it compacts.',
      () {
        run.ask(AgentRun.leaves('t1', 'sleep 300'));
        run.ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));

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
      'when its role starts it fresh, hc refuses the fresh launch, and you resume it, '
      'then it comes back fresh, its role\'s fresh start still owed (S125).',
      () {
        run.ask(const StartFresh(byRole: true));
        run.ask(const ProcessEnded('t1'));
        run.ask(LaunchRefused(run.attempt, 'spawn_failed'));
        final refused = run.phase;

        run.ask(const Resume());

        expect(
          [refused, run.effects.whereType<Launch>().last.kind],
          [AgentPhase.paused, LaunchKind.fresh],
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

  group(
    'Given an agent resting on "t1" whose coordinator\'s /compact went in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const CompactNow(focus: 'Keep S168.', by: Asker.agent));
        run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
      });

      test('when its compaction\'s line comes, '
          'then it is Resting.', () {
        run.ask(const Compacted('t1'));

        expect(run.phase, AgentPhase.resting);
      });

      test('when its context drops between two readings, '
          'then it is Resting.', () {
        run.ask(const ContextDropped('t1'));

        expect(run.phase, AgentPhase.resting);
      });

      // Any proof ends it, as every compaction's (compaction.md, One path):
      // S175's rule of its own evidence alone went.
      test(
        'when it works on it and hc says idle, '
        'then it is Resting, its compaction done.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [run.phase, run.record.compactions.last.phase],
            [AgentPhase.resting, CompactionPhase.compacted],
          );
        },
      );

      // Not seen (compaction-path/p2 A).
      test('when its limit passes with no proof, '
          'then it is Resting, its compaction not seen.', () {
        run.ask(run.record.compaction!.deadline!.move);

        expect(
          [run.phase, run.record.compactions.last.phase],
          [AgentPhase.resting, CompactionPhase.notSeen],
        );
      });

      // A restart reads its record as it was (compaction.md, One path).
      test(
        'when hc takes it and the server restarts with hc saying "t1" is idle, '
        'then it is still Compacting, for want of its proof.',
        () {
          run.ask(Typed('t1', ask: run.lastAsk));
          run.restart([
            HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.compacting);
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" whose coordinator\'s /compact went in, another agent\'s message held behind it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const CompactNow(focus: 'Keep S168.', by: Asker.agent));
        run
          ..ask(Handed('t1', ask: run.lastAsk, at: run.now))
          ..ask(const TheirMessage());
      });

      test('when its wait for evidence passes with none, '
          'then the held message goes in.', () {
        run.ask(run.record.compaction!.deadline!.move);

        expect(
          run.effects.last,
          TypeIn('t1', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" whose coordinator\'s /compact is asked, not yet handed to hc,',
    () {
      late AgentRun run;
      late int asked;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const CompactNow(focus: 'Keep S168.', by: Asker.agent));
        asked = run.lastAsk;
      });

      test(
        'when its context drops between two readings, '
        'then it is still Compacting, its /compact still to go in.',
        () {
          run.ask(const ContextDropped('t1'));

          expect(
            [run.phase, run.record.compaction?.phase],
            [AgentPhase.compacting, CompactionPhase.asked],
          );
        },
      );

      test(
        'when the server restarts with hc saying "t1" is idle, '
        'then its /compact is asked again.',
        () {
          run.restart([
            HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
          ]);

          expect(
            [run.effects.last, run.lastAsk == asked],
            [TypeIn('t1', Typing.compact, ask: run.lastAsk), false],
          );
        },
      );
    },
  );

  group('Given an agent at work on "t1" as a server before S168 stopped,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    test(
      'when the server restarts with hc saying "t1" is idle and a message that server held for it on disk alone, '
      'then the message goes in.',
      () {
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ], held: 1);

        expect(
          run.effects.last,
          TypeIn('t1', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      },
    );
  });

  group('Given an agent resting on "t1" whose /compact went in,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const CompactNow());
      run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
    });

    test('when its compaction\'s line comes, '
        'then it is Resting.', () {
      run.ask(const Compacted('t1'));

      expect(run.phase, AgentPhase.resting);
    });

    test('when its context drops between two readings, '
        'then it is Resting.', () {
      run.ask(const ContextDropped('t1'));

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
          [PauseStep.turnEnd, PauseStep.stop],
        );
      },
    );

    // Asks join (compaction.md, One path): one /compact answers them all.
    test(
      'when you compact it now, '
      'then your ask joins the compaction under way, no /compact typed again.',
      () {
        final typed = run.effects.whereType<TypeIn>().length;

        run.ask(const CompactNow());

        expect(
          [
            for (final it in run.record.compactions)
              [for (final ask in it.asks) ask.cause],
            run.effects.whereType<TypeIn>().length,
          ],
          [
            [CompactionFor.you, CompactionFor.you],
            typed,
          ],
        );
      },
    );

    test(
      'when the idle rule asks to compact it, '
      'then its ask joins the compaction under way, no /compact typed again.',
      () {
        final typed = run.effects.whereType<TypeIn>().length;

        run.ask(const IdleCompact());

        expect(
          [
            for (final it in run.record.compactions)
              [for (final ask in it.asks) ask.cause],
            run.effects.whereType<TypeIn>().length,
          ],
          [
            [CompactionFor.you, CompactionFor.idle],
            typed,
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

      // Its failure read before hc's answer to the try's typing, as when
      // the agent fails at once (S168, auto_resume_limits_test).
      test(
        'when its next try is typed, its turn fails again before hc answers the typing, and hc then answers it, '
        'then it is Interrupted, no turn working, its next try armed.',
        () {
          run.ask(const NextTry());
          final ask = run.lastAsk;
          run.askAll([
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.capacity, run.now),
            ),
            LaneAnswered('t1', ask: ask),
          ]);

          expect(
            [
              run.record.stand,
              run.record.liveTurns,
              run.record.interruption?.nextTryAt,
            ],
            [const Interrupted(), isEmpty, isNotNull],
          );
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

      // Row 16 corrected (S99, the coordinator's ruling 2026-11-24): it
      // pauses; its interruption stays, to go on from the pause (S233;
      // startup/p2 A).
      test(
        'when hc loses its terminal, '
        'then it is Paused, its terminal gone, its capacity interruption kept to go on from the pause.',
        () {
          run.ask(const TerminalLost('t1'));

          expect(
            [run.phase, run.record.live, run.record.interruption?.cause],
            [AgentPhase.paused, null, InterruptionCause.capacity],
          );
        },
      );

      test(
        'when hc loses its terminal and you archive it, '
        'then it is Paused, archived, its interruption gone with the archive.',
        () {
          run.askAll([const TerminalLost('t1'), const Archive()]);

          expect(
            [run.phase, run.record.archived, run.record.interruption],
            [AgentPhase.paused, true, null],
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
                .having(
                  (it) => it.reason,
                  'reason',
                  'no agent is running to compact',
                ),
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
                  'no agent is running to compact',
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

  group('Given an agent on "t1" that hc says is in error, '
      'and its transcript read up to it,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const Reported('t1', AgentState.error))
        ..ask(const ErrorRead('t1'));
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

  group(
    'Given an agent launched on "t1" that reported no status in 5 minutes,',
    () {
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
    },
  );

  group(
    'Given an agent launched on "t1" that is in error with no session, '
    'and its transcript read up to it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..ask(const Launched(1, 't1'))
          ..ask(const Reported('t1', AgentState.error))
          ..ask(const ErrorRead('t1'));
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
