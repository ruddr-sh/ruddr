import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// The brief's race cases, and the agreed design's (S156 v2, v3 and its
/// addendum), as sequences of moves.
void main() {
  group('Given an agent starting fresh while its old terminal still runs,', () {
    late AgentRun run;

    setUpAll(() {
      run = AgentRun.workingOn('t1')..ask(const StartFresh());
    });

    group(
      'when a unit notification arrives and the fresh terminal becomes ready,',
      () {
        late List<AgentEffect> accepted;
        late List<TypeIn> beforeReady;
        late List<TypeIn> typed;

        setUpAll(() {
          final mark = run.effects.length;
          accepted = (run.ask(const TheirMessage()) as Moved).effects;
          run.askAll([
            const ProcessEnded('t1'),
            Launched(run.attempt, 't2'),
          ]);
          beforeReady = run.effects.sublist(mark).whereType<TypeIn>().toList();
          run.ask(const Reported('t2', AgentState.idle));
          final held = run.lastAsk;
          // Its line in the fresh session's transcript, then its turn's end
          // there (S207).
          run.askAll([
            Sending('t2', ask: held, form: 'the notification'),
            HeldGone(run.lastBatch),
            LaneAnswered('t2', ask: held),
            Took('t2', form: 'the notification', at: run.now),
            const Reported('t2', AgentState.working),
            const Reported('t2', AgentState.idle),
          ]);
          run.pass(const Duration(seconds: 1));
          run.ask(TurnEnded('t2', at: run.now));
          typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
        });

        test(
          'then the notification is held while the old session is being replaced.',
          () {
            expect(accepted, [const Hold()]);
            expect(beforeReady, isEmpty);
          },
        );

        test(
          'then the notification is typed once into the fresh terminal.',
          () {
            expect(typed, [
              TypeIn('t2', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
            ]);
          },
        );

        test(
          'then its completed turn leaves no held notification and the agent at rest.',
          () {
            expect([run.record.held, run.phase], [0, AgentPhase.resting]);
          },
        );
      },
    );
  });

  group(
    'Given an agent paused from "t1" that the restart resumes, its launch awaiting hc\'s answer,',
    () {
      late AgentRun run;
      late int attempt;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const Resume(why: ResumeCause.restart));
        attempt = run.attempt;
      });

      test(
        'when its new process ends before hc answers, '
        'then it is Paused, never Ended (S147 r3).',
        () {
          run.ask(AttemptEnded(attempt));

          expect(
            [run.record.stand, run.record.endedAt],
            [const Paused(PauseCause.you), null],
          );
        },
      );

      test(
        'when its new process ends and hc\'s answer comes after, '
        'then the late answer\'s terminal is ended and it stays Paused.',
        () {
          run.ask(AttemptEnded(attempt));
          final asked = run.ask(Launched(attempt, 't2'));

          expect(
            [(asked as Moved).effects, run.phase],
            [
              [const EndTerminal('t2')],
              AgentPhase.paused,
            ],
          );
        },
      );

      test(
        'when its old terminal\'s end comes again, '
        'then it is refused as stale and the move goes on.',
        () {
          final asked = run.ask(const ProcessEnded('t1'));

          expect(
            [(asked as Refused).kind, run.phase],
            [Refusal.stale, AgentPhase.moving],
          );
        },
      );
    },
  );

  group(
    'Given an agent paused from "t1" that you resume, hc\'s answer lost,',
    () {
      late AgentRun run;
      late int attempt;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        attempt = run.attempt;
        run.ask(LaunchLost(attempt));
      });

      test(
        'when hc comes back with its terminal "t2" of that attempt, '
        'then it joins and is Resting on it.',
        () {
          run.ask(
            Recovered([
              HcTerminal(
                't2',
                attempt: attempt,
                createdAt: run.now,
                status: AgentState.idle,
              ),
            ]),
          );

          expect(
            [run.phase, run.record.live?.terminal],
            [AgentPhase.resting, 't2'],
          );
        },
      );

      test(
        'when you resume it again, '
        'then it replays the same attempt, and launches nothing new.',
        () {
          final mark = run.effects.length;
          run.ask(const Resume());

          expect(run.effects.sublist(mark), [Replay(attempt)]);
        },
      );
    },
  );

  group(
    'Given an agent paused from "t1" that you resume, the server closing as its process starts,',
    () {
      late AgentRun run;
      late int attempt;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        attempt = run.attempt;
      });

      test(
        'when the server starts again and hc runs nothing of it, '
        'then the same attempt launches again.',
        () {
          final mark = run.effects.length;
          run.restart(const []);

          expect(
            [run.phase, run.effects.sublist(mark)],
            [
              AgentPhase.moving,
              [Launch(attempt, LaunchKind.resume)],
            ],
          );
        },
      );

      test(
        'when the server starts again and a process holds its session, '
        'then it launches nothing and waits for hc to tell its terminal, as long as any start is given.',
        () {
          final mark = run.effects.length;
          run.restart(const [], sessionHeld: true);

          expect(
            [(run.record.stand as Moving).lost, run.effects.sublist(mark)],
            [
              true,
              [After(AgentMachine.noTerminalAfter, NoTerminal(attempt))],
            ],
          );
        },
      );

      test(
        'when the server starts again and hc runs its unlabelled terminal "t2", made after the pause, '
        'then it joins on it.',
        () {
          run.restart([
            HcTerminal(
              't2',
              createdAt: run.now.add(const Duration(seconds: 1)),
              status: AgentState.idle,
            ),
          ]);

          expect(run.record.live?.terminal, 't2');
        },
      );

      test(
        'when the server starts again and hc runs only an unlabelled terminal "t0" made before the pause, '
        'then it isn\'t taken, and the attempt launches again.',
        () {
          final mark = run.effects.length;
          run.restart([
            HcTerminal(
              't0',
              createdAt: run.now.subtract(const Duration(hours: 1)),
              status: AgentState.idle,
            ),
          ]);

          expect(
            [run.record.live, run.effects.sublist(mark)],
            [
              null,
              [Launch(attempt, LaunchKind.resume)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose Allow? waits, which Pause all takes,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.blockedOn('t1')
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when you answer it and its turn ends, '
        'then its pause goes on to its stop, and it is Paused by Pause all, its row held by it.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
          ]);
          run.askAll([
            PauseCompacts(run.attempt, compacts: false),
            const ProcessEnded('t1'),
          ]);

          expect(
            [run.record.stand, AgentMachine.wireOf(run.record).inPauseAll],
            [const Paused(PauseCause.pauseAll), true],
          );
        },
      );

      test(
        'when nobody answers it, '
        'then its pause waits at its turn\'s end.',
        () {
          expect(
            [run.phase, (run.record.stand as Pausing).step],
            [AgentPhase.pausing, PauseStep.turnEnd],
          );
        },
      );
    },
  );

  group('Given an agent paused from "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1');
    });

    test(
      'when you press Resume twice, '
      'then one launch goes.',
      () {
        final mark = run.effects.length;
        run.askAll([const Resume(), const Resume()]);

        expect(run.effects.sublist(mark).whereType<Launch>(), hasLength(1));
      },
    );
  });

  // Row 16 corrected (S99, the coordinator's ruling 2026-11-24): a terminal
  // lost after its first report pauses its agent on its session, and auto
  // resume never brings a paused agent back.
  group(
    'Given an agent resting on "t1" whose terminal went with hc, paused on its session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const TerminalLost('t1'));
      });

      test(
        'when you resume it as a next try comes, '
        'then one launch goes, and the try is refused: its pause took its interruption.',
        () {
          final mark = run.effects.length;
          run.ask(const Resume());
          final tried = run.ask(const NextTry());

          expect(
            [
              run.effects.sublist(mark).whereType<Launch>().length,
              (tried as Refused).kind,
            ],
            [1, Refusal.refused],
          );
        },
      );

      test(
        'when you resume it and its terminal "t2" reports idle, '
        'then it is Resting with nothing typed, its interruption gone.',
        () {
          run.ask(const Resume());
          final mark = run.effects.length;
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [
              run.phase,
              run.effects.sublist(mark).whereType<TypeIn>(),
              run.record.interruption,
            ],
            [AgentPhase.resting, isEmpty, null],
          );
        },
      );

      test(
        'when a next try comes, '
        'then it is refused, and the agent stays Paused with nothing launched.',
        () {
          final mark = run.effects.length;
          final tried = run.ask(const NextTry());

          expect(
            [(tried as Refused).kind, run.phase, run.effects.sublist(mark)],
            [Refusal.refused, AgentPhase.paused, isEmpty],
          );
        },
      );

      test(
        'when hc refuses your resume, '
        'then your next resume launches again.',
        () {
          run.ask(const Resume());
          run.ask(LaunchRefused(run.attempt, 'hc is starting'));
          final mark = run.effects.length;
          run.ask(const Resume());

          expect(
            run.effects.sublist(mark),
            [Launch(run.attempt, LaunchKind.resume)],
          );
        },
      );
    },
  );

  group(
    'Given an agent working on "t1" whose terminal went with hc, paused on its session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const TerminalLost('t1'));
      });

      test(
        'when you resume it and its terminal "t2" reports idle, '
        'then nothing is typed into it, and it rests: its pause took its unfinished turn.',
        () {
          run.ask(const Resume());
          final mark = run.effects.length;
          run.askAll([
            Launched(run.attempt, 't2'),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            [run.effects.sublist(mark).whereType<TypeIn>(), run.phase],
            [isEmpty, AgentPhase.resting],
          );
        },
      );

      test(
        'when a next try comes, '
        'then it is refused, and nothing launches.',
        () {
          final mark = run.effects.length;
          final tried = run.ask(const NextTry());

          expect(
            [(tried as Refused).kind, run.effects.sublist(mark)],
            [Refusal.refused, isEmpty],
          );
        },
      );
    },
  );

  group(
    'Given one agent resting on "t1", one working on "t2" and one paused from "t3",',
    () {
      late AgentRun resting;
      late AgentRun working;
      late AgentRun paused;

      setUp(() {
        resting = AgentRun.restingOn('t1');
        working = AgentRun.workingOn('t2');
        paused = AgentRun.pausedFrom('t3');
      });

      group(
        'when hc and the server restart with none of their terminals,',
        () {
          setUp(() {
            for (final run in [resting, working, paused]) {
              run.restart(const []);
            }
          });

          // Row 16 corrected (S99, the coordinator's ruling 2026-11-24).
          test(
            'then all three are Paused: the resting and the working one on their sessions, the paused one still.',
            () {
              expect(
                [resting.phase, working.phase, paused.phase],
                [AgentPhase.paused, AgentPhase.paused, AgentPhase.paused],
              );
            },
          );
        },
      );

      group(
        'when hc and the server restart with none of their terminals, and you resume the two on "n1" and "n2", which report idle,',
        () {
          late List<TypeIn> typed;

          setUp(() {
            for (final run in [resting, working, paused]) {
              run.restart(const []);
            }
            typed = [];
            for (final (run, terminal) in [(resting, 'n1'), (working, 'n2')]) {
              run.ask(const Resume());
              final mark = run.effects.length;
              run.askAll([
                Launched(run.attempt, terminal),
                Reported(terminal, AgentState.idle),
              ]);
              typed.addAll(run.effects.sublist(mark).whereType<TypeIn>());
            }
          });

          // Row 16 corrected (S99): their pauses took their turns.
          test(
            'then both are back at rest with nothing typed, and the paused one is still Paused.',
            () {
              expect(
                [resting.phase, working.phase, typed, paused.phase],
                [
                  AgentPhase.resting,
                  AgentPhase.resting,
                  isEmpty,
                  AgentPhase.paused,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent interrupted on "t1" on capacity, its process still running,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
      });

      test(
        'when its process exits with code 0, '
        'then it is Ended, its interruption gone.',
        () {
          run.ask(const ProcessEnded('t1', exitCode: 0));

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.ended, null],
          );
        },
      );
    },
  );

  group(
    'Given an agent paused from "t1" by a rename that holds its project,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', why: PauseCause.rename)
          ..projectHeld = true;
      });

      group(
        'when you write to it during the rename and the rename resumes it after moving the folder,',
        () {
          late AgentPhase duringMove;

          setUp(() {
            run.ask(const YourMessage());
            duringMove = run.phase;
            run.ask(const Resume(why: ResumeCause.rename));
            run.projectHeld = false;
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
          });

          test('then it stays paused until the rename resumes it.', () {
            expect(duringMove, AgentPhase.paused);
          });

          test(
            'then your held message goes into the new terminal and it is Working.',
            () {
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
            },
          );
        },
      );

      test(
        'when you start it fresh, '
        'then it is refused while the rename holds.',
        () {
          final asked = run.ask(const StartFresh());

          expect((asked as Refused).reason, AgentMachine.heldByRename);
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1", typed nothing, whose session had a turn its transcripts tell,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..hadTurn = true;
      });

      test(
        'when you pick opus high, '
        'then it compacts first, its pick waiting (S85, step 1).',
        () {
          run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

          expect(
            [run.phase, run.effects.whereType<TypeIn>().last.what],
            [AgentPhase.compacting, Typing.compact],
          );
        },
      );
    },
  );

  group('Given an agent working on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    test(
      'when you pick opus high and its turn ends, '
      'then it compacts first, its pick waiting.',
      () {
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        final pick = run.record.pending.pick;
        expect(
          [
            run.phase,
            run.effects.whereType<TypeIn>().last,
            '${pick?.model} ${pick?.effort}',
          ],
          [
            AgentPhase.compacting,
            TypeIn('t1', Typing.compact, ask: run.lastAsk),
            'opus high',
          ],
        );
      },
    );

    test(
      'when you pick opus high, its turn ends and its compaction\'s line comes, '
      'then the pick is typed in, through Moving.',
      () {
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);
        run.askAll([
          LaneAnswered('t1', ask: run.lastAsk),
          const Compacted('t1'),
        ]);

        expect(
          [
            run.record.stand.toJson()['kind'],
            run.effects.last,
            run.record.pending.pick,
          ],
          [
            'pick',
            TypeIn(
              't1',
              Typing.pick,
              attempt: run.attempt,
              ask: run.lastAsk,
            ),
            null,
          ],
        );
      },
    );

    test(
      'when you pick opus high and sonnet low after it, '
      'then only sonnet low waits.',
      () {
        run.askAll([
          Pick(RunsOn(model: 'opus', effort: 'high')),
          Pick(RunsOn(model: 'sonnet', effort: 'low')),
        ]);

        expect(
          [run.record.pending.pick?.model, run.record.pending.pick?.effort],
          ['sonnet', 'low'],
        );
      },
    );

    test('when you pick opus high and drop it, '
        'then nothing waits.', () {
      run.askAll([
        Pick(RunsOn(model: 'opus', effort: 'high')),
        const DropPick(),
      ]);

      expect(run.record.pending.pick, isNull);
    });

    test(
      'when you pick what it runs on, '
      'then the pending pick goes.',
      () {
        run.askAll([
          Pick(RunsOn(model: 'opus', effort: 'high')),
          Pick(RunsOn(model: 'sonnet', effort: 'low'), runsOnIt: true),
        ]);

        expect(run.record.pending.pick, isNull);
      },
    );

    test(
      'when you give it the role "coordinator" and its turn ends, '
      'then it relaunches for the role.',
      () {
        run.ask(const TakeRole('coordinator'));
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(
          [run.record.stand.toJson()['kind'], run.effects.last],
          ['relaunch', const EndTerminal('t1')],
        );
      },
    );

    test(
      'when you give it the role "reviewer" and "coordinator" after it, '
      'then only "coordinator" waits.',
      () {
        run.askAll([
          const TakeRole('reviewer'),
          const TakeRole('coordinator'),
        ]);

        expect(run.record.pending.role, const RoleChoice('coordinator'));
      },
    );

    test(
      'when you give it the role "coordinator" and then the role it has, '
      'then no role waits.',
      () {
        run.askAll([
          const TakeRole('coordinator'),
          const TakeRole(null, hasIt: true),
        ]);

        expect(run.record.pending.role, isNull);
      },
    );
  });

  group(
    'Given an agent resting on "t1" with a background task running, owed a launch as its role leaves out other than it did,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const BackgroundRead('t1', running: {'b1'}),
            const Owes(OwedLaunch.leftOut),
          ]);
      });

      test(
        'when you give it the role "coordinator", '
        'then it waits for the task.',
        () {
          run.ask(const TakeRole('coordinator'));

          expect(
            [run.phase, run.record.pending.role],
            [AgentPhase.resting, const RoleChoice('coordinator')],
          );
        },
      );

      test(
        'when you give it the role "coordinator" and the task ends, '
        'then one relaunch goes at once, for the role (the lost wake-up).',
        () {
          final mark = run.effects.length;
          run.askAll([
            const TakeRole('coordinator'),
            const BackgroundRead('t1', running: {}),
          ]);

          expect(
            [run.record.cause, run.effects.sublist(mark)],
            [
              const Cause(Asker.you, 'role coordinator'),
              [const EndTerminal('t1')],
            ],
          );
        },
      );

      test(
        'when you give it the role coordinator, the task ends and its old terminal ends, '
        'then its launch takes the role, and what it was owed.',
        () {
          run.askAll([
            const TakeRole('coordinator'),
            const BackgroundRead('t1', running: {}),
            const ProcessEnded('t1'),
          ]);

          expect(
            [
              (run.effects.last as Launch).role,
              run.record.choices.owes,
            ],
            [const RoleChoice('coordinator'), null],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" whose relaunch for a new CLI launches again, its old terminal ended,',
    () {
      late AgentRun run;
      late int first;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Relaunch(RelaunchCause.newCli));
        first = run.attempt;
        run.ask(const ProcessEnded('t1'));
      });

      test(
        'when an outcome of the earlier attempt comes, '
        'then it is refused as stale.',
        () {
          final asked = run.ask(LaunchRefused(first - 1, 'too late'));

          expect(
            [(asked as Refused).kind, run.phase],
            [Refusal.stale, AgentPhase.moving],
          );
        },
      );

      test(
        'when the server restarts with hc running nothing of it, and an outcome of the earlier attempt comes, '
        'then it is refused as stale, and its move goes on as it was.',
        () {
          run.restart(const []);
          final mark = run.effects.length;
          final asked = run.ask(LaunchRefused(first - 1, 'too late'));

          expect(
            [(asked as Refused).kind, run.phase, run.effects.sublist(mark)],
            [Refusal.stale, AgentPhase.moving, isEmpty],
          );
        },
      );

      group(
        'when the new terminal "t2" joins, "t1" is removed, the server restarts and "t1" ends,',
        () {
          late Asked removal;
          late Asked end;

          setUp(() {
            run.askAll([
              Launched(first, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            removal = run.ask(const TerminalLost('t1'));
            run.restart([
              HcTerminal(
                't2',
                attempt: first,
                createdAt: run.now,
                status: AgentState.idle,
              ),
            ]);
            end = run.ask(const ProcessEnded('t1'));
          });

          test('then both old-terminal outcomes are refused as stale.', () {
            expect(
              [(removal as Refused).kind, (end as Refused).kind],
              [Refusal.stale, Refusal.stale],
            );
          });

          test('then it stays at rest on the new terminal "t2".', () {
            expect(
              [run.phase, run.record.live?.terminal],
              [AgentPhase.resting, 't2'],
            );
          });
        },
      );
    },
  );

  group('Given an agent working on "t1",', () {
    late AgentRun run;
    late List<Asked> asked;

    setUp(() {
      run = AgentRun.workingOn('t1');
    });

    group('when you pause it and cancel the pause,', () {
      setUp(() {
        asked = [run.ask(const Pause()), run.ask(const CancelPause())];
      });

      test(
        'then each is stored, in that order, with its cause.',
        () {
          expect(
            [
              for (final it in asked)
                [(it as Moved).stores, it.logs.single.cause],
            ],
            [
              [true, const Cause(Asker.you, 'Pause')],
              [true, const Cause(Asker.you, 'Cancel')],
            ],
          );
        },
      );

      test('then it is Working, as before the pause.', () {
        expect(run.phase, AgentPhase.working);
      });
    });
  });

  group(
    'Given an agent on "t1" whose pause was marked and stored, the server stopping before its terminal ended,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Pause(why: PauseCause.pauseAll));
        run.ask(PauseCompacts(run.attempt, compacts: false));
      });

      test(
        'when the server starts again with "t1" gone, '
        'then it is Paused by Pause all, the cause it began with.',
        () {
          run.restart(const []);

          expect(run.record.stand, const Paused(PauseCause.pauseAll));
        },
      );
    },
  );

  group(
    'Given an agent working on "t1" that you pause, before its mark, the server stopping,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const Pause());
      });

      test(
        'when the server starts again with "t1" still running, '
        'then its pause goes on, waiting for its turn\'s end (S685).',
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
            [run.phase, run.record.openPause?.step],
            [AgentPhase.pausing, PauseStep.turnEnd],
          );
        },
      );
    },
  );

  group(
    'Given an agent working on "t1" that Pause all takes, before its mark, the server stopping,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const Pause(why: PauseCause.pauseAll));
      });

      test(
        'when the server starts again with "t1" still running, '
        'then Pause all\'s pause goes on.',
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
            [run.phase, (run.record.stand as Pausing).cause],
            [AgentPhase.pausing, PauseCause.pauseAll],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" that a new CLI relaunches, the server stopping before its old terminal ended,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Relaunch(RelaunchCause.newCli, detail: '2.1.330'));
      });

      test(
        'when the server starts again with "t1" still running, '
        'then its old terminal is ended again, the move\'s cause kept.',
        () {
          run.restart([HcTerminal('t1', attempt: 1, createdAt: machineEpoch)]);

          expect(
            [run.effects.last, run.record.cause],
            [
              const EndTerminal('t1'),
              const Cause(Asker.server, 'new CLI 2.1.330'),
            ],
          );
        },
      );

      test(
        'when the server starts again with "t1" gone, '
        'then it launches.',
        () {
          run.restart(const []);

          expect(run.effects.last, Launch(run.attempt, LaunchKind.resume));
        },
      );
    },
  );

  group(
    'Given an agent paused from "t1" with your pick opus high, resumed, and your pick sonnet low while its launch goes out,',
    () {
      late AgentRun run;
      late int mark;

      setUpAll(() {
        run = AgentRun.pausedFrom('t1')
          ..askAll([
            Pick(RunsOn(model: 'opus', effort: 'high')),
            const Resume(),
            Pick(RunsOn(model: 'sonnet', effort: 'low')),
          ]);
        mark = run.effects.length;
      });

      group('when the server restarts and hc runs nothing of it,', () {
        setUpAll(() {
          run.restart(const []);
        });

        test(
          'then it launches again with opus high, as its launch took it.',
          () {
            final launches = run.effects.sublist(mark).whereType<Launch>();

            expect(
              [
                for (final launch in launches)
                  [launch.pick?.model, launch.pick?.effort],
              ],
              [
                ['opus', 'high'],
              ],
            );
          },
        );

        test('then sonnet low still waits, for after the move.', () {
          expect(
            [run.record.pending.pick?.model, run.record.pending.pick?.effort],
            ['sonnet', 'low'],
          );
        });
      });
    },
  );

  group(
    'Given a working agent on "t1" whose pause you asked, waiting for its turn\'s end,',
    () {
      late AgentRun run;
      late int mark;

      setUpAll(() {
        run = AgentRun.workingOn('t1')..ask(const Pause());
        mark = run.effects.length;
      });

      group(
        'when hc comes back while the server runs, "t1" still working,',
        () {
          setUpAll(() {
            run.hcBack([
              HcTerminal(
                't1',
                attempt: 1,
                createdAt: machineEpoch,
                status: AgentState.working,
              ),
            ]);
          });

          test(
            'then its pause still waits for the turn\'s end, no wait armed again.',
            () {
              expect(
                [
                  run.record.stand,
                  run.effects.sublist(mark).whereType<After>(),
                ],
                [
                  const Pausing(
                    PauseCause.you,
                    goal: PauseGoal.paused,
                    step: PauseStep.turnEnd,
                    back: Running(),
                  ),
                  isEmpty,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a first launch whose answer was lost, and hc running "t0" for it with no attempt label, made an hour before its record,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched()..ask(const LaunchLost(1));
      });

      group('when the server restarts,', () {
        setUpAll(() {
          run.restart([
            HcTerminal(
              't0',
              createdAt: machineEpoch.subtract(const Duration(hours: 1)),
            ),
          ]);
        });

        test('then "t0" joins it as its terminal.', () {
          expect(run.record.liveTerminal?.address, 't0');
        });
      });
    },
  );

  group(
    'Given a first launch on "t1", its session known, its first report still due,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched()
          ..askAll([const Launched(1, 't1'), const SessionKnown('t1')]);
      });

      group('when hc loses "t1",', () {
        setUpAll(() {
          run.ask(const TerminalLost('t1'));
        });

        test('then it ends, its launch failed, with no interruption.', () {
          expect(
            [run.phase, run.record.openInterruption],
            [AgentPhase.ended, isNull],
          );
        });
      });
    },
  );

  group(
    'Given a first launch whose answer was lost, whose wait for its terminal gave up, archived since,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched()
          ..askAll([const LaunchLost(1), const NoTerminal(1), const Archive()]);
      });

      group('when hc\'s late answer names its terminal "t1",', () {
        late Moved late;

        setUpAll(() {
          late = run.ask(const Launched(1, 't1')) as Moved;
        });

        test('then that terminal is ended, and it stays Ended.', () {
          expect(
            [late.effects, run.phase],
            [
              [const EndTerminal('t1')],
              AgentPhase.ended,
            ],
          );
        });
      });
    },
  );

  group(
    'Given an agent in its turn on "t1", with `b1` it left running in the background, hc losing "t1" as it restarted,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const BackgroundRead('t1', running: {'b1'}),
            const TerminalLost('t1'),
          ]);
      });

      test(
        'when a read of its transcript begun as that loss was still being stored tells its turn open, '
        'then it decides nothing: no interruption opens, and the loss still waits on the read made for it (S452).',
        () {
          run.ask(const TranscriptsRead(lost: 't1', atRest: false));

          expect(
            (
              run.record.openInterruption,
              run.record.latestTerminal?.lossUnread,
            ),
            (null, true),
          );
        },
      );

      test(
        'when the read made for that loss tells its turn open and `b1` ended, '
        'then the restart\'s interruption opens for its turn alone.',
        () {
          run.ask(
            const TranscriptsRead(
              lost: 't1',
              atRest: false,
              left: (running: {}, wakes: {}, crons: {}),
              forLoss: true,
            ),
          );

          expect(run.record.openInterruption?.ended, {RestartEnded.turn});
        },
      );
    },
  );
}
