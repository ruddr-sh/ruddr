import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// What a record knows of a session with nothing in it, and of an agent
/// whose program ends as it was to come back (S770; the coordinator's
/// 2026-12-25).
void main() {
  /// Ends [run]'s next terminal [terminal] by its own program, with
  /// [exitCode], before its agent was in (mechanics only).
  void endsAtOnce(AgentRun run, String terminal, {int? exitCode = 1}) =>
      run.askAll([
        Launched(run.attempt, terminal),
        ProcessEnded(terminal, exitCode: exitCode),
      ]);

  /// Pauses [run]'s agent, resting on [terminal] (mechanics only).
  void pausesOn(AgentRun run, String terminal) {
    run.ask(const Pause());
    run.askAll([
      PauseCompacts(run.attempt, compacts: false),
      ProcessEnded(terminal),
    ]);
  }

  /// Starts [run]'s agent fresh on [terminal], leaving [left], its session
  /// named and at rest (mechanics only).
  void freshOn(AgentRun run, String terminal, {required String left}) {
    run.askAll([const StartFresh(), ProcessEnded(left)]);
    run.askAll([
      Launched(run.attempt, terminal),
      SessionKnown(terminal),
      Reported(terminal, AgentState.idle),
    ]);
  }

  group('Given a Claude agent at rest after a turn, started fresh on "t2",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1');
      run.ask(TurnEnded('t1', at: run.now));
      run.ask(const Reported('t1', AgentState.idle));
      freshOn(run, 't2', left: 't1');
    });

    test(
      'when nothing is said to it, '
      'then its session holds nothing.',
      () {
        expect(run.record.holdsNothing, isTrue);
      },
    );

    test(
      'when it is paused and resumed on "t3", whose program ends at once, and resumed again on "t4", '
      'then its session holds nothing still.',
      () {
        pausesOn(run, 't2');
        run.ask(const Resume());
        endsAtOnce(run, 't3');
        run.ask(const Resume());
        run.ask(Launched(run.attempt, 't4'));

        expect(run.record.holdsNothing, isTrue);
      },
    );

    test(
      'when its first message begins a turn, '
      'then its session holds something.',
      () {
        run.ask(TurnBegan('t2', at: run.now));

        expect(run.record.holdsNothing, isFalse);
      },
    );

    test(
      'when its first turn ends, and it is paused and resumed on "t3", '
      'then its session holds something still.',
      () {
        run.askAll([
          TurnBegan('t2', at: run.now),
          TurnEnded('t2', at: run.now),
        ]);
        pausesOn(run, 't2');
        run.ask(const Resume());
        run.ask(Launched(run.attempt, 't3'));

        expect(run.record.holdsNothing, isFalse);
      },
    );

    test(
      'when its start is undone, '
      'then the session it goes back to isn\'t one that holds nothing.',
      () {
        run.askAll([const UndoFresh(), const ProcessEnded('t2')]);
        run.ask(Launched(run.attempt, 't3'));

        expect(run.record.holdsNothing, isFalse);
      },
    );

    group(
      'when its start is undone, having left none to go back to, the server restarts as its terminal ends, and it is launched on "t3",',
      () {
        setUp(() {
          run.ask(const UndoFresh(anew: true));
          run.restart(const []);
          run.ask(Launched(run.attempt, 't3'));
        });

        test('then Undo launched it, on no session it had.', () {
          expect(
            [
              run.effects.whereType<Launch>().last,
              run.record.hasSession,
            ],
            [Launch(run.attempt, LaunchKind.undo, begins: true), false],
          );
        });

        test('then its session holds nothing.', () {
          expect(run.record.holdsNothing, isTrue);
        });
      },
    );

    test(
      'when its start is undone, having left none to go back to, its new agent on "t3" tells nothing of its start for 5 minutes, and you resume it on "t4", '
      'then its session is a new one still.',
      () {
        run.askAll([const UndoFresh(anew: true), const ProcessEnded('t2')]);
        run.ask(Launched(run.attempt, 't3'));
        run.pass(const Duration(minutes: 5));
        run.ask(NoStatus(run.attempt));
        run.askAll([const Resume(), const ProcessEnded('t3')]);
        run.ask(Launched(run.attempt, 't4'));

        expect(
          [run.record.latestTerminal!.address, run.record.hasSession],
          ['t4', false],
        );
      },
    );

    test(
      'when its start is undone, having left none to go back to, and its new agent on "t3" is found to tell no status and ends, '
      'then Undo launches it again, on a session of its own (S763).',
      () {
        run.askAll([const UndoFresh(anew: true), const ProcessEnded('t2')]);
        run
          ..askAll([Launched(run.attempt, 't3'), const SessionKnown('t3')])
          ..effects.clear()
          ..askAll([const FoundMute('t3'), const ProcessEnded('t3')]);

        expect(run.effects, [
          const EndTerminal('t3'),
          Launch(run.attempt, LaunchKind.undo, begins: true),
        ]);
      },
    );

    test(
      'when its start is undone, having left none to go back to, a turn typed by hand on "t3" is over, and "t3" is found to tell no status and ends, '
      'then Undo launches it again, on the session with that turn (S763).',
      () {
        run.askAll([const UndoFresh(anew: true), const ProcessEnded('t2')]);
        run
          ..askAll([Launched(run.attempt, 't3'), const SessionKnown('t3')])
          ..ask(TurnBegan('t3', at: run.now))
          ..pass(const Duration(minutes: 1))
          ..ask(TurnEnded('t3', at: run.now))
          ..effects.clear()
          ..askAll([const FoundMute('t3'), const ProcessEnded('t3')]);

        expect(run.effects, [
          const EndTerminal('t3'),
          Launch(run.attempt, LaunchKind.undo),
        ]);
      },
    );

    test(
      'when its record is stored and read again, '
      'then its session holds nothing still.',
      () {
        final read = AgentRecord.fromJson(run.record.toJson());

        expect(read.holdsNothing, isTrue);
      },
    );
  });

  group(
    'Given a Codex agent at rest since its launch on "t1", its session not named, as Codex names it only as its first turn begins,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(kind: AgentKind.codex)
          ..askAll([
            const Launched(1, 't1'),
            const Reported('t1', AgentState.idle),
          ]);
      });

      test(
        'when you pause it, and a minute passes with no session, '
        'then it is Paused, to begin anew as it is resumed.',
        () {
          run.ask(const Pause());
          run.pass(AgentMachine.noSessionAfter);
          run.askAll([NoSession(run.attempt), const ProcessEnded('t1')]);

          expect(
            [run.record.stand, run.record.holdsNothing],
            [const Paused(PauseCause.you), true],
          );
        },
      );

      test(
        'when you pause it, your message goes in as the minute passes with no session, and hc loses its terminal before it answers, '
        'then it is Ended, as before: that message may have begun a turn.',
        () {
          run.askAll([const Pause(), const YourMessage()]);
          run.askAll([NoSession(run.attempt), const TerminalLost('t1')]);

          expect(run.phase, AgentPhase.ended);
        },
      );

      group('when its PC restarts, its terminal lost,', () {
        setUp(() => run.ask(const TerminalLost('t1')));

        test('then it is paused, to begin anew as it is resumed.', () {
          expect(
            [run.record.stand, run.record.holdsNothing],
            [const Paused(PauseCause.server), true],
          );
        });

        test(
          'then it comes back by nothing but a word to it: no turn of it was cut.',
          () {
            expect(run.record.comesBack, isFalse);
          },
        );
      });

      test(
        'when its PC restarts, its terminal lost, and another agent\'s message comes, '
        'then it is launched again, the message waiting.',
        () {
          run.askAll([const TerminalLost('t1'), const TheirMessage()]);

          expect(
            [run.effects.last, run.record.held],
            [Launch(run.attempt, LaunchKind.resume), 1],
          );
        },
      );

      test(
        'when you pause it, and its PC restarts before the minute passes, '
        'then it is Paused, to begin anew as it is resumed.',
        () {
          run.askAll([const Pause(), const TerminalLost('t1')]);

          expect(run.record.stand, const Paused(PauseCause.you));
        },
      );

      test(
        'when your message goes in, and its PC restarts before hc answers it, '
        'then it is Ended, as before: that message may have begun a turn.',
        () {
          run.askAll([const YourMessage(), const TerminalLost('t1')]);

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when a server from before S770 launched it, whose record doesn\'t say that it began nothing, and its PC restarts, '
        'then it is Ended, as before: what can\'t be told counts as something.',
        () {
          run.record = storedBeforeS770(run.record);
          run.ask(const TerminalLost('t1'));

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when it is paused so, and its resume\'s program ends with code 1 before it is in, '
        'then it stands stopped by that exit, and can be resumed again.',
        () {
          run.ask(const Pause());
          run.pass(AgentMachine.noSessionAfter);
          run.askAll([NoSession(run.attempt), const ProcessEnded('t1')]);
          run.ask(const Resume());
          endsAtOnce(run, 't2');

          expect(
            [AgentMachine.stopOf(run.record), run.ask(const Resume())],
            [AgentStop.exited, isA<Moved>()],
          );
        },
      );
    },
  );

  test(
    'Given an Antigravity agent at rest since its launch on "t1", its conversation not named, as Antigravity names it only in its first turn, '
    'when you pause it, and a minute passes with none, '
    'then it is Paused, to begin anew as it is resumed.',
    () {
      final run = AgentRun.launched(kind: AgentKind.antigravity)
        ..askAll([
          const Launched(1, 't1'),
          const Reported('t1', AgentState.idle),
          const Pause(),
        ]);

      run.pass(AgentMachine.noSessionAfter);
      run.askAll([NoSession(run.attempt), const ProcessEnded('t1')]);

      expect(run.record.stand, const Paused(PauseCause.you));
    },
  );

  group(
    'Given a paused agent that another agent\'s message resumes, that message waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')..ask(const TheirMessage());
      });

      group('when its new program ends with code 1 before it is in,', () {
        setUp(() => endsAtOnce(run, 't2'));

        test('then it stands stopped by that exit.', () {
          expect(
            [run.phase, AgentMachine.stopIdentityOf(run.record)],
            [
              AgentPhase.stopped,
              (kind: AgentStop.exited, terminal: 't2', at: null),
            ],
          );
        });
      });

      test(
        'when its new program ends with code 1 before it is in, that message is let go, and another comes, '
        'then it is launched again, the new one alone waiting.',
        () {
          final waited = run.lastBatch;
          endsAtOnce(run, 't2');
          // As the service leaves what waited Not sent (S766).
          run.ask(HeldGone(waited));

          run.ask(const TheirMessage());

          expect(
            [run.effects.last, run.record.held],
            [Launch(run.attempt, LaunchKind.resume), 1],
          );
        },
      );

      test(
        'when its new program ends with code 0 before it is in, '
        'then it stands stopped by that exit too, and not as a clean end.',
        () {
          final before = run.record;
          endsAtOnce(run, 't2', exitCode: 0);

          expect(
            [
              AgentMachine.stopOf(run.record),
              AgentMachine.standingStopOf(run.record)?.kind,
              AgentMachine.endsCleanly(before, run.record),
            ],
            [AgentStop.exited, AgentStop.exited, false],
          );
        },
      );

      test(
        'when hc loses its new terminal before it is in, '
        'then it is paused, with no stop: its program ended nothing.',
        () {
          run.askAll([Launched(run.attempt, 't2'), const TerminalLost('t2')]);

          expect(
            [run.record.stand, AgentMachine.stopOf(run.record)],
            [const Paused(PauseCause.you), null],
          );
        },
      );

      test(
        'when its new program ends before it is in, and it comes back on "t3", '
        'then it stands stopped no more.',
        () {
          endsAtOnce(run, 't2');
          run.ask(const Resume());
          run.askAll([
            Launched(run.attempt, 't3'),
            const Reported('t3', AgentState.idle),
          ]);

          expect(AgentMachine.stopOf(run.record), null);
        },
      );
    },
  );

  group(
    'Given an agent whose program exited with code 1, that you resume, your message to it waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.endedFrom('t1', exitCode: 1)
          ..askAll([const Resume(), const YourMessage()]);
      });

      group('when its new program ends with code 1 before it is in,', () {
        setUp(() => endsAtOnce(run, 't2'));

        test(
          'then it stands stopped by that exit, as one that couldn\'t come back.',
          () {
            expect(
              [
                AgentMachine.stopIdentityOf(run.record),
                run.record.endedComingBack,
              ],
              [(kind: AgentStop.exited, terminal: 't2', at: null), true],
            );
          },
        );
      });

      test(
        'when its new program ends with code 0 before it is in, '
        'then it stands stopped by that exit too, and not as a clean end.',
        () {
          final before = run.record;
          endsAtOnce(run, 't2', exitCode: 0);

          expect(
            [
              AgentMachine.stopOf(run.record),
              run.record.endedComingBack,
              AgentMachine.endsCleanly(before, run.record),
            ],
            [AgentStop.exited, true, false],
          );
        },
      );

      test(
        'when its PC restarts before it is in, its terminal lost, '
        'then it is Ended, as before: its program ended nothing.',
        () {
          run.askAll([Launched(run.attempt, 't2'), const TerminalLost('t2')]);

          expect(run.phase, AgentPhase.ended);
        },
      );
    },
  );

  test(
    'Given a paused agent that a unit resumes, '
    'when its new program ends before it is in, '
    'then it stands stopped by that exit.',
    () {
      final run = AgentRun.pausedFrom('t1')
        ..ask(const Resume(why: ResumeCause.unit));

      endsAtOnce(run, 't2');

      expect(AgentMachine.stopOf(run.record), AgentStop.exited);
    },
  );

  test(
    'Given an agent at rest on "t1" that a pick of another subscription relaunches, '
    'when its new program ends before it is in, '
    'then it stands stopped by that exit.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Relaunch(RelaunchCause.subscription))
        ..ask(const ProcessEnded('t1'));

      endsAtOnce(run, 't2');

      expect(AgentMachine.stopOf(run.record), AgentStop.exited);
    },
  );

  test(
    'Given an agent Pause all held with `sleep 600` left running and Resume all lets go of, resumed, '
    'when its new program ends before it is in, '
    'then it stands stopped by that exit, on its way back no more.',
    () {
      final run =
          AgentRun.pausedFrom(
              't1',
              why: PauseCause.pauseAll,
              leftRunning: 'sleep 600',
            )
            ..ask(const LetGo())
            ..ask(const Resume(why: ResumeCause.all));

      endsAtOnce(run, 't2');

      expect(
        [
          AgentMachine.stopOf(run.record),
          run.record.comingBack,
          AgentMachine.wireOf(run.record).resuming,
          AgentMachine.wireOf(run.record).inPauseAll,
        ],
        [AgentStop.exited, false, false, false],
      );
    },
  );

  test(
    'Given an agent whose resume\'s program ended before it was in, '
    'when you archive it, '
    'then it is archived, with no stop.',
    () {
      final run = AgentRun.pausedFrom('t1')..ask(const Resume());
      endsAtOnce(run, 't2');

      run.ask(const Archive());

      expect(
        [run.record.archived, AgentMachine.stopOf(run.record)],
        [true, null],
      );
    },
  );

  test(
    'Given an agent whose move onto a newer version\'s program ended before it was in, '
    'when its record is read, '
    'then it says so as that move\'s failure, not as a stop (S147).',
    () {
      final run = AgentRun.restingOn('t1');
      run.askAll([
        const VersionRead('t1', '2.1.300'),
        MoveTo('2.1.330', foundAt: run.now, now: true),
      ]);
      run.askAll([
        StartMove(run.record.admissible!.id, at: run.now),
        const ProcessEnded('t1'),
      ]);
      endsAtOnce(run, 't2');

      expect(
        [run.record.moveFailure, AgentMachine.stopOf(run.record)],
        ['it ended before it was ready, with exit code 1', null],
      );
    },
  );
}
