import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

void main() {
  group('Given a paused agent whose resume launch is already sent,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..ask(const Resume());
    });

    test(
      'when you pick opus high and the new terminal reports idle, '
      'then the accepted pick is applied after the move.',
      () {
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        final mark = run.effects.length;
        final resumed = run.attempt;
        run.askAll([
          Launched(resumed, 't2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(run.effects.sublist(mark), [
          After(AgentMachine.noStatusAfter, NoStatus(resumed)),
          TypeIn(
            't2',
            Typing.pick,
            attempt: run.attempt,
            ask: run.lastAsk,
          ),
        ]);
        expect(
          run.record.stand,
          Moving(
            MoveKind.pick,
            from: const Running(),
            step: MoveStep.typing,
            pick: RunsOn(model: 'opus', effort: 'high'),
          ),
        );
      },
    );
  });

  group(
    'Given a Pause all compacting first its agent at rest with `sleep 300` left running,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', leftRunning: 'sleep 300')
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
        run.ask(PauseCompacts(run.attempt, compacts: true));
      });

      test(
        'when your message starts another turn before the compaction completes, '
        'then the pause waits for that turn instead of ending its terminal.',
        () {
          run.ask(const YourMessage());
          run.ask(LaneAnswered('t1', ask: run.lastAsk));
          final mark = run.effects.length;
          run.ask(const Compacted('t1'));

          expect(run.effects.sublist(mark).whereType<EndTerminal>(), isEmpty);
          expect((run.record.stand as Pausing).marked, false);
        },
      );
    },
  );

  group('Given an interrupted agent whose retry note is being typed,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.interruptedOn(
        't1',
        interruptionOf(InterruptionCause.capacity, machineEpoch),
      )..ask(const NextTry());
    });

    test(
      'when hc refuses the typing and the next try comes, '
      'then another try can type the note.',
      () {
        run.ask(TypeFailed(run.attempt, 'hc refused the send'));
        run.ask(LaneAnswered('t1', ask: run.lastAsk));
        final next = run.ask(const NextTry());

        expect(
          next,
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
  });

  group(
    'Given an agent whose compaction was typed before the server stopped,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
      });

      // A restart reads its record as it was, and a `/compact` never handed
      // to hc goes in again at its rest (compaction.md, One path).
      test(
        'when the server restarts and hc reports the same terminal idle, '
        'then its /compact, never handed to hc, is asked again at its rest.',
        () {
          final asked = run.lastAsk;

          run.restart([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.idle,
            ),
          ]);

          expect(
            [run.phase, run.effects.last],
            [
              AgentPhase.compacting,
              isA<TypeIn>()
                  .having((it) => it.what, 'what', Typing.compact)
                  .having((it) => it.ask, 'ask', isNot(asked)),
            ],
          );
        },
      );
    },
  );

  group(
    'Given a first launch with its reply lost before the server stopped,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()..ask(const LaunchLost(1));
      });

      test(
        'when recovery finds no terminal, '
        'then the wait has a timeout again.',
        () {
          final recovered = run.restart(const []) as Moved;

          expect(
            recovered.effects.whereType<After>().map((e) => e.move),
            contains(
              isA<NoTerminal>().having(
                (it) => it.attempt,
                'attempt',
                run.attempt,
              ),
            ),
          );
        },
      );
    },
  );

  group(
    'Given a Codex agent compacting for the newly taken role reviewer,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1', kind: AgentKind.codex);
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          const TakeRole('reviewer'),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
      });

      test(
        'when your message arrives before the role compaction ends, '
        'then it waits as it does during Moving.',
        () {
          final sent = run.ask(const YourMessage()) as Moved;

          expect(sent.effects, [const Hold()]);
          expect(sent.record.held, 1);
        },
      );
    },
  );

  group('Given a resting agent,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    test(
      'when you send a message, the lane reports it typed and answered, its transcript shows it taken and the turn ends, '
      'then it is Resting again.',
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

        expect(run.phase, AgentPhase.resting);
      },
    );
  });

  group(
    'Given an agent whose fresh terminal has not named its new session,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const StartFresh());
        run.askAll([
          const ProcessEnded('t1'),
          Launched(run.attempt, 't2'),
        ]);
      });

      test(
        'when its terminal reports idle and you pause it, '
        'then pause waits for the new session.',
        () {
          run.ask(const Reported('t2', AgentState.idle));
          final paused = run.ask(const Pause()) as Moved;

          expect(
            paused.effects.whereType<After>().map((e) => e.move),
            contains(
              isA<NoSession>().having(
                (it) => it.attempt,
                'attempt',
                run.attempt,
              ),
            ),
          );
          expect(paused.record.hasSession, false);
        },
      );
    },
  );

  group(
    'Given a fresh terminal t2 that named its session before its first status report,',
    () {
      late AgentRun run;
      late int attempt;

      setUpAll(() {
        run = AgentRun.restingOn('t1')..ask(const StartFresh());
        run.ask(const ProcessEnded('t1'));
        attempt = run.attempt;
        run.askAll([Launched(attempt, 't2'), const SessionKnown('t2')]);
      });

      group('when the server restarts, hc finds t2 idle and you pause it,', () {
        late Moved paused;

        setUpAll(() {
          run.restart([
            HcTerminal(
              't2',
              attempt: attempt,
              createdAt: machineEpoch,
              status: AgentState.idle,
            ),
          ]);
          paused = run.ask(const Pause()) as Moved;
        });

        test(
          'then its known session lets the pause end it without waiting for another session report.',
          () {
            expect(paused.record.hasSession, true);
            expect(paused.effects, [const EndTerminal('t2')]);
          },
        );
      });
    },
  );

  group(
    'Given an agent that finished its previous turn and is Working on your message with the lane report outstanding,',
    () {
      late AgentRun run;
      late AgentPhase beforeLoss;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        beforeLoss = run.phase;
      });

      group(
        'when hc and the server restart and you resume it on t2,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          // The restart paused it (S99; row 16 corrected, the coordinator's
          // ruling 2026-11-24): your resume continues nothing.
          test(
            'then nothing is typed: its pause took its unfinished turn.',
            () {
              expect(beforeLoss, AgentPhase.working);
              expect(typed, isEmpty);
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent with your message awaiting its lane report and a pause waiting for that message,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const YourMessage(), const Pause()]);
      });

      group('when the lane reports that the message was not typed,', () {
        late Moved moved;

        setUpAll(() {
          moved = run.ask(NotTyped('t1', ask: run.lastAsk)) as Moved;
        });

        test(
          'then the pause ends its terminal without waiting for a turn that never began.',
          () {
            expect(moved.effects, [const EndTerminal('t1')]);
          },
        );
      });
    },
  );

  group(
    'Given a resting agent on "t1" whose message the lane says didn\'t go in,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        run.ask(NotTyped('t1', ask: run.lastAsk));
      });

      group(
        'when hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then nothing is typed, and it rests: no turn of it began.',
            () {
              expect([typed, run.phase], [isEmpty, AgentPhase.resting]);
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent interrupted by capacity on t1 with your follow-up message awaiting its lane report,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        )..ask(const YourMessage());
      });

      group(
        'when the lane refuses that message, hc and the server restart, and you resume it on t2,',
        () {
          late List<TypeIn> typed;
          late LastTurn? kept;

          setUpAll(() {
            run.ask(NotTyped('t1', ask: run.lastAsk));
            kept = run.record.lastTurn;
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          // The restart paused it, its interruption kept through the pause
          // (S233; startup/p2 A): your resume is its try, and continues
          // the turn capacity cut short, once.
          test(
            'then "Continue where you stopped." alone is typed on t2: your resume is its interruption\'s try.',
            () {
              expect(
                [for (final it in typed) (it.terminal, it.what)],
                [('t2', Typing.resumeNote)],
                reason: 'The refused follow-up left lastTurn=$kept.',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose turn ended short on capacity, hc saying idle,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
      });

      group(
        'when your message is asked and the lane says it didn\'t go in,',
        () {
          setUpAll(() {
            run.ask(const YourMessage());
            run.ask(NotTyped('t1', ask: run.lastAsk));
          });

          test(
            'then it is still Interrupted, its interruption and its working turn kept.',
            () {
              expect(
                [
                  run.phase,
                  run.record.interruption?.cause,
                  run.record.lastTurn,
                ],
                [
                  AgentPhase.interrupted,
                  InterruptionCause.capacity,
                  LastTurn.working,
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a working agent on t1 with your follow-up message awaiting its lane report,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.workingOn('t1')..ask(const YourMessage());
      });

      group(
        'when its original turn finishes, the follow-up is refused, and hc and the server restart before you resume it on t2,',
        () {
          late List<TypeIn> typed;
          late LastTurn? kept;

          setUpAll(() {
            run.askAll([
              const TurnEnded('t1'),
              const Reported('t1', AgentState.idle),
              NotTyped('t1', ask: run.lastAsk),
            ]);
            kept = run.record.lastTurn;
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then the completed task stays at rest without a continuation prompt.',
            () {
              expect(
                [typed, run.phase],
                [isEmpty, AgentPhase.resting],
                reason: 'The refused follow-up left lastTurn=$kept.',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on t1 with your message and another agent\'s message awaiting their lane reports,',
    () {
      late AgentRun run;
      late int yours;
      late int theirs;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        yours = run.lastAsk;
        run.ask(const TheirMessage());
        theirs = run.lastAsk;
      });

      group(
        'when your message starts a turn that fails on capacity, the other message is refused, and hc and the server restart before you resume it on t2,',
        () {
          late List<TypeIn> typed;
          late LastTurn? kept;

          setUpAll(() {
            run.askAll([
              Typed('t1', ask: yours),
              LaneAnswered('t1', ask: yours),
              const Reported('t1', AgentState.working),
              TurnFailed(
                't1',
                interruptionOf(InterruptionCause.capacity, machineEpoch),
              ),
              const Reported('t1', AgentState.idle),
              NotTyped('t1', ask: theirs),
            ]);
            kept = run.record.lastTurn;
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          // The restart paused it, its interruption kept through the pause
          // (S233; startup/p2 A): your resume is its try, and continues
          // the turn capacity cut short, once, until a turn gets through.
          test(
            'then "Continue where you stopped." alone is typed on t2, its capacity interruption kept until a turn gets through.',
            () {
              expect(
                [
                  [for (final it in typed) (it.terminal, it.what)],
                  run.record.interruption?.cause,
                ],
                [
                  [('t2', Typing.resumeNote)],
                  InterruptionCause.capacity,
                ],
                reason: 'The refused second message left lastTurn=$kept.',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" whose turn on your message ended, another agent\'s message still unreported,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        final yours = run.lastAsk;
        run.ask(const TheirMessage());
        run.askAll([
          Typed('t1', ask: yours),
          LaneAnswered('t1', ask: yours),
          const TurnEnded('t1'),
        ]);
      });

      group(
        'when hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          // The restart paused it (S99; row 16 corrected): your resume
          // continues nothing, whatever turn the other message began.
          test(
            'then nothing is typed: its pause took whatever turn the other message began.',
            () {
              expect(typed, isEmpty);
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" with your message unreported, while the owner types into its terminal and that turn ends,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const TurnEnded('t1'),
            const YourMessage(),
            const Typed('t1'),
            const Reported('t1', AgentState.working),
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
          ]);
      });

      group(
        'when hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          // The restart paused it (S99; row 16 corrected): your resume
          // continues nothing of your message.
          test(
            'then nothing is typed: its pause took what your message began.',
            () {
              expect(typed, isEmpty);
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" whose message hc answered before the lane told it typed, its transcript showing it taken, its turn then ended,',
    () {
      late AgentRun run;
      late int yours;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        yours = run.lastAsk;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          LaneAnswered('t1', ask: yours),
          Took('t1', form: 'your message', at: run.now),
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ]);
        run.pass(const Duration(seconds: 1));
        run.ask(TurnEnded('t1', at: run.now));
      });

      group(
        'when the late report that it was typed comes, and hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late AgentPhase afterReport;
          late List<TypeIn> typed;

          setUpAll(() {
            run.ask(Typed('t1', ask: yours));
            afterReport = run.phase;
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then the late report changes nothing, and it comes back at rest with nothing typed.',
            () {
              expect(
                [afterReport, typed, run.phase],
                [AgentPhase.resting, isEmpty, AgentPhase.resting],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" whose turn on your message ended, hc\'s answer to its typing still missing,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        run.askAll([
          Typed('t1', ask: run.lastAsk),
          const Reported('t1', AgentState.working),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
        ]);
      });

      group(
        'when hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then it comes back at rest with nothing typed: a missing answer never undoes its turn\'s end.',
            () {
              expect([typed, run.phase], [isEmpty, AgentPhase.resting]);
            },
          );
        },
      );
    },
  );

  group('Given a resting agent on "t1" whose message the lane told typed,', () {
    late AgentRun run;
    late int yours;

    setUpAll(() {
      run = AgentRun.restingOn('t1')
        ..askAll([const TurnEnded('t1'), const YourMessage()]);
      yours = run.lastAsk;
      run.ask(Typed('t1', ask: yours));
    });

    group(
      'when a late report says it didn\'t go in, and its turn ends with hc idle,',
      () {
        setUpAll(() {
          run.askAll([
            NotTyped('t1', ask: yours),
            const Reported('t1', AgentState.idle),
            const TurnEnded('t1'),
          ]);
        });

        test('then it is still Working, hc\'s answer to the typing due.', () {
          expect(run.phase, AgentPhase.working);
        });
      },
    );
  });

  group(
    'Given an agent on t1 whose earlier turn ended and whose follow-up message is unreported,',
    () {
      late AgentRun run;
      late int message;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const TurnEnded('t1'),
            const YourMessage(),
          ]);
        message = run.lastAsk;
      });

      group(
        'when the server restarts with t1 still idle, the lane refuses that message by id, and you ask to pause,',
        () {
          late AgentPhase afterRefusal;
          late Moved paused;

          setUpAll(() {
            run.restart([
              HcTerminal(
                't1',
                createdAt: machineEpoch,
                status: AgentState.idle,
              ),
            ]);
            run.ask(NotTyped('t1', ask: message));
            afterRefusal = run.phase;
            paused = run.ask(const Pause()) as Moved;
          });

          test('then the refused message leaves the agent at rest.', () {
            expect(afterRefusal, AgentPhase.resting);
          });

          test('then the pause ends its terminal.', () {
            expect(paused.effects, [const EndTerminal('t1')]);
          });
        },
      );
    },
  );

  group(
    'Given an agent retrying a capacity interruption on t1 with its retry note still unreported,',
    () {
      late AgentRun run;
      late int attempt;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        )..ask(const NextTry());
        attempt = run.attempt;
      });

      group(
        'when the owner types directly into t1, the retry typing fails, and the owner\'s turn ends with hc idle,',
        () {
          late Asked failure;

          setUpAll(() {
            run.ask(const Typed('t1'));
            failure = run.ask(TypeFailed(attempt, 'hc refused the retry note'));
            run.askAll([
              const TurnEnded('t1'),
              const Reported('t1', AgentState.idle),
            ]);
          });

          test(
            'then the completed turn rests with no failed retry typing left open.',
            () {
              expect(
                run.phase,
                AgentPhase.resting,
                reason:
                    'The retry outcome was $failure; open asks: ${run.record.openAsks}.',
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent on t1 whose turn failed on capacity and whose terminal is idle,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        );
      });

      group(
        'when the server restarts with t1 still idle and auto resume asks for its next try,',
        () {
          late Asked tried;

          setUpAll(() {
            run.restart([
              HcTerminal(
                't1',
                createdAt: machineEpoch,
                status: AgentState.idle,
              ),
            ]);
            tried = run.ask(const NextTry());
          });

          test('then the retry types its continuation into t1.', () {
            expect(
              tried,
              isA<Moved>().having((it) => it.effects, 'effects', [
                TypeIn(
                  't1',
                  Typing.resumeNote,
                  attempt: run.attempt,
                  ask: run.lastAsk,
                ),
              ]),
            );
          });
        },
      );
    },
  );

  group('Given an agent resting on "t1" whose /compact you asked,', () {
    late AgentRun run;

    setUpAll(() {
      run = AgentRun.restingOn('t1')..ask(const CompactNow());
    });

    // Today's behaviour (S168, the coordinator's ruling 2026-11-24): hc's
    // refusal asks it again, at the next ready, as S165's did.
    group('when the lane says hc refused the /compact,', () {
      late List<AgentEffect> atRefusal;

      setUpAll(() {
        final mark = run.effects.length;
        run.ask(NotTyped('t1', ask: run.lastAsk));
        atRefusal = run.effects.sublist(mark);
      });

      test('then it still compacts, its /compact owed again.', () {
        expect(
          [run.record.stand, run.record.compaction?.phase],
          [const Compacting(CompactCause.you), CompactionPhase.owed],
        );
      });

      test('then no /compact is typed again before its next ready.', () {
        expect(atRefusal.whereType<TypeIn>(), isEmpty);
      });
    });
  });

  group(
    'Given an agent resting on "t1" whose /compact you asked, refused by hc,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
        run.ask(NotTyped('t1', ask: run.lastAsk));
      });

      group('when hc reports it ready again,', () {
        late List<AgentEffect> atReady;

        setUpAll(() {
          final mark = run.effects.length;
          run.ask(const Reported('t1', AgentState.idle));
          atReady = run.effects.sublist(mark);
        });

        test('then its /compact is typed again.', () {
          expect(
            [for (final it in atReady.whereType<TypeIn>()) it.what],
            [Typing.compact],
          );
        });
      });
    },
  );

  group(
    'Given a Pause all compacting its agent first on "t1", `sleep 300` left running there, your message typed in meanwhile, its transcript showing it taken,',
    () {
      late AgentRun run;
      late int compact;

      setUpAll(() {
        run = AgentRun.restingOn('t1', leftRunning: 'sleep 300')
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
        run.ask(PauseCompacts(run.attempt, compacts: true));
        compact = run.lastAsk;
        run.ask(const YourMessage());
        run.askAll([
          Sending('t1', ask: run.lastAsk, form: 'your message'),
          Typed('t1', ask: run.lastAsk),
          Took('t1', form: 'your message', at: run.now),
        ]);
      });

      group(
        'when the lane says the /compact didn\'t go in, and then your message\'s turn ends,',
        () {
          late List<AgentEffect> atRefusal;
          late List<AgentEffect> atTurnEnd;

          setUpAll(() {
            final mark = run.effects.length;
            run.ask(NotTyped('t1', ask: compact));
            atRefusal = run.effects.sublist(mark);
            run.pass(const Duration(seconds: 1));
            run.askAll([
              LaneAnswered('t1', ask: run.lastAsk),
              const Reported('t1', AgentState.idle),
              TurnEnded('t1', at: run.now),
            ]);
            atTurnEnd = run.effects.sublist(mark + atRefusal.length);
          });

          test(
            'then the pause ends its terminal only once your message\'s turn is over.',
            () {
              expect(
                [
                  atRefusal.whereType<EndTerminal>(),
                  atTurnEnd.whereType<EndTerminal>(),
                ],
                [
                  isEmpty,
                  [const EndTerminal('t1')],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" typing your pick opus high, the lane having answered it, a turn then failing on capacity,',
    () {
      late AgentRun run;
      late int attempt;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        attempt = run.attempt;
        run.askAll([
          LaneAnswered('t1', ask: run.lastAsk),
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.capacity, machineEpoch),
          ),
        ]);
      });

      group('when the agent then refuses the pick,', () {
        late Asked refused;

        setUpAll(() {
          refused = run.ask(PickRefused(attempt, 'no such model'));
        });

        test(
          'then the refusal still finds its pick, drops it, and leaves it Interrupted.',
          () {
            expect(
              [
                refused is Moved,
                run.record.pending.pick,
                run.record.openAsks,
                run.phase,
              ],
              [true, null, isEmpty, AgentPhase.interrupted],
            );
          },
        );
      });
    },
  );

  group(
    'Given an agent on "t1" typing your pick opus high, then your newer pick sonnet low cancelled,',
    () {
      late AgentRun run;
      late int attempt;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        attempt = run.attempt;
        run.askAll([
          Pick(RunsOn(model: 'sonnet', effort: 'low')),
          const DropPick(),
        ]);
      });

      group('when hc refuses the typing of opus high,', () {
        setUpAll(() {
          run.ask(TypeFailed(attempt, 'hc refused the send'));
        });

        test('then nothing is put back: it keeps what it has.', () {
          expect(run.record.pending.pick, isNull);
        });
      });
    },
  );

  group(
    'Given an agent on "t1" whose typing of your pick opus high hc refused,',
    () {
      late AgentRun run;
      late int mark;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        mark = run.effects.length;
        run.ask(TypeFailed(run.attempt, 'hc refused the send'));
      });

      group('when its next idle report comes,', () {
        late List<TypeIn> beforeReady;
        late List<TypeIn> atReady;

        setUpAll(() {
          beforeReady = run.effects.sublist(mark).whereType<TypeIn>().toList();
          final ready = run.effects.length;
          run.ask(const Reported('t1', AgentState.idle));
          atReady = run.effects.sublist(ready).whereType<TypeIn>().toList();
        });

        test('then opus high is typed again then, once, and not before.', () {
          expect(
            [beforeReady, atReady],
            [
              isEmpty,
              [
                TypeIn(
                  't1',
                  Typing.pick,
                  attempt: run.attempt,
                  ask: run.lastAsk,
                ),
              ],
            ],
          );
        });
      });
    },
  );

  group(
    'Given an agent paused from "t1" with two messages held, resumed on "t2", whose held typing the lane refused,',
    () {
      late AgentRun run;
      late int first;
      late int mark;

      setUpAll(() {
        run = AgentRun.pausedFrom('t1')
          ..askAll([const YourMessage(), const YourMessage(), const Resume()]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
        first = run.lastAsk;
        run.ask(NotTyped('t2', ask: first));
        mark = run.effects.length;
      });

      group('when its next idle report comes,', () {
        late List<TypeIn> typed;

        setUpAll(() {
          run.ask(const Reported('t2', AgentState.idle));
          typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
        });

        test(
          'then the held messages are typed again at that ready, once, as the same batch, and both stay held until it goes.',
          () {
            expect(
              [typed, run.record.held],
              [
                [
                  TypeIn(
                    't2',
                    Typing.held,
                    ask: run.lastAsk,
                    batch: run.lastBatch,
                  ),
                ],
                2,
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" whose relaunch for your pick of a subscription waits for its background task "b1", and a restart that kept "t1" before b1\'s end was read (S239: chat 9\'s t16f),',
    () {
      late AgentRun run;
      late int mark;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const BackgroundRead('t1', running: {'b1'}),
            const Relaunch(RelaunchCause.subscription),
          ]);
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            createdAt: machineEpoch,
            status: AgentState.idle,
          ),
        ]);
        mark = run.effects.length;
      });

      group('when the first read after the restart shows no task running,', () {
        setUpAll(() {
          run.ask(const BackgroundRead('t1', running: {}));
        });

        test('then the relaunch goes at once.', () {
          expect(run.effects.sublist(mark), [const EndTerminal('t1')]);
        });
      });
    },
  );

  group(
    'Given a Codex agent resting on "t1" whose subagent count_txt is at work,',
    () {
      late AgentRun run;
      late int mark;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(
            const BackgroundRead(
              't1',
              running: {'2026-12-29T18:07:14.703Z#subagent count_txt'},
            ),
          );
        mark = run.effects.length;
      });

      test(
        'when you start it fresh, '
        'then its terminal goes on, its fresh start owed (S977).',
        () {
          run.ask(const StartFresh());

          expect(
            [run.record.choices.fresh, run.effects.sublist(mark)],
            [true, isNot(contains(isA<EndTerminal>()))],
          );
        },
      );

      test(
        'when its role starts it fresh, '
        'then its terminal goes on, its fresh start owed (S977).',
        () {
          run.ask(const StartFresh(byRole: true));

          expect(
            [run.record.choices.fresh, run.effects.sublist(mark)],
            [true, isNot(contains(isA<EndTerminal>()))],
          );
        },
      );

      test(
        'when you pick Claude for its chat and send it your message, '
        'then its terminal goes on, the move owed (S977).',
        () {
          run.askAll(const [
            PickAgent(NextChoice(AgentKind.claude)),
            YourMessage(handsOver: true),
          ]);

          expect(
            [run.record.handsOver, run.effects.sublist(mark)],
            [true, isNot(contains(isA<EndTerminal>()))],
          );
        },
      );

      test(
        'when you start it fresh, then count_txt ends, '
        'then its terminal ends for its fresh start (S977).',
        () {
          run.askAll([
            const StartFresh(),
            const BackgroundRead('t1', running: {}),
          ]);

          expect(run.effects.sublist(mark), contains(const EndTerminal('t1')));
        },
      );
    },
  );

  group(
    'Given a Codex agent resting on "t1" that left its command "b1" running past its turn (S368: chat 9\'s fresh start),',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const BackgroundRead('t1', running: {'b1'}));
      });

      test(
        'when its role starts it fresh, '
        'then it moves to its fresh start at once, its terminal ended.',
        () {
          final mark = run.effects.length;

          run.ask(const StartFresh(byRole: true));

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );

      test(
        'when you start it fresh, '
        'then it moves to its fresh start at once, its terminal ended, as its role\'s does (L445).',
        () {
          final mark = run.effects.length;

          run.ask(const StartFresh());

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Codex agent resting on "t1" that left its command "b1" running past its turn, and a restart that kept "t1" before its commands were read again (S368: chat 9 after 13:25),',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const BackgroundRead('t1', running: {'b1'}));
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            createdAt: machineEpoch,
            status: AgentState.idle,
          ),
        ]);
      });

      test(
        'when its role starts it fresh, '
        'then it moves to its fresh start at once, its terminal ended.',
        () {
          final mark = run.effects.length;

          run.ask(const StartFresh(byRole: true));

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Codex agent working on "t1" after a turn that left its command "b1" running, its role\'s fresh start asked meanwhile, and a restart that kept "t1" before its commands were read again (S368: chat 9 after 13:25),',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..askAll([
            const BackgroundRead('t1', running: {'b1'}),
            const Typed('t1'),
            const LaneAnswered('t1'),
            const Reported('t1', AgentState.working),
            const StartFresh(byRole: true),
          ]);
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            createdAt: machineEpoch,
            status: AgentState.working,
          ),
        ]);
      });

      test(
        'when its turn ends and hc reports it idle, '
        'then it moves to its fresh start at once, its terminal ended.',
        () {
          final mark = run.effects.length;

          run.askAll([
            const TurnEnded('t1'),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude agent resting on "t1" with its background task "b1" running,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {'b1'}));
      });

      test(
        'when its role starts it fresh, '
        'then it rests on "t1", its fresh start owed.',
        () {
          final mark = run.effects.length;

          run.ask(const StartFresh(byRole: true));

          expect(
            [run.phase, run.record.choices.fresh, run.effects.sublist(mark)],
            [AgentPhase.resting, true, <AgentEffect>[]],
          );
        },
      );

      test(
        'when its role starts it fresh and the task then ends, '
        'then it moves to its fresh start at once, its terminal ended.',
        () {
          run.ask(const StartFresh(byRole: true));
          final mark = run.effects.length;

          run.ask(const BackgroundRead('t1', running: {}));

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );

      test(
        'when you start it fresh, '
        'then it rests on "t1", its fresh start owed, as its role\'s is (L445).',
        () {
          final mark = run.effects.length;

          final asked = run.ask(const StartFresh());

          expect(
            [
              asked,
              run.phase,
              run.record.choices.fresh,
              run.effects.sublist(mark),
            ],
            [isA<Moved>(), AgentPhase.resting, true, <AgentEffect>[]],
          );
        },
      );

      test(
        'when you start it fresh and the task then ends, '
        'then it moves to its fresh start at once, its terminal ended (L445).',
        () {
          run.ask(const StartFresh());
          final mark = run.effects.length;

          run.ask(const BackgroundRead('t1', running: {}));

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude agent at work on "t1" with its background task "b1" running,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const BackgroundRead('t1', running: {'b1'}));
      });

      test(
        'when you start it fresh and the task then ends, '
        'then it still works on "t1", its fresh start owed till its turn ends (L445).',
        () {
          final mark = run.effects.length;

          run.askAll([
            const StartFresh(),
            const BackgroundRead('t1', running: {}),
          ]);

          expect(
            [run.phase, run.record.choices.fresh, run.effects.sublist(mark)],
            [AgentPhase.working, true, <AgentEffect>[]],
          );
        },
      );

      test(
        'when you start it fresh, the task then ends and its turn then ends, '
        'then it moves to its fresh start, its terminal ended (L445).',
        () {
          run.askAll([
            const StartFresh(),
            const BackgroundRead('t1', running: {}),
          ]);
          final mark = run.effects.length;

          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [run.record.stand, run.effects.sublist(mark)],
            [
              const Moving(
                MoveKind.fresh,
                from: Running(),
                step: MoveStep.stopping,
              ),
              [const EndTerminal('t1')],
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1", launched by attempt 1, that has compacted since,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
        run.askAll([
          LaneAnswered('t1', ask: run.lastAsk),
          const Compacted('t1'),
        ]);
      });

      group('when hc says attempt 1\'s process ended with code 0,', () {
        setUpAll(() {
          run.ask(const AttemptEnded(1, exitCode: 0));
        });

        test(
          'then its terminal\'s end is taken, whatever the attempt now.',
          () {
            expect(run.phase, AgentPhase.ended);
          },
        );
      });
    },
  );

  group('Given an agent resting on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    test(
      'when hc\'s answer to its launch, "t1", comes again, '
      'then it does nothing.',
      () {
        final before = run.record.toFullJson();

        final asked = run.ask(const Launched(1, 't1'));

        expect([asked is Refused, run.record.toFullJson()], [true, before]);
      },
    );
  });

  group(
    'Given a first launch whose answer was lost and whose wait for its terminal gave up,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched()
          ..askAll([const LaunchLost(1), const NoTerminal(1)]);
      });

      group('when hc\'s late answer names its terminal "t1",', () {
        late Moved late;

        setUpAll(() {
          late = run.ask(const Launched(1, 't1')) as Moved;
        });

        // A running agent is never ended for being late (S168, the
        // coordinator's ruling: today's behaviour over the model's row).
        test(
          'then that terminal joins it, Starting again till its first report, its end undone.',
          () {
            expect(
              [
                late.effects.whereType<EndTerminal>(),
                run.record.liveTerminal?.address,
                run.record.stand,
                run.record.endedAt,
              ],
              [isEmpty, 't1', const Starting(), isNull],
            );
          },
        );
      });
    },
  );

  group(
    'Given a first launch whose terminal "t1" came, its first report still due, half its wait gone,',
    () {
      late AgentRun run;
      late Duration gone;

      setUpAll(() {
        run = AgentRun.launched()..ask(const Launched(1, 't1'));
        gone = AgentMachine.noStatusAfter ~/ 2;
        run.pass(gone);
      });

      group('when the server restarts and hc still runs "t1",', () {
        late Moved recovered;

        setUpAll(() {
          recovered =
              run.restart([
                    HcTerminal('t1', attempt: 1, createdAt: machineEpoch),
                  ])
                  as Moved;
        });

        test(
          'then its wait\'s timer is armed again for what\'s left of it.',
          () {
            expect(recovered.effects.whereType<After>(), [
              After(AgentMachine.noStatusAfter - gone, const NoStatus(1)),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given an agent paused from "t1", resumed, its new terminal "t2" joining,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.pausedFrom('t1')..ask(const Resume());
        run.ask(Launched(run.attempt, 't2'));
      });

      group(
        'when a turn fails on capacity before "t2" reports idle,',
        () {
          setUpAll(() {
            run.askAll([
              TurnFailed(
                't2',
                interruptionOf(InterruptionCause.capacity, machineEpoch),
              ),
              const Reported('t2', AgentState.idle),
            ]);
          });

          test('then it joins as Interrupted, its interruption kept.', () {
            expect(
              [run.phase, run.record.interruption?.cause],
              [AgentPhase.interrupted, InterruptionCause.capacity],
            );
          });
        },
      );
    },
  );

  group(
    'Given a Codex agent on "t2" whose /compact for its new role reviewer was asked and is not yet reported by the lane,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.workingOn('t1', kind: AgentKind.codex);
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          const TakeRole('reviewer'),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
      });

      group(
        'when a turn fails on capacity, and then its compaction\'s line comes,',
        () {
          setUpAll(() {
            run.askAll([
              TurnFailed(
                't2',
                interruptionOf(InterruptionCause.capacity, machineEpoch),
              ),
              const Compacted('t2'),
            ]);
          });

          test('then its role\'s compaction is done with.', () {
            expect(
              [run.phase, run.record.pending.compactForRole],
              [AgentPhase.interrupted, false],
            );
          });
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" whose /compact you asked, the lane not yet telling it,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const CompactNow()]);
      });

      group(
        'when hc and the server restart and you resume it on "t2", which reports idle,',
        () {
          late List<TypeIn> typed;

          setUpAll(() {
            run.restart(const []);
            final mark = run.effects.length;
            run.ask(const Resume());
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
            typed = run.effects.sublist(mark).whereType<TypeIn>().toList();
          });

          test(
            'then nothing is typed to go on: a /compact never counts for its last turn.',
            () {
              expect([typed, run.phase], [isEmpty, AgentPhase.resting]);
            },
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" interrupted on capacity, its try\'s note asked and not yet told,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        )..ask(const NextTry());
      });

      group('when the server restarts and hc still runs "t1", idle,', () {
        late Moved recovered;

        setUpAll(() {
          recovered =
              run.restart([
                    HcTerminal(
                      't1',
                      attempt: 1,
                      createdAt: machineEpoch,
                      status: AgentState.idle,
                    ),
                  ])
                  as Moved;
        });

        test(
          'then the note isn\'t typed again: its open ask waits for its report.',
          () {
            expect(recovered.effects.whereType<TypeIn>(), isEmpty);
          },
        );
      });
    },
  );

  group(
    'Given an agent on "t1" whose try\'s note is asked, the owner typing in meanwhile, then your compaction asked while it works,',
    () {
      late AgentRun run;
      late int noteAttempt;

      setUpAll(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.capacity, machineEpoch),
        )..ask(const NextTry());
        noteAttempt = run.attempt;
        run.askAll([const Typed('t1'), const CompactNow()]);
      });

      group(
        'when hc refuses the note\'s typing, and the owner\'s turn ends with hc idle,',
        () {
          late int mark;

          setUpAll(() {
            mark = run.effects.length;
            run.askAll([
              TypeFailed(noteAttempt, 'hc refused the retry note'),
              const Reported('t1', AgentState.idle),
              const TurnEnded('t1'),
            ]);
          });

          test(
            'then the refusal closes the note past the later attempt, and the /compact goes in at the turn\'s end.',
            () {
              expect(run.effects.sublist(mark), [
                TypeIn('t1', Typing.compact, ask: run.lastAsk),
              ]);
            },
          );
        },
      );
    },
  );

  group(
    'Given a resting agent on "t1" whose turn on your message ended, its transcript showing it taken, hc idle, hc\'s answer to its typing not yet come,',
    () {
      late AgentRun run;
      late int yours;

      setUpAll(() {
        run = AgentRun.restingOn('t1')
          ..askAll([const TurnEnded('t1'), const YourMessage()]);
        yours = run.lastAsk;
        run.askAll([
          Sending('t1', ask: yours, form: 'your message'),
          Typed('t1', ask: yours),
          Took('t1', form: 'your message', at: run.now),
          const Reported('t1', AgentState.working),
        ]);
        run.pass(const Duration(seconds: 1));
        run.askAll([
          TurnEnded('t1', at: run.now),
          const Reported('t1', AgentState.idle),
        ]);
      });

      group('when hc\'s answer comes late,', () {
        setUpAll(() {
          run.ask(LaneAnswered('t1', ask: yours));
        });

        test('then it is Resting: the late answer begins no turn.', () {
          expect(run.phase, AgentPhase.resting);
        });
      });
    },
  );

  group('Given an agent at work on "t1", its turn under way,', () {
    late AgentRun run;

    setUpAll(() {
      run = AgentRun.workingOn('t1');
    });

    group(
      'when the server restarts, hc keeps "t1", and hc then says idle,',
      () {
        setUpAll(() {
          run.restart([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.working,
            ),
          ]);
          run.ask(const Reported('t1', AgentState.idle));
        });

        test('then it is still Working: its turn\'s end hasn\'t come.', () {
          expect(run.phase, AgentPhase.working);
        });
      },
    );
  });

  group(
    'Given a first launch sent, hc\'s answer not come before the server stopped,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched();
      });

      group('when the server restarts and hc runs nothing of it,', () {
        late Moved recovered;

        setUpAll(() {
          recovered = run.restart(const []) as Moved;
        });

        // It never reached hc: it ends at once, its session free (S168,
        // the coordinator's ruling: today's behaviour over A4's restore).
        test(
          'then it ends at once, no wait armed, its launch not unanswered.',
          () {
            expect(
              [
                recovered.effects.whereType<After>(),
                run.phase,
                AgentMachine.rowOf(run.record).launchUnanswered,
              ],
              [isEmpty, AgentPhase.ended, false],
            );
          },
        );
      });
    },
  );

  group(
    'Given a Codex agent on "t2" whose role compaction was typed and answered before a capacity failure,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.workingOn('t1', kind: AgentKind.codex);
        run.askAll([
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
          const TakeRole('reviewer'),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
        final compact = run.lastAsk;
        run.askAll([
          Typed('t2', ask: compact),
          LaneAnswered('t2', ask: compact),
          TurnFailed(
            't2',
            interruptionOf(InterruptionCause.capacity, machineEpoch),
          ),
        ]);
      });

      group(
        'when its compaction transcript line arrives after the lane answer,',
        () {
          setUpAll(() {
            run.ask(const Compacted('t2'));
          });

          test(
            'then the role compaction is done with and the interruption remains.',
            () {
              expect(
                [run.phase, run.record.pending.compactForRole],
                [AgentPhase.interrupted, false],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a cancelled Pause all with compact ask A still untold, your Compact now joining its compaction on "t1", `sleep 300` left running there,',
    () {
      late AgentRun run;
      late int first;

      setUpAll(() {
        run = AgentRun.restingOn('t1', leftRunning: 'sleep 300')
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
        run.ask(PauseCompacts(run.attempt, compacts: true));
        first = run.lastAsk;
        run.askAll([const CancelPause(), const CompactNow()]);
      });

      // Asks join (compaction.md, One path): the pause's own goes with its
      // refusal, and yours stays owed.
      group('when the lane refuses compact ask A,', () {
        setUpAll(() {
          run.ask(NotTyped('t1', ask: first));
        });

        test('then your ask stays owed, for its next ready.', () {
          expect(
            [
              for (final it in run.record.compactions)
                [it.phase, for (final ask in it.asks) ask.cause],
              run.phase,
            ],
            [
              [CompactionPhase.owed, CompactionFor.you],
              AgentPhase.compacting,
            ],
          );
        });
      });
    },
  );

  group(
    'Given a first launch whose terminal started before its address could be recorded,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.launched();
      });

      group('when recovery finds its terminal "t1" with no status yet,', () {
        late Moved recovered;

        setUpAll(() {
          recovered =
              run.restart([
                    HcTerminal('t1', attempt: 1, createdAt: machineEpoch),
                  ])
                  as Moved;
        });

        test(
          'then the joined terminal has its first-status timeout armed.',
          () {
            expect(recovered.effects.whereType<After>(), [
              After(AgentMachine.noStatusAfter, const NoStatus(1)),
            ]);
          },
        );
      });
    },
  );

  group(
    'Given a resumed agent on "t2" working on an owner turn whose held message was refused and awaits the next ready,',
    () {
      late AgentRun run;

      setUpAll(() {
        run = AgentRun.pausedFrom('t1')..ask(const YourMessage());
        run.askAll([
          Launched(run.attempt, 't2'),
          const Reported('t2', AgentState.idle),
        ]);
        run.askAll([
          const Typed('t2'),
          const Reported('t2', AgentState.working),
        ]);
        run.ask(NotTyped('t2', ask: run.lastAsk));
      });

      group(
        'when its current turn fails on capacity and its next idle report follows,',
        () {
          late List<TypeIn> beforeReady;
          late List<TypeIn> atReady;

          setUpAll(() {
            final before = run.effects.length;
            run.ask(
              TurnFailed(
                't2',
                interruptionOf(InterruptionCause.capacity, machineEpoch),
              ),
            );
            beforeReady = run.effects
                .sublist(before)
                .whereType<TypeIn>()
                .toList();
            final ready = run.effects.length;
            run.ask(const Reported('t2', AgentState.idle));
            atReady = run.effects.sublist(ready).whereType<TypeIn>().toList();
          });

          test(
            'then the held message retries only at that idle report, once.',
            () {
              expect(
                [beforeReady, atReady],
                [
                  isEmpty,
                  [
                    TypeIn(
                      't2',
                      Typing.held,
                      ask: run.lastAsk,
                      batch: run.lastBatch,
                    ),
                  ],
                ],
              );
            },
          );
        },
      );
    },
  );

  group(
    'Given a paused Claude, moving to Codex for your message, whose first turn there failed on a lost connection before it was in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..ask(const YourMessage(handsOver: true));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(
            TurnFailed(
              't2',
              interruptionOf(InterruptionCause.connection, machineEpoch),
            ),
          );
      });

      test(
        'when Codex\'s terminal ends, '
        'then the chat is Claude\'s again, paused by you as it was (S738), with no try of Codex\'s failure left (S685).',
        () {
          run.ask(const ProcessEnded('t2'));

          expect(
            [run.record.kind, run.record.stand, run.record.openInterruption],
            [AgentKind.claude, const Paused(PauseCause.you), null],
          );
        },
      );
    },
  );

  test(
    'Given an ended Claude with no session, moving to Codex for your message, whose first turn there failed on a lost connection before it was in, '
    'when Codex\'s terminal ends and Pause all is pulled, '
    'then the chat stays ended, Claude\'s again: it has nothing to pause (S685).',
    () {
      final run = AgentRun.launched()
        ..ask(const Launched(1, 't1'))
        ..ask(const TerminalLost('t1'))
        ..ask(const PickAgent(NextChoice(AgentKind.codex)))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(
          TurnFailed(
            't2',
            interruptionOf(InterruptionCause.connection, machineEpoch),
          ),
        );

      run
        ..ask(const ProcessEnded('t2'))
        ..ask(const Pause(why: PauseCause.pauseAll));

      expect(
        [run.record.kind, run.record.stand, run.record.openInterruption],
        [AgentKind.claude, isA<Ended>(), null],
      );
    },
  );
}
