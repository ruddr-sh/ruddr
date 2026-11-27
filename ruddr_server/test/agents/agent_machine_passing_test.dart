import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

void main() {
  test(
    'Given an agent paused from "t1", '
    'when you resume it, '
    'then it is Moving to a resume, launching on its session.',
    () {
      final run = AgentRun.pausedFrom('t1');

      run.ask(const Resume());

      expect(
        [run.record.stand, run.effects.last],
        [
          const Moving(
            MoveKind.resume,
            from: Paused(PauseCause.you),
            step: MoveStep.launching,
          ),
          Launch(run.attempt, LaunchKind.resume),
        ],
      );
    },
  );

  group(
    'Given an agent paused from "t1" that you resume, its launch sent,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
      });

      test(
        'when hc answers with "t2" and it reports idle, '
        'then it is Resting.',
        () {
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
        'when hc refuses it, '
        'then it is Paused again, as you paused it.',
        () {
          run.ask(LaunchRefused(run.attempt, 'no such session'));

          expect(run.record.stand, const Paused(PauseCause.you));
        },
      );

      test(
        'when its new process exits with code 0 before it is ready, '
        'then it is Ended (pause_row_stop_test.dart:138).',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const ProcessEnded('t2', exitCode: 0),
          ]);

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when its new process exits with code 1 before it is ready, '
        'then it is Stopped: its program failed on its own (S213).',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const ProcessEnded('t2', exitCode: 1),
          ]);

          expect(run.phase, AgentPhase.stopped);
        },
      );

      test(
        'when hc\'s answer is lost and you resume it again, '
        'then the second resume replays the first.',
        () {
          run.ask(LaunchLost(run.attempt));
          final mark = run.effects.length;
          run.ask(const Resume());

          expect(run.effects.sublist(mark), [Replay(run.attempt)]);
        },
      );

      group(
        'when your message comes and its new terminal reports idle,',
        () {
          late AgentEffect held;

          setUp(() {
            run.ask(const YourMessage());
            held = run.effects.last;
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
          });

          test('then your message waits while the agent comes back.', () {
            expect(held, const Hold());
          });

          test('then it types the held message and is Working.', () {
            expect(
              [run.effects.last, run.phase],
              [
                TypeIn(
                  't2',
                  Typing.held,
                  ask: run.lastAsk,
                  batch: run.lastBatch,
                ),
                AgentPhase.working,
              ],
            );
          });
        },
      );

      test(
        'when you pick opus high, '
        'then the pick waits for after the move.',
        () {
          run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

          expect(
            [run.phase, run.record.pending.pick?.model],
            [AgentPhase.moving, 'opus'],
          );
        },
      );

      test(
        'when its terminal "t2" joins and you pause it, '
        'then it is Pausing.',
        () {
          run.askAll([Launched(run.attempt, 't2'), const Pause()]);

          expect(run.phase, AgentPhase.pausing);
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
                .having((it) => it.reason, 'reason', 'it moves already'),
          );
          expect(run.record.toFullJson(), before);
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
                  'on its way: no process of it runs yet',
                ),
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
        'when you stop it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Stop());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having(
                  (it) => it.reason,
                  'reason',
                  'on its way: stop it once it stands',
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
        'when hc answers the earlier launch attempt 1, '
        'then it ends that untracked terminal and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Launched(1, 't0'));

          expect((asked as Moved).effects, [const EndTerminal('t0')]);
          expect(run.record.toFullJson(), before);
        },
      );
    },
  );

  group(
    'Given an agent paused from "t1" that the restart resumes, its launch sent,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const Resume(why: ResumeCause.restart));
      });

      test(
        'when its new process ends before it is ready, '
        'then it is Paused again, never Ended (Q2).',
        () {
          run.askAll([Launched(run.attempt, 't2'), const ProcessEnded('t2')]);

          expect(run.record.stand, const Paused(PauseCause.you));
        },
      );
    },
  );

  group('Given an agent resting on "t1" that a new CLI relaunches,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const Relaunch(RelaunchCause.newCli, detail: '2.1.330'));
    });

    test(
      'when its old terminal ends, '
      'then it is launching on its session, its row pausing no more.',
      () {
        run.ask(const ProcessEnded('t1'));

        expect(
          [
            (run.record.stand as Moving).step,
            run.effects.last,
            AgentMachine.wireOf(run.record).pausing,
            AgentMachine.wireOf(run.record).resuming,
          ],
          [
            MoveStep.launching,
            Launch(run.attempt, LaunchKind.resume),
            false,
            true,
          ],
        );
      },
    );

    // Today's behaviour (S168, the coordinator's ruling 2026-11-24): a
    // relaunch hc refused waits for hc's return, its row paused and marked
    // relaunching, as relaunch_test's "s39-refused" has it.
    test(
      'when its old terminal ends and hc refuses the launch, '
      'then its relaunch waits to launch again, its row paused and marked relaunching.',
      () {
        run.askAll([
          const ProcessEnded('t1'),
          LaunchRefused(run.attempt, 'no such session'),
        ]);
        final row = AgentMachine.rowOf(run.record);

        expect(
          [run.record.openMove?.step, row.pausedAt != null, row.relaunching],
          [MoveStep.launching, true, true],
        );
      },
    );

    test(
      'when its old terminal ends, hc refuses the launch, and hc is back, '
      'then it launches again.',
      () {
        run.askAll([
          const ProcessEnded('t1'),
          LaunchRefused(run.attempt, 'no such session'),
        ]);
        final mark = run.effects.length;
        run.hcBack(const []);

        expect(
          run.effects.sublist(mark).whereType<Launch>().map((it) => it.kind),
          [LaunchKind.resume],
        );
      },
    );

    test(
      'when its old terminal ends and its new one "t2" reports idle, '
      'then it is Resting on "t2".',
      () {
        run.askAll([
          const ProcessEnded('t1'),
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          [run.phase, run.record.live?.terminal, run.record.pending.isEmpty],
          [AgentPhase.resting, 't2', true],
        );
      },
    );
  });

  group('Given an agent working on "t1" that you pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1')..ask(const Pause());
    });

    // As its row had it (S95): Pause all holds a pause under way.
    group(
      'when Pause all comes, its turn ending with nothing to compact and its terminal ending after,',
      () {
        setUp(() {
          run.askAll([
            const Pause(why: PauseCause.pauseAll),
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
            PauseCompacts(run.attempt, compacts: false),
            const ProcessEnded('t1'),
          ]);
        });

        test('then it is Paused by Pause all, which holds it.', () {
          expect(
            [run.record.stand, AgentMachine.wireOf(run.record).inPauseAll],
            [const Paused(PauseCause.pauseAll), true],
          );
        });
      },
    );

    test(
      'when Pause all comes, its pause stopping it, and Resume all comes, '
      'then it resumes.',
      () {
        run.askAll([
          const Pause(why: PauseCause.pauseAll),
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
          const Resume(why: ResumeCause.all),
        ]);

        expect(run.phase, AgentPhase.moving);
      },
    );

    test(
      'when its turn ends, '
      'then it asks whether its pause compacts first.',
      () {
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(
          [(run.record.stand as Pausing).step, run.effects.last],
          [PauseStep.compaction, CheckPauseCompaction(run.attempt)],
        );
      },
    );

    group(
      'when its turn ends with nothing to compact and its terminal ends,',
      () {
        late PauseStep markedStep;
        late AgentEffect stop;

        setUp(() {
          run.askAll([
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
            PauseCompacts(run.attempt, compacts: false),
          ]);
          markedStep = (run.record.stand as Pausing).step;
          stop = run.effects.last;
          run.ask(const ProcessEnded('t1'));
        });

        test('then the pause marks its stop before ending the terminal.', () {
          expect([markedStep, stop], [PauseStep.stop, const EndTerminal('t1')]);
        });

        test(
          'then it is Paused for you, with the record and row dated at the end.',
          () {
            expect(
              [
                run.record.stand,
                run.record.pausedAt,
                AgentMachine.wireOf(run.record).pausedAt,
              ],
              [const Paused(PauseCause.you), run.now, run.now],
            );
          },
        );
      },
    );

    group(
      'when its turn ends over the threshold and the compaction completes,',
      () {
        late DateTime? compactingSince;
        late AgentEffect compact;

        setUp(() {
          run.askAll([
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
            PauseCompacts(run.attempt, compacts: true),
          ]);
          compactingSince = AgentMachine.wireOf(run.record).compactingSince;
          compact = run.effects.whereType<TypeIn>().last;
          run.ask(const Compacted('t1'));
        });

        test('then its /compact goes in and the row dates its compaction.', () {
          expect(
            [compactingSince, compact],
            [run.now, TypeIn('t1', Typing.compact, ask: run.lastAsk)],
          );
        });

        test('then the completed compaction marks its stop.', () {
          expect((run.record.stand as Pausing).step, PauseStep.stop);
        });
      },
    );

    test('when you cancel it, '
        'then it is Working again.', () {
      run.ask(const CancelPause());

      expect(run.phase, AgentPhase.working);
    });

    test('when you resume it, '
        'then it is Working again.', () {
      run.ask(const Resume());

      expect(run.phase, AgentPhase.working);
    });

    test(
      'when its turn ends and your message comes, '
      'then the message is typed in and the pause waits for its turn too.',
      () {
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);
        run.ask(const YourMessage());

        expect(
          [run.effects.last, (run.record.stand as Pausing).step],
          [TypeIn('t1', Typing.message, ask: run.lastAsk), PauseStep.turnEnd],
        );
      },
    );

    test(
      'when you pause it again, '
      'then the second pause shares the first.',
      () {
        final asked = run.ask(const Pause());

        expect(
          asked,
          isA<Refused>().having((it) => it.kind, 'kind', Refusal.shares),
        );
      },
    );

    test('when you pause it now, '
        'then its turn is interrupted.', () {
      run.ask(const Pause(now: true));

      expect(run.effects.last, const Interrupt('t1'));
    });

    test(
      'when you archive it, '
      'then it is marked, and Paused with the mark at its stop.',
      () {
        run.ask(const Archive());
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);

        expect(
          [run.record.stand, run.record.archivedAt],
          [const Paused(PauseCause.archive), isNotNull],
        );
      },
    );

    test(
      'when its process exits with code 0 before its mark, '
      'then it is Ended.',
      () {
        run.ask(const ProcessEnded('t1', exitCode: 0));

        expect(run.phase, AgentPhase.ended);
      },
    );

    test(
      'when its process exits with code 3 before its mark, '
      'then it is Stopped: its own exit, which no pause asked (S213).',
      () {
        run.ask(const ProcessEnded('t1', exitCode: 3));

        expect(run.phase, AgentPhase.stopped);
      },
    );

    test(
      'when its turn ends and its mark ends its process, its code 143, '
      'then it is Paused: the end the pause asked is no stop (S213).',
      () {
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1', exitCode: 143),
        ]);

        expect(run.record.stand, const Paused(PauseCause.you));
      },
    );

    test(
      'when hc loses its terminal, '
      'then it is Paused, as you asked.',
      () {
        run.ask(const TerminalLost('t1'));

        expect(run.record.stand, const Paused(PauseCause.you));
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
      'when you compact it now, '
      'then its ask is kept, owed through the pause (compaction-path/p4 A).',
      () {
        run.ask(const CompactNow());

        expect(
          [
            for (final it in run.record.compactions)
              [it.phase, it.back, for (final ask in it.asks) ask.cause],
          ],
          [
            [CompactionPhase.owed, true, CompactionFor.you],
          ],
        );
      },
    );

    // The turn it works on began after the stretch the idle rule was timed
    // from: the stretch ended (compaction.md, Each compactor).
    test(
      'when the idle rule asks to compact it, '
      'then it refuses, its stretch ended, and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const IdleCompact());

        expect(
          [asked, run.record.toFullJson()],
          [
            isA<Refused>().having(
              (it) => it.reason,
              'reason',
              'its idle stretch ended: a turn started',
            ),
            before,
          ],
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
      'when the no-session timer of its current attempt fires, '
      'then it refuses the stale outcome and keeps the record.',
      () {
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
  });

  group('Given an agent on "t1" whose pause is marked,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const Pause());
      run.ask(PauseCompacts(run.attempt, compacts: false));
    });

    test(
      'when you cancel it and its terminal ends, '
      'then it resumes after the stop (rule 4).',
      () {
        run.askAll([const CancelPause(), const ProcessEnded('t1')]);

        expect(
          [run.record.stand, run.effects.last],
          [
            const Moving(
              MoveKind.resume,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
            Launch(run.attempt, LaunchKind.resume),
          ],
        );
      },
    );

    test(
      'when your message comes, '
      'then it waits, and the agent resumes after the stop.',
      () {
        run.ask(const YourMessage());

        expect(
          [run.effects.last, (run.record.stand as Pausing).goal],
          [const Hold(), PauseGoal.resume],
        );
      },
    );

    test(
      'when the server restarts and hc still runs "t1", '
      'then its terminal is ended again.',
      () {
        run.restart([HcTerminal('t1', createdAt: machineEpoch)]);

        expect(
          [run.phase, run.effects.last],
          [AgentPhase.pausing, const EndTerminal('t1')],
        );
      },
    );
  });

  group(
    'Given an agent working on "t1" that you pause and archive, the server stopping before its mark,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([const Pause(), const Archive()]);
      });

      test(
        'when the server starts again with "t1" still running, '
        'then the archive\'s pause goes on, never back to running archived.',
        () {
          run.restart([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.working,
            ),
          ]);

          expect(
            [run.phase, (run.record.stand as Pausing).goal],
            [AgentPhase.pausing, PauseGoal.archived],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" that the weekly pause takes and you archive,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const Pause(why: PauseCause.weekly), const Archive()]);
      });

      test(
        'when a mail is typed into its lane, '
        'then the archive\'s pause goes on.',
        () {
          run.ask(const Typed('t1'));

          expect(run.phase, AgentPhase.pausing);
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
      'when a mail is typed into its lane, '
      'then the weekly pause is called off.',
      () {
        run.ask(const Typed('t1'));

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

  group('Given an agent resting on "t1" that a rename pauses,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..projectHeld = true
        ..ask(const Pause(why: PauseCause.rename));
    });

    test(
      'when you cancel it, '
      'then it is refused: the rename resumes it once its folder moved.',
      () {
        final asked = run.ask(const CancelPause());

        expect(
          asked,
          isA<Refused>().having(
            (it) => it.reason,
            'reason',
            'the rename pauses it: it resumes once its folder moved',
          ),
        );
      },
    );

    test('when you resume it, '
        'then it is refused while the rename holds.', () {
      final asked = run.ask(const Resume());

      expect(
        asked,
        isA<Refused>().having(
          (it) => it.reason,
          'reason',
          AgentMachine.heldByRename,
        ),
      );
    });
  });

  group('Given an agent paused from "t1" by your Pause,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1');
    });

    test(
      'when your message comes, '
      'then it waits, and the agent resumes.',
      () {
        run.ask(const YourMessage());

        expect(
          [run.record.held, run.record.stand.toJson()['kind']],
          [1, 'resume'],
        );
      },
    );

    test(
      'when another agent\'s message comes, '
      'then it waits, and the agent resumes.',
      () {
        run.ask(const TheirMessage());

        expect(
          [run.record.held, run.record.stand.toJson()['kind']],
          [1, 'resume'],
        );
      },
    );

    test(
      'when another agent\'s message comes while its team pauses, '
      'then it waits, and the agent stays paused.',
      () {
        run.teamPausing = true;
        run.ask(const TheirMessage());

        expect([run.record.held, run.phase], [1, AgentPhase.paused]);
      },
    );

    test(
      'when Resume all comes, '
      'then it is refused: Pause all didn\'t pause it.',
      () {
        final asked = run.ask(const Resume(why: ResumeCause.all));

        expect(
          asked,
          isA<Refused>().having(
            (it) => it.reason,
            'reason',
            'not paused by Pause all: Resume all leaves it',
          ),
        );
      },
    );

    test(
      'when you start it fresh, '
      'then it launches a fresh session.',
      () {
        run.ask(const StartFresh());

        expect(
          [run.record.stand, run.effects.last],
          [
            const Moving(
              MoveKind.fresh,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
            Launch(run.attempt, LaunchKind.fresh),
          ],
        );
      },
    );

    test(
      'when you pick opus high, resume it, and its terminal "t2" reports idle, '
      'then the resume\'s launch took the pick, which waits no more.',
      () {
        run.askAll([
          Pick(RunsOn(model: 'opus', effort: 'high')),
          const Resume(),
        ]);
        final launch = run.effects.last as Launch;
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          [launch.pick?.model, run.record.pending.pick],
          ['opus', null],
        );
      },
    );

    test(
      'when you give it the role "coordinator" and resume it, '
      'then the resume takes the role.',
      () {
        run.askAll([const TakeRole('coordinator'), const Resume()]);

        expect(
          (run.effects.last as Launch).role,
          const RoleChoice('coordinator'),
        );
      },
    );

    test('when you archive it, '
        'then it is marked and stays Paused.', () {
      run.ask(const Archive());

      expect(
        [run.record.archivedAt, run.phase],
        [run.now, AgentPhase.paused],
      );
    });

    test(
      'when you archive it and reopen it, '
      'then the mark goes and it resumes.',
      () {
        run.askAll([const Archive(), const Reopen()]);

        expect(
          [run.record.archivedAt, run.record.stand.toJson()['kind']],
          [null, 'resume'],
        );
      },
    );

    test('when you delete it, '
        'then it is forgotten.', () {
      run.ask(const Delete());

      expect(
        [run.effects.last, run.record.deleted],
        [const Forget(), true],
      );
    });

    test(
      'when you delete it and resume it, '
      'then it refuses with its reason and keeps the record.',
      () {
        run.ask(const Delete());
        final before = run.record.toFullJson();

        final asked = run.ask(const Resume());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'deleted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you delete it and write to it, '
      'then it refuses with its reason and keeps the record.',
      () {
        run.ask(const Delete());
        final before = run.record.toFullJson();

        final asked = run.ask(const YourMessage());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having((it) => it.reason, 'reason', 'deleted'),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when you pause it, '
      'then it shares the existing state and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Pause());

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.shares)
              .having((it) => it.reason, 'reason', 'paused already'),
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
                'no agent running at rest or at work to compact',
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
                'no agent running at rest or at work to compact',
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
      'when a new CLI asks to relaunch it, '
      'then it refuses with its reason and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Relaunch(RelaunchCause.newCli));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.refused)
              .having(
                (it) => it.reason,
                'reason',
                'it runs nothing now: its next launch is the latest',
              ),
        );
        expect(run.record.toFullJson(), before);
      },
    );

    test(
      'when hc reports idle for its former terminal "t1", '
      'then it refuses the stale outcome and keeps the record.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Reported('t1', AgentState.idle));

        expect(
          asked,
          isA<Refused>()
              .having((it) => it.kind, 'kind', Refusal.stale)
              .having((it) => it.reason, 'reason', 'not its terminal now'),
        );
        expect(run.record.toFullJson(), before);
      },
    );
  });

  group(
    'Given an agent resting on "t1" that you start fresh, its old terminal still ending,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const StartFresh());
      });

      test(
        'when Pause all comes, '
        'then its row is held by Pause all beside the move (S167).',
        () {
          run.ask(const Pause(why: PauseCause.pauseAll));

          expect(
            [
              run.record.stand,
              AgentMachine.rowOf(run.record).inPauseAll,
            ],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              true,
            ],
          );
        },
      );
    },
  );

  group('Given an agent paused from "t1" by Pause all,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll);
    });

    test(
      'when another agent\'s message comes, '
      'then it waits, the agent paused.',
      () {
        run.ask(const TheirMessage());

        expect([run.record.held, run.phase], [1, AgentPhase.paused]);
      },
    );

    // Today's behaviour (S168, the coordinator's ruling 2026-11-24):
    // Resume all lets go of Pause all's hold as it's pulled, before the
    // agent is back, as pause_marks_test has it.
    test(
      'when Resume all comes, '
      'then it resumes, its row held by Pause all no longer.',
      () {
        run.ask(const Resume(why: ResumeCause.all));

        expect(
          [
            run.phase,
            AgentMachine.wireOf(run.record).inPauseAll,
            AgentMachine.wireOf(run.record).resuming,
          ],
          [AgentPhase.moving, false, true],
        );
      },
    );

    test(
      'when Resume all lets go of it, '
      'then it stays paused, its row held by Pause all no longer.',
      () {
        run.ask(const LetGo());

        expect(
          [run.phase, AgentMachine.wireOf(run.record).inPauseAll],
          [AgentPhase.paused, false],
        );
      },
    );

    test(
      'when you archive it, '
      'then it is Paused under the archived mark, as its columns read it.',
      () {
        run.ask(const Archive());

        expect(
          [
            run.record.stand,
            AgentMachine.recordOf(
              AgentMachine.rowOf(run.record),
              kind: AgentKind.claude,
              session: true,
              at: DateTime.utc(2026, 11, 23),
              cause: const Cause(Asker.server, 'its columns'),
            ).stand,
          ],
          [const Paused(PauseCause.archive), const Paused(PauseCause.archive)],
        );
      },
    );
  });

  group('Given an agent paused from "t1" by a rename that still holds,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.rename)
        ..projectHeld = true;
    });

    test(
      'when your message comes, '
      'then it waits and the agent stays paused.',
      () {
        run.ask(const YourMessage());

        expect([run.record.held, run.phase], [1, AgentPhase.paused]);
      },
    );

    test('when you resume it, '
        'then it is refused while the rename holds.', () {
      final asked = run.ask(const Resume());

      expect(
        asked,
        isA<Refused>().having(
          (it) => it.reason,
          'reason',
          AgentMachine.heldByRename,
        ),
      );
    });

    test(
      'when the rename resumes it, '
      'then it launches in the new folder.',
      () {
        run.ask(const Resume(why: ResumeCause.rename));

        expect(run.effects.last, Launch(run.attempt, LaunchKind.resume));
      },
    );
  });

  group(
    'Given an agent on "t1" whose process exited with code 0, its session kept,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.endedFrom('t1', exitCode: 0);
      });

      // Paused at its end, it resumes as a paused chat does (S111): its row
      // reads paused, ended no more, then resuming, its resume asked once
      // that pause is stored, and a refused resume leaves it paused (S168;
      // ended_chat_resume_test).
      test(
        'when your message comes, '
        'then it waits, paused at its end on its last session, and asks its resume (S111).',
        () {
          final ended = run.record.endedAt;

          run.ask(const YourMessage());

          expect(
            [
              run.record.held,
              run.record.stand,
              run.effects.last,
              AgentMachine.rowOf(run.record).endedAt,
              AgentMachine.rowOf(run.record).pausedAt,
            ],
            [1, const Paused(PauseCause.you), const Wake(), isNull, ended],
          );
        },
      );

      test(
        'when your message comes and the resume it asks goes, '
        'then the agent resumes on its last session from its pause at its end (S111).',
        () {
          run.askAll([
            const YourMessage(),
            const Resume(why: ResumeCause.message),
          ]);

          expect(
            [run.record.held, run.record.stand, run.effects.last],
            [
              1,
              const Moving(
                MoveKind.resume,
                from: Paused(PauseCause.you),
                step: MoveStep.launching,
              ),
              Launch(run.attempt, LaunchKind.resume),
            ],
          );
        },
      );

      test(
        'when your message comes and hc refuses the resume it asks, '
        'then it is Paused on its session, as a paused chat\'s refused resume leaves it.',
        () {
          run.askAll([
            const YourMessage(),
            const Resume(why: ResumeCause.message),
          ]);
          run.ask(LaunchRefused(run.attempt, 'no such folder'));

          expect(run.record.stand, const Paused(PauseCause.you));
        },
      );

      test(
        'when you start it fresh and hc refuses it, '
        'then it is Ended again.',
        () {
          run.ask(const StartFresh());
          run.ask(LaunchRefused(run.attempt, 'no such folder'));

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when you archive it and write to it, '
        'then your message wakes nothing.',
        () {
          run.ask(const Archive());
          final asked = run.ask(const YourMessage());

          expect(
            [asked, run.phase],
            [
              isA<Refused>().having(
                (it) => it.reason,
                'reason',
                'archived: your message wakes nothing',
              ),
              AgentPhase.ended,
            ],
          );
        },
      );

      test(
        'when you archive it and reopen it, '
        'then the mark goes, still Ended.',
        () {
          run.askAll([const Archive(), const Reopen()]);

          expect(
            [run.record.archivedAt, run.phase],
            [null, AgentPhase.ended],
          );
        },
      );

      test(
        'when a bring-in of its session takes in its late terminal "t2", idle, '
        'then it rests on "t2", its end gone (§8.5).',
        () {
          run.ask(const TakeIn('t2', status: AgentState.idle));

          expect(
            [
              run.phase,
              run.record.liveTerminal?.address,
              AgentMachine.rowOf(run.record).endedAt,
            ],
            [AgentPhase.resting, 't2', null],
          );
        },
      );

      test(
        'when its member is detached, '
        'then it is Paused on its last session.',
        () {
          run.ask(const Detach());

          expect(
            [run.record.stand, AgentMachine.wireOf(run.record).pausedAt],
            [const Paused(PauseCause.you), run.now],
          );
        },
      );

      test('when you delete it, '
          'then it is forgotten.', () {
        run.ask(const Delete());

        expect(run.effects.last, const Forget());
      });

      test(
        'when you resume it from its exit\'s stop, '
        'then it launches on its last session (unbuilt/p1 (4)).',
        () {
          run.ask(const Resume());

          expect(
            [run.record.stand, run.effects.last],
            [
              const Moving(
                MoveKind.resume,
                from: Ended(),
                step: MoveStep.launching,
              ),
              Launch(run.attempt, LaunchKind.resume),
            ],
          );
        },
      );

      test(
        'when you resume it and hc refuses the launch, '
        'then it is Ended again.',
        () {
          run.ask(const Resume());
          run.ask(LaunchRefused(run.attempt, 'no such session'));

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when you archive it and resume it, '
        'then the resume is refused.',
        () {
          run.ask(const Archive());
          final asked = run.ask(const Resume());

          expect(
            asked.toString(),
            'Refused(refused: archived: Reopen brings it back)',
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
                  'no agent running to pause',
                ),
          );
          expect(run.record.toFullJson(), before);
        },
      );

      test(
        'when you pick opus high, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having((it) => it.reason, 'reason', 'it runs on nothing now'),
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
                  'a role is for a chat that runs or is paused',
                ),
          );
          expect(run.record.toFullJson(), before);
        },
      );

      test(
        'when another agent writes to it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const TheirMessage());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having(
                  (it) => it.reason,
                  'reason',
                  'ended: another agent\'s message wakes nothing',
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
        'when you stop it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Stop());

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having(
                  (it) => it.reason,
                  'reason',
                  'no agent running to stop',
                ),
          );
          expect(run.record.toFullJson(), before);
        },
      );

      test(
        'when a new CLI asks to relaunch it, '
        'then it refuses with its reason and keeps the record.',
        () {
          final before = run.record.toFullJson();

          final asked = run.ask(const Relaunch(RelaunchCause.newCli));

          expect(
            asked,
            isA<Refused>()
                .having((it) => it.kind, 'kind', Refusal.refused)
                .having(
                  (it) => it.reason,
                  'reason',
                  'it runs nothing now: its next launch is the latest',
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
    'Given a Codex agent whose turn on "t1" ended, paused, given a role, and resumed,',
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
        'when its terminal "t2" reports idle, '
        'then it compacts for its role before it rests (ruling 8).',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [run.record.stand, run.effects.last],
            [
              Compacting(CompactCause.role, typedAt: run.now, holds: true),
              TypeIn('t2', Typing.compact, ask: run.lastAsk),
            ],
          );
        },
      );

      test(
        'when your message waits and its terminal "t2" reports idle, '
        'then its /compact goes in ahead of the message.',
        () {
          run.ask(const YourMessage());
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [run.record.held, run.effects.last],
            [1, TypeIn('t2', Typing.compact, ask: run.lastAsk)],
          );
        },
      );

      test(
        'when its role\'s compaction ends with your message waiting, '
        'then the message goes in.',
        () {
          run.ask(const YourMessage());
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
            const Compacted('t2'),
          ]);

          expect(
            [run.effects.last, run.record.pending.compactForRole],
            [
              TypeIn(
                't2',
                Typing.held,
                ask: run.lastAsk,
                batch: run.lastBatch,
              ),
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Codex agent paused from "t1" before any turn, given a role, and resumed,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', kind: AgentKind.codex)
          ..askAll([const TakeRole('coordinator'), const Resume()]);
      });

      test(
        'when its terminal "t2" reports idle, '
        'then it rests with no compaction: it has no turn to compact.',
        () {
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  group(
    'Given a Codex agent whose turn on "t1" ended, resumed with a role, working on "t2" before its compaction went in,',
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
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.working),
        ]);
      });

      test(
        'when two minutes pass, '
        'then it rests without it, logged.',
        () {
          run.pass(AgentMachine.roleCompactWithin);
          run.ask(RoleCompactSkipped(run.attempt));

          expect(
            [run.record.stand, run.logs.last.move],
            [const Running(), 'roleCompactSkipped'],
          );
        },
      );
    },
  );
}
