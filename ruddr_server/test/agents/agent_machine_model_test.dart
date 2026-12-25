import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// The agreed model's cases (S156 round 7, `.fidelity/s156-model.md`, A7)
/// that no other test pins as it says them. Cases 1 to 4 are round 6's
/// repros in `agent_machine_regressions_test.dart`; 12's typed note and 14
/// are in `agent_machine_running_test.dart`.
void main() {
  // A7, 6: an expired launch keeps its expiry while its terminal is the
  // tracked one, until its first status, or a newer attempt, takes over.
  group(
    'Given an agent launched on "t1", its session named, whose first report never came in 5 minutes,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([const Launched(1, 't1'), const SessionKnown('t1')])
          ..pass(AgentMachine.noStatusAfter)
          ..ask(const NoStatus(1));
      });

      test(
        'when hc tells "t1" again, '
        'then it stays Stopped for no status: "t1" is still its terminal.',
        () {
          run.ask(const Launched(1, 't1'));

          expect(run.record.stand, const Stopped(StopWhy.noStatus));
        },
      );

      test(
        'when "t1" reports idle at last, '
        'then it is Resting: its first status settles the expiry.',
        () {
          run.ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );

      test(
        'when you resume it, its old terminal ends, and its new terminal "t2" reports idle, '
        'then it is Resting on "t2": the newer attempt took over.',
        () {
          run.ask(const Resume());
          run.askAll([
            const ProcessEnded('t1'),
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [run.phase, run.record.live?.terminal],
            [AgentPhase.resting, 't2'],
          );
        },
      );
    },
  );

  // A7, 7: a held batch typed and answered still goes by its HeldGone.
  group(
    'Given an agent paused from "t1" with your message held, resumed on "t2" where its held typing went in and was answered,',
    () {
      late AgentRun run;
      late int batch;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..askAll([const YourMessage(), const Resume()]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
        batch = run.lastBatch;
        run.ask(LaneAnswered('t2', ask: run.lastAsk));
      });

      test(
        'when its batch\'s messages went, '
        'then nothing is held: its HeldGone finds the batch.',
        () {
          run.ask(HeldGone(batch));

          expect(run.record.held, 0);
        },
      );

      group(
        'when its batch\'s messages went, and that HeldGone comes again,',
        () {
          late Object before;

          setUp(() {
            run.ask(HeldGone(batch));
            before = run.record.toFullJson();
            run.ask(HeldGone(batch));
          });

          test('then the replay changes nothing.', () {
            expect(run.record.toFullJson(), before);
          });
        },
      );
    },
  );

  // A7, 8: a Resume that succeeded took its pause's place.
  group(
    'Given an agent paused from "t1" that you resumed, its resume joined on "t2",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
      });

      // Row 16 corrected (S99, the coordinator's ruling 2026-11-24): the
      // loss pauses it anew, the server's pause, not yours.
      test(
        'when hc loses "t2", '
        'then it is Paused by the server, with no interruption: the pause you resumed went once the resume joined.',
        () {
          run.ask(const TerminalLost('t2'));

          expect(
            [run.record.stand, run.record.interruption],
            [const Paused(PauseCause.server), null],
          );
        },
      );
    },
  );

  // A7, 9: a launch report for an attempt that isn't the open one.
  group('Given an agent resting on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    group('when hc answers its first attempt again with "t0",', () {
      late Object before;
      late Asked asked;

      setUp(() {
        before = run.record.toFullJson();
        asked = run.ask(const Launched(1, 't0'));
      });

      test('then "t0" is ended.', () {
        expect((asked as Moved).effects, [const EndTerminal('t0')]);
      });

      test('then nothing else changes.', () {
        expect(run.record.toFullJson(), before);
      });
    });
  });

  // A7, 10: a restart restores the records as stored; squaring them with
  // hc is ordinary steps.
  group('Given an agent resting on "t1" whose server stopped,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    // Row 16 corrected (S99, the coordinator's ruling 2026-11-24).
    test(
      'when the server starts again and hc runs nothing of it, '
      'then it is Paused on its session, as hc losing "t1" makes it.',
      () {
        run.restart(const []);

        expect(
          [run.phase, run.record.live, run.record.interruption],
          [AgentPhase.paused, null, null],
        );
      },
    );

    test(
      'when the server starts again and hc runs "t1" at work, '
      'then it is Working on it, its records as stored.',
      () {
        run.restart([
          HcTerminal('t1', createdAt: machineEpoch, status: AgentState.working),
        ]);

        expect(
          [run.phase, run.record.live?.terminal, run.record.hasSession],
          [AgentPhase.working, 't1', true],
        );
      },
    );
  });

  // A7, 11: an interruption given up reads Stopped. Row 16 corrected (S99,
  // the coordinator's ruling 2026-11-24): with no live terminal it is
  // paused, with no interruption to give up.
  group(
    'Given an agent whose terminal "t1" went with hc 6 hours ago, paused on its session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const TerminalLost('t1'));
        run.pass(const Duration(hours: 6));
      });

      test(
        'when auto resume gives up, '
        'then it is refused, and the agent stays Paused with no interruption.',
        () {
          final asked = run.ask(const GiveUp());

          expect(
            [(asked as Refused).kind, run.phase, run.record.interruption],
            [Refusal.refused, AgentPhase.paused, null],
          );
        },
      );
    },
  );

  // A7, 12: a try's note's turn is newer than the interruption, which
  // stays open until that turn ends.
  group(
    'Given an agent on "t1" whose turn ended short on capacity, its next try typed in and answered, its transcript showing the note taken,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        )..ask(const NextTry());
        run.askAll([
          Sending('t1', ask: run.lastAsk, form: 'the note'),
          Typed('t1', ask: run.lastAsk),
          LaneAnswered('t1', ask: run.lastAsk),
          Took('t1', form: 'the note', at: run.now),
        ]);
      });

      test(
        'when hc says it works, '
        'then it is Working, its interruption kept.',
        () {
          run.ask(const Reported('t1', AgentState.working));

          expect(
            [run.phase, run.record.interruption?.cause],
            [AgentPhase.working, InterruptionCause.capacity],
          );
        },
      );

      test(
        'when that turn ends with hc idle, '
        'then it is Resting, its interruption closed.',
        () {
          run.pass(const Duration(seconds: 1));
          run.askAll([
            const Reported('t1', AgentState.idle),
            TurnEnded('t1', at: run.now),
          ]);

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.resting, null],
          );
        },
      );
    },
  );

  // A7, 13: among its own open records, the newest decides; an older
  // record's later outcome changes the stand only if nothing newer is open.
  group(
    'Given a resting agent on "t1" whose compaction you asked went in, then your message typed in and answered,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
        final compact = run.lastAsk;
        run.askAll([
          Typed('t1', ask: compact),
          LaneAnswered('t1', ask: compact),
          const YourMessage(),
        ]);
        run.askAll([
          Typed('t1', ask: run.lastAsk),
          LaneAnswered('t1', ask: run.lastAsk),
        ]);
      });

      test(
        'when your message\'s turn fails on capacity, '
        'then it is Interrupted: the failure is newer than the compaction.',
        () {
          run.ask(
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.capacity, machineEpoch),
            ),
          );

          expect(run.phase, AgentPhase.interrupted);
        },
      );

      group(
        'when your message\'s turn fails on capacity, and then the compaction\'s line comes,',
        () {
          setUp(() {
            run.askAll([
              TurnFailed(
                't1',
                interruptionOf(InterruptionCause.capacity, machineEpoch),
              ),
              const Compacted('t1'),
            ]);
          });

          test(
            'then it stays Interrupted, the compaction closed.',
            () {
              expect(
                [
                  run.phase,
                  run.record.compactions.where((it) => it.open),
                ],
                [AgentPhase.interrupted, isEmpty],
              );
            },
          );
        },
      );

      test(
        'when your message\'s turn ends, '
        'then it is Compacting again until the compaction\'s line comes.',
        () {
          run.ask(const TurnEnded('t1'));

          expect(run.phase, AgentPhase.compacting);
        },
      );
    },
  );

  // A7, 15: a turn typed after a given-up interruption is newer than it.
  group(
    'Given an agent on "t1" whose interruption auto resume gave up after 6 hours,',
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

      test(
        'when your message is typed in, '
        'then it is Working: its turn is newer than the interruption.',
        () {
          run.ask(const YourMessage());
          run.ask(Typed('t1', ask: run.lastAsk));

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when your message is typed in and answered, its transcript shows it taken, and its turn ends with hc idle, '
        'then it is Resting, the interruption closed: a later turn got through.',
        () {
          run.ask(const YourMessage());
          run.askAll([
            Sending('t1', ask: run.lastAsk, form: 'your message'),
            Typed('t1', ask: run.lastAsk),
            LaneAnswered('t1', ask: run.lastAsk),
            Took('t1', form: 'your message', at: run.now),
          ]);
          run.pass(const Duration(seconds: 1));
          run.askAll([
            const Reported('t1', AgentState.idle),
            TurnEnded('t1', at: run.now),
          ]);

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.resting, null],
          );
        },
      );
    },
  );

  // What today's machine does, pinned where round 7's mutants of the record
  // core found no test: each group is one mutant's case.

  group(
    'Given an agent paused from "t1" with your message held, resumed on "t2" where its held typing went in and was answered,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..askAll([const YourMessage(), const Resume()]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
        run.ask(LaneAnswered('t2', ask: run.lastAsk));
      });

      test(
        'when its turn ends with hc idle, before the batch\'s messages went, '
        'then it is Working: they still count.',
        () {
          run.askAll([
            const Reported('t2', AgentState.working),
            const Reported('t2', AgentState.idle),
            const TurnEnded('t2'),
          ]);

          expect(run.phase, AgentPhase.working);
        },
      );

      test(
        'when you pause it again and another agent\'s message comes, '
        'then both messages are held: the batch typed stays until it goes.',
        () {
          run.askAll([const Pause(), const TheirMessage()]);

          expect(run.record.held, 2);
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose turn ended short on capacity, hc idle,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
      });

      test(
        'when hc says it works, '
        'then it is Working, its interruption kept: a turn came another way.',
        () {
          run.ask(const Reported('t1', AgentState.working));

          expect(
            [run.phase, run.record.interruption?.cause],
            [AgentPhase.working, InterruptionCause.capacity],
          );
        },
      );

      test(
        'when its next try\'s note is asked, and hc says it works before the lane tells it typed, '
        'then its try is still typing the note.',
        () {
          run.askAll([
            const NextTry(),
            const Reported('t1', AgentState.working),
          ]);

          expect(run.record.stand.toJson()['step'], 'typing');
        },
      );
    },
  );

  group('Given an agent resting on "t1" that the weekly pause takes,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const Pause(why: PauseCause.weekly));
    });

    test(
      'when hc says it works, '
      'then the weekly pause is called off by that turn.',
      () {
        run.ask(const Reported('t1', AgentState.working));

        expect(
          [run.phase, run.logs.last.cause],
          [
            AgentPhase.working,
            const Cause(Asker.agent, 'a turn called off the weekly pause'),
          ],
        );
      },
    );
  });

  group(
    'Given a resting agent on "t1" whose compaction you asked went in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
        run.ask(Typed('t1', ask: run.lastAsk));
      });

      test(
        'when hc says it works, '
        'then it is Compacting, working on its compaction.',
        () {
          run.ask(const Reported('t1', AgentState.working));

          expect(
            [run.phase, (run.record.stand as Compacting).worked],
            [AgentPhase.compacting, true],
          );
        },
      );

      test(
        'when hc says idle again before it worked on it, '
        'then it is still Compacting.',
        () {
          run.ask(const Reported('t1', AgentState.idle));

          expect(run.phase, AgentPhase.compacting);
        },
      );
    },
  );

  group('Given a chat launched on Claude, its terminal "t1" up,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched()..ask(const Launched(1, 't1'));
    });

    test(
      'when hc tells its status as unknown, '
      'then it is still Starting.',
      () {
        run.ask(const Reported('t1', AgentState.unknown));

        expect(run.phase, AgentPhase.starting);
      },
    );

    test(
      'when you pause it before its first report, and then its no-status timer fires, '
      'then the timer is refused as stale: the pause took over from the launch.',
      () {
        run.ask(const Pause());

        final asked = run.ask(const NoStatus(1));

        expect(
          asked,
          isA<Refused>().having((it) => it.kind, 'kind', Refusal.stale),
        );
      },
    );
  });

  group(
    'Given an agent on "t1" whose interruption auto resume gave up after 6 hours,',
    () {
      late AgentRun run;
      late DateTime gaveUp;

      setUp(() {
        run =
            AgentRun.interruptedOn(
                't1',
                interruptionOf(InterruptionCause.connection, machineEpoch),
              )
              ..pass(const Duration(hours: 6))
              ..ask(const GiveUp());
        gaveUp = run.now;
      });

      test(
        'when another turn fails on "t1" a minute later, '
        'then it is still Stopped, waiting for you since it gave up.',
        () {
          run.pass(const Duration(minutes: 1));
          run.ask(
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.connection, run.now),
            ),
          );

          expect(
            [run.record.stand, run.record.interruption?.waitsForYouSince],
            [const Stopped(StopWhy.gaveUp), gaveUp],
          );
        },
      );
    },
  );

  group(
    'Given an agent at work on "t1" whose terminal went with hc, your resume relaunching it on "t2",',
    () {
      late AgentRun run;

      // Row 16 corrected (S99, the coordinator's ruling 2026-11-24): the
      // loss paused it, and your resume brings it back, not a try.
      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([const TerminalLost('t1'), const Resume()]);
        run.ask(Launched(run.attempt, 't2'));
      });

      test(
        'when a turn fails on "t2" before it reports, and then it reports idle, '
        'then it is Interrupted with no note typed: the failure came while it joined.',
        () {
          final mark = run.effects.length;
          run.askAll([
            TurnFailed(
              't2',
              interruptionOf(InterruptionCause.capacity, machineEpoch),
            ),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [run.phase, run.effects.sublist(mark).whereType<TypeIn>()],
            [AgentPhase.interrupted, isEmpty],
          );
        },
      );
    },
  );

  group('Given an agent at work on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    test(
      'when you give it the role "coordinator", '
      'then it keeps working: the relaunch waits for its rest.',
      () {
        final mark = run.effects.length;
        run.ask(const TakeRole('coordinator'));

        expect(
          [run.phase, run.effects.sublist(mark)],
          [AgentPhase.working, isEmpty],
        );
      },
    );
  });

  group('Given an agent paused from "t1" that you resume,', () {
    late AgentRun run;
    late int attempt;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..ask(const Resume());
      attempt = run.attempt;
    });

    test(
      'when hc refuses its launch a minute later, '
      'then it is Paused, its row dated at the refusal.',
      () {
        run.pass(const Duration(minutes: 1));
        run.ask(LaunchRefused(attempt, 'hc is starting'));

        expect(
          [run.record.stand, AgentMachine.wireOf(run.record).pausedAt],
          [const Paused(PauseCause.you), run.now],
        );
      },
    );

    // Today's behaviour (S168, the blanket rule; detach_test): a terminal
    // gone before its first report is Ended, at a restart too, nothing
    // launched again. Your resume of it alone is; one Resume all let go of
    // launches again (S700; machine_restart_lift_test).
    test(
      'when its new terminal "t2" comes, and the server starts again with hc running nothing of it before "t2" reports, '
      'then nothing launches again, and it is Ended.',
      () {
        run.ask(Launched(attempt, 't2'));
        final mark = run.effects.length;
        run.restart(const []);

        expect(
          [run.effects.sublist(mark).whereType<Launch>(), run.phase],
          [isEmpty, AgentPhase.ended],
        );
      },
    );
  });

  group('Given an agent paused from "t1" by your Pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1');
    });

    test(
      'when you delete it, '
      'then it is Ended.',
      () {
        run.ask(const Delete());

        expect(run.phase, AgentPhase.ended);
      },
    );
  });

  // A1 and A2: failures keep their identity; repeated reports keep waits.
  group(
    'Given a capacity interruption followed by a newer login interruption on "t1",',
    () {
      late AgentRun run;
      late int oldFailure;
      late Interruption oldBookkeeping;
      late Map<String, Object?> newer;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
        oldFailure = run.record.openInterruption!.id;
        oldBookkeeping = run.record.interruption!.copyWith(attempt: 1);
        run
          ..pass(const Duration(minutes: 2))
          ..ask(const Typed('t1'))
          ..ask(
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.login, run.now),
            ),
          );
        newer = run.record.openInterruption!.toJson();
      });

      test(
        'when bookkeeping for the old capacity interruption arrives late, '
        'then the newer login interruption stays unchanged.',
        () {
          run.ask(InterruptionKept(oldFailure, oldBookkeeping));

          expect(run.record.openInterruption!.toJson(), newer);
        },
      );
    },
  );

  group('Given a first launch lost with its no-terminal deadline armed,', () {
    late AgentRun run;
    late Map<String, Object?> deadline;

    setUp(() {
      run = AgentRun.launched()..ask(const LaunchLost(1));
      deadline = run.record.deadlines.single.toJson();
    });

    test(
      'when the lost report repeats five seconds later, '
      'then the original deadline stays unchanged.',
      () {
        run
          ..pass(const Duration(seconds: 5))
          ..ask(const LaunchLost(1));

        expect(run.record.deadlines.single.toJson(), deadline);
      },
    );
  });

  group('Given a capacity interruption on "t1" followed by a new turn,', () {
    late AgentRun run;

    setUp(() {
      run =
          AgentRun.interruptedOn(
              't1',
              interruptionOf(InterruptionCause.capacity, machineEpoch),
            )
            ..pass(const Duration(minutes: 2))
            ..ask(const Typed('t1'));
    });

    test(
      'when the new turn fails on login, '
      'then the login interruption replaces the capacity record.',
      () {
        final login = interruptionOf(InterruptionCause.login, run.now);
        run.ask(TurnFailed('t1', login));

        expect(
          run.record.interruptions.map((it) => it.interruption.toJson()),
          [login.toJson()],
        );
      },
    );
  });

  // What round 8's mutants of the lookup found no test for: each group is
  // one mutant's case.

  group('Given an agent resting on "t1" whose pick is being typed,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(Pick(RunsOn(model: 'sonnet', effort: 'low')));
    });

    // Row 16 corrected (S99, the coordinator's ruling 2026-11-24).
    test(
      'when hc loses "t1", '
      'then it is Paused on its session, with no interruption: a typing doesn\'t take its terminal\'s end.',
      () {
        run.ask(const TerminalLost('t1'));

        expect(
          [run.phase, run.record.interruption],
          [AgentPhase.paused, null],
        );
      },
    );
  });

  group('Given an agent resting on "t1" whose turn your message began,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const YourMessage());
      run.ask(Typed('t1', ask: run.lastAsk));
    });

    test(
      'when hc says it works, '
      'then that turn is its one turn: hc\'s working is its work.',
      () {
        run.ask(const Reported('t1', AgentState.working));

        expect(
          [
            for (final it in run.record.turns)
              if (it.open) it.typed,
          ],
          [true],
        );
      },
    );
  });

  group(
    'Given a Codex agent whose turn on "t1" ended, paused, given a role and resumed,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
            const Pause(),
          ]);
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);
        run.askAll([const TakeRole('coordinator'), const Resume()]);
      });

      test(
        'when its terminal "t2" first says it works, '
        'then it is Working, its role\'s compaction owed for its rest.',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.working),
          ]);

          expect(
            [run.phase, run.record.pending.compactForRole],
            [AgentPhase.working, true],
          );
        },
      );
    },
  );

  group(
    'Given a chat launched on Claude whose hc answer was lost, then came with "t1",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([const LaunchLost(1), const Launched(1, 't1')]);
      });

      test(
        'when the lost answer\'s wait for a terminal ends, '
        'then it refuses the stale outcome and keeps the record: its terminal came.',
        () {
          run.pass(AgentMachine.noTerminalAfter);
          final before = run.record.toFullJson();

          final asked = run.ask(const NoTerminal(1));

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.stale)
                .having((it) => it.reason, 'reason', 'its terminal came'),
          );
          expect(run.record.toFullJson(), before);
        },
      );
    },
  );

  group(
    'Given a chat launched on Claude, its terminal "t1" up, paused before its agent named its session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..askAll([const Launched(1, 't1'), const Pause()]);
      });

      test(
        'when its agent names its session and the minute passes, '
        'then the no-session wait refuses the stale outcome and keeps the record.',
        () {
          run.ask(const SessionKnown('t1'));
          run.pass(AgentMachine.noSessionAfter);
          final before = run.record.toFullJson();

          final asked = run.ask(NoSession(run.attempt));

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.stale)
                .having((it) => it.reason, 'reason', 'it has its session'),
          );
          expect(run.record.toFullJson(), before);
        },
      );
    },
  );

  // The deep sweep's seed 2 (20,000 runs of 300 steps), shortened. Today's
  // behaviour (S168, the coordinator's ruling): a terminal gone before its
  // first report ends your resume, so "t3" is no replay's but a stray's.
  group(
    'Given an agent paused from "t1" that you resume, its terminal "t2" lost as it joined, then a later "t3" of that attempt lost too,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        run.askAll([
          Launched(run.attempt, 't2'),
          const TerminalLost('t2'),
          Launched(run.attempt, 't3'),
          const TerminalLost('t3'),
        ]);
      });

      test(
        'when hc refuses its launch, '
        'then it is Ended, with no interruption: its terminal went before its first report.',
        () {
          run.ask(LaunchRefused(run.attempt, 'refused'));

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.ended, null],
          );
        },
      );
    },
  );
}
