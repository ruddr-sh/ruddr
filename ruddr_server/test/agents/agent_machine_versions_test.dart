import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A move onto a newer Claude Code or Codex as the agent's record keeps it
/// (S147 round 4; agents.md, Onto a new Claude Code or Codex): asked with
/// the time its version was found, due at a rest after a turn's end its
/// transcript marked after then, or at once for Update all now; admitted
/// by the fleet, its start kept before its old terminal ends; then
/// settled, or kept failed, paused on its session.
void main() {
  /// [minutes] past the machine's epoch, 09:00.
  DateTime at(int minutes) => machineEpoch.add(Duration(minutes: minutes));

  /// The moves of a turn on [terminal] that its transcript ends at [ended],
  /// hc saying idle after it.
  List<AgentMove> turnOn(String terminal, {required DateTime ended}) => [
    Typed(terminal),
    LaneAnswered(terminal),
    Reported(terminal, AgentState.working),
    TurnEnded(terminal, at: ended),
    Reported(terminal, AgentState.idle),
  ];

  group(
    'Given an agent resting on "t1", on 2.1.300, asked to move onto 2.1.330 found at 09:10,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const VersionRead('t1', '2.1.300'),
            MoveTo('2.1.330', foundAt: at(10)),
          ]);
      });

      test(
        'when a turn\'s end its transcript marked at 09:09 is read back with its history, '
        'then its move is not due at that rest.',
        () {
          run.ask(TurnEnded('t1', at: at(9), read: true));

          expect(run.record.admissible, isNull);
        },
      );

      test(
        'when its next turn ends at 09:12, as hc says idle, '
        'then its move onto 2.1.330 is due at that rest.',
        () {
          run.askAll(turnOn('t1', ended: at(12)));

          expect(run.record.admissible?.target, '2.1.330');
        },
      );

      test(
        'when Update all now asks it again for 2.1.330, '
        'then its move is due at its current rest, found at 09:10 still.',
        () {
          run.ask(MoveTo('2.1.330', foundAt: at(20), now: true));

          expect(
            (run.record.admissible?.target, run.record.admissible?.foundAt),
            ('2.1.330', at(10)),
          );
        },
      );

      test(
        'when Update all now asks it again for 2.1.330, and the fleet admits it at 09:20, its old terminal "t1" ending and its new one "t2", launched on 2.1.330, reporting idle, '
        'then it is never at work, from its move\'s start to its new terminal\'s rest: a move from rest is no turn of its own.',
        () {
          run.ask(MoveTo('2.1.330', foundAt: at(20), now: true));
          final steps = <(AgentPhase, bool)>[];
          void step(List<AgentMove> moves) {
            run.askAll(moves);
            steps.add((run.phase, run.record.atWork));
          }

          step([StartMove(run.record.admissible!.id, at: at(20))]);
          step([const ProcessEnded('t1')]);
          step([Launched(run.attempt, 't2')]);
          step([const VersionRead('t2', '2.1.330', launched: true)]);
          step([const Reported('t2', AgentState.idle)]);

          expect(steps, [
            (AgentPhase.moving, false),
            (AgentPhase.moving, false),
            (AgentPhase.moving, false),
            (AgentPhase.moving, false),
            (AgentPhase.resting, false),
          ]);
        },
      );

      test(
        'when its relaunch under the launch now is asked, as it is behind the launch too,'
        'then no relaunch opens, its move onto 2.1.330 due at its current rest for the fleet to admit.',
        () {
          run.ask(const Relaunch(RelaunchCause.behind));

          expect(
            (run.record.openMove, run.record.admissible?.target),
            (null, '2.1.330'),
          );
        },
      );

      test(
        'when its relaunch under the launch now is asked, and the fleet admits its move at 09:20, its old terminal ending, '
        'then it launches once, its relaunch owed no longer.',
        () {
          run.ask(const Relaunch(RelaunchCause.behind));
          final effects = run.effects.length;
          run.askAll([
            StartMove(run.record.admissible!.id, at: at(20)),
            const ProcessEnded('t1'),
          ]);

          expect(
            (
              run.effects.sublist(effects).whereType<Launch>().length,
              run.record.choices.relaunch,
            ),
            (1, null),
          );
        },
      );

      test(
        'when 2.1.340 is found at 09:20, '
        'then a move onto 2.1.340, found at 09:20, takes its place.',
        () {
          run.ask(MoveTo('2.1.340', foundAt: at(20)));

          expect(
            [
              for (final it in run.record.versionMoves)
                (it.target, it.foundAt, it.phase),
            ],
            [('2.1.340', at(20), VersionPhase.asked)],
          );
        },
      );

      test(
        'when 2.1.320 is asked, '
        'then it is refused, its move onto 2.1.330 asked as before.',
        () {
          final asked = run.ask(MoveTo('2.1.320', foundAt: at(20)));

          expect(
            (asked is Refused, run.record.openVersionMove?.target),
            (true, '2.1.330'),
          );
        },
      );

      test(
        'when its transcript names 2.1.330 in a line it wrote, '
        'then its move is over, as it runs 2.1.330.',
        () {
          run.ask(const VersionRead('t1', '2.1.330'));

          expect(
            (run.record.openVersionMove, run.record.runningVersion),
            (null, '2.1.330'),
          );
        },
      );

      test(
        'when it pauses, its terminal ending, '
        'then its move is over, its next launch on the version installed.',
        () {
          run.ask(const Pause());
          run.askAll([
            PauseCompacts(run.attempt, compacts: false),
            const ProcessEnded('t1'),
          ]);

          expect(
            (run.record.stand, run.record.openVersionMove),
            (const Paused(PauseCause.you), null),
          );
        },
      );

      test(
        'when the server restarts, hc telling "t1" idle, '
        'then its move onto 2.1.330 is asked as it was, found at 09:10.',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: machineEpoch,
              attempt: 1,
              status: AgentState.idle,
              named: true,
            ),
          ]);

          expect(
            (
              run.record.openVersionMove?.target,
              run.record.openVersionMove?.foundAt,
              run.record.openVersionMove?.phase,
            ),
            ('2.1.330', at(10), VersionPhase.asked),
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1", on 2.1.300, asked to move onto 2.1.330 found at 09:10,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const VersionRead('t1', '2.1.300'),
            MoveTo('2.1.330', foundAt: at(10)),
          ]);
      });

      test(
        'when its transcript marks its turn\'s end at 09:12 while hc says it works on, '
        'then its move is not due.',
        () {
          run.ask(TurnEnded('t1', at: at(12)));

          expect(run.record.admissible, isNull);
        },
      );

      test(
        'when its transcript marks its turn\'s end at 09:12 as hc says it\'s blocked on you, '
        'then its move is not due.',
        () {
          run.askAll([
            TurnEnded('t1', at: at(12)),
            const Reported('t1', AgentState.blocked, asks: true),
          ]);

          expect(run.record.admissible, isNull);
        },
      );

      test(
        'when its turn ends short on a lost connection at 09:12, hc saying idle, '
        'then its move is not due while it\'s interrupted.',
        () {
          run.askAll([
            TurnFailed(
              't1',
              interruptionOf(InterruptionCause.connection, at(12)),
            ),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            (run.record.stand, run.record.admissible),
            (const Interrupted(), null),
          );
        },
      );
    },
  );

  test(
    'Given an agent paused from "t1", which ran 2.1.300, '
    'when a move onto 2.1.330 is asked, '
    'then it is refused, as its next launch is on the version installed.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const VersionRead('t1', '2.1.300'))
        ..ask(const Pause());
      run.askAll([
        PauseCompacts(run.attempt, compacts: false),
        const ProcessEnded('t1'),
      ]);

      final asked = run.ask(MoveTo('2.1.330', foundAt: at(10)));

      expect(asked, isA<Refused>());
      expect(run.record.versionMoves, isEmpty);
    },
  );

  group(
    'Given an agent resting on "t1", on 2.1.300, whose move onto 2.1.330, found at 09:10, is due after its turn ended at 09:12,',
    () {
      late AgentRun run;
      late int move;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..askAll([
            const VersionRead('t1', '2.1.300'),
            MoveTo('2.1.330', foundAt: at(10)),
          ])
          ..askAll(turnOn('t1', ended: at(12)));
        move = run.record.admissible!.id;
      });

      group('when the fleet admits it at 09:13,', () {
        late int effects;

        setUp(() {
          effects = run.effects.length;
          run.ask(StartMove(move, at: at(13)));
        });

        test(
          'then its start is kept at 09:13 as its old terminal "t1" is asked to end.',
          () {
            expect(
              (
                run.record.openVersionMove?.phase,
                run.record.openVersionMove?.startedAt,
                run.effects.sublist(effects).single,
              ),
              (VersionPhase.launched, at(13), const EndTerminal('t1')),
            );
          },
        );

        test('then it moves by its relaunch, stopping "t1".', () {
          final stand = run.record.stand as Moving;

          expect(
            (stand.kind, stand.step),
            (MoveKind.relaunch, MoveStep.stopping),
          );
        });
      });

      test(
        'when the fleet admits it, and 2.1.340 is found after, '
        'then 2.1.340 is refused, its move onto 2.1.330 going on.',
        () {
          run.ask(StartMove(move, at: at(13)));

          final asked = run.ask(MoveTo('2.1.340', foundAt: at(14)));

          expect(
            (
              asked is Refused,
              run.record.openVersionMove?.target,
              run.record.openVersionMove?.phase,
            ),
            (true, '2.1.330', VersionPhase.launched),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and its new one "t2", launched on 2.1.330, reports idle, '
        'then its move settled, the agent running 2.1.330 on "t2".',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.askAll([
            Launched(run.attempt, 't2'),
            const VersionRead('t2', '2.1.330', launched: true),
            const Reported('t2', AgentState.idle),
          ]);

          expect(
            (
              run.record.versionMoves.last.phase,
              run.record.liveTerminal?.address,
              run.record.runningVersion,
              run.record.stand,
            ),
            (VersionPhase.settled, 't2', '2.1.330', const Running()),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and its new one "t2" exits before it reports, '
        'then its move is kept failed, the agent paused on its session for it.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.askAll([Launched(run.attempt, 't2'), const ProcessEnded('t2')]);

          expect(
            (
              run.record.versionMoves.last.phase,
              run.record.stand,
              run.record.movingTo,
              run.record.moveFailure,
            ),
            (
              VersionPhase.failed,
              const Paused(PauseCause.server),
              '2.1.330',
              'it ended before it was ready',
            ),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and its new one "t2" exits with code 1 before it reports, '
        'then its move is kept failed, with why: it ended before it was ready, with exit code 1.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.askAll([
            Launched(run.attempt, 't2'),
            const ProcessEnded('t2', exitCode: 1),
          ]);

          expect(
            (run.record.versionMoves.last.phase, run.record.moveFailure),
            (
              VersionPhase.failed,
              'it ended before it was ready, with exit code 1',
            ),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, hc\'s answer to the launch is lost, and hc comes back keeping "t2", that launch\'s, finished with code 1, '
        'then its move is kept failed, with why, the agent paused, never launched again.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(LaunchLost(run.attempt));
          final launch = run.record.launchOf(run.attempt)!.id;
          final effects = run.effects.length;
          run.hcBack(
            const [],
            finished: [
              HcTerminal(
                't2',
                createdAt: at(13),
                attempt: run.attempt,
                launch: launch,
                exitCode: 1,
              ),
            ],
          );

          expect(
            (
              run.record.versionMoves.last.phase,
              run.record.moveFailure,
              run.record.stand,
              run.effects.sublist(effects).whereType<Launch>().length,
            ),
            (
              VersionPhase.failed,
              'it ended before it was ready, with exit code 1',
              const Paused(PauseCause.server),
              0,
            ),
          );
        },
      );

      group(
        'when the fleet admits it, its old terminal ends, its launch\'s answer is lost, hc comes back with nothing of it, and the launch it runs again is lost too,',
        () {
          late int first;

          setUp(() {
            run.askAll([
              StartMove(move, at: at(13)),
              const ProcessEnded('t1'),
            ]);
            run.ask(LaunchLost(run.attempt));
            first = run.record.launchOf(run.attempt)!.id;
            run.hcBack(const []);
            run.ask(LaunchLost(run.attempt));
          });

          test(
            'and hc comes back keeping "t2", the first launch\'s, finished, with "t3", the second\'s, idle, '
            'then its move settled on "t3".',
            () {
              run.hcBack(
                [
                  HcTerminal(
                    't3',
                    createdAt: at(14),
                    attempt: run.attempt,
                    launch: run.record.launchOf(run.attempt)!.id,
                    status: AgentState.idle,
                    named: true,
                  ),
                ],
                finished: [
                  HcTerminal(
                    't2',
                    createdAt: at(13),
                    attempt: run.attempt,
                    launch: first,
                    exitCode: 1,
                  ),
                ],
              );

              expect(
                (
                  run.record.versionMoves.last.phase,
                  run.record.liveTerminal?.address,
                ),
                (VersionPhase.settled, 't3'),
              );
            },
          );

          test(
            'and hc tells "t2", the first launch\'s, ended, '
            'then the second launch waits on, its move under way.',
            () {
              run.ask(
                AttemptEnded(
                  run.attempt,
                  terminal: 't2',
                  launch: first,
                  exitCode: 1,
                ),
              );

              expect(
                (
                  run.record.versionMoves.last.phase,
                  run.record.launchOf(run.attempt)?.phase,
                ),
                (VersionPhase.launched, LaunchPhase.lost),
              );
            },
          );

          test(
            'and hc comes back keeping only "t2", the first launch\'s, finished, '
            'then its move is not failed by it: it launches again, as with nothing of it.',
            () {
              final effects = run.effects.length;
              run.hcBack(
                const [],
                finished: [
                  HcTerminal(
                    't2',
                    createdAt: at(13),
                    attempt: run.attempt,
                    launch: first,
                    exitCode: 1,
                  ),
                ],
              );

              expect(
                (
                  run.record.versionMoves.last.phase,
                  run.effects.sublist(effects).whereType<Launch>().length,
                ),
                (VersionPhase.launched, 1),
              );
            },
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, hc\'s answer to the launch is lost, and hc comes back with "t2" idle in its snapshot, labelled 2.1.330, '
        'then it runs 2.1.330 on "t2".',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(LaunchLost(run.attempt));
          run.hcBack([
            HcTerminal(
              't2',
              createdAt: at(13),
              attempt: run.attempt,
              version: '2.1.330',
              status: AgentState.idle,
              named: true,
            ),
          ]);

          expect(
            (run.record.liveTerminal?.address, run.record.runningVersion),
            ('t2', '2.1.330'),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and its new one "t2" exits while hc holds its answer to the launch, '
        'then its move is kept failed, the agent paused, never ended.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(AttemptEnded(run.attempt, terminal: 't2'));

          expect(
            (run.record.versionMoves.last.phase, run.record.stand),
            (VersionPhase.failed, const Paused(PauseCause.server)),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, hc\'s answer to the launch is lost, and hc comes back with "t2" idle in its snapshot, '
        'then its move settled on "t2".',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(LaunchLost(run.attempt));
          run.hcBack([
            HcTerminal(
              't2',
              createdAt: at(13),
              attempt: run.attempt,
              status: AgentState.idle,
              named: true,
            ),
          ]);

          expect(
            (
              run.record.versionMoves.last.phase,
              run.record.liveTerminal?.address,
              run.record.stand,
            ),
            (VersionPhase.settled, 't2', const Running()),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and hc refuses the launch, '
        'then its move waits for hc\'s return, launched still.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(LaunchRefused(run.attempt, 'hc is going down'));

          expect(
            (
              run.record.openVersionMove?.phase,
              run.record.openMove?.step,
            ),
            (VersionPhase.launched, MoveStep.launching),
          );
        },
      );

      test(
        'when the fleet admits it, its old terminal ends, and Ruddr can\'t run its launch, its rules not written, '
        'then its move fails at once, saying why, and it stands paused, waiting for no return of hc\'s (S385).',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.ask(LaunchNotRun(run.attempt, 'its rules could not be written'));

          expect(
            (
              run.record.openMove,
              run.record.versionMoves.last.phase,
              run.record.versionMoves.last.why,
              run.record.stand is Paused,
            ),
            (
              null,
              VersionPhase.failed,
              'its rules or its token could not be written',
              true,
            ),
          );
        },
      );

      test(
        'when the fleet admits it, its new one "t2" exits before it reports, and you resume it on "t3", '
        'then it no longer reads as kept failed.',
        () {
          run.askAll([
            StartMove(move, at: at(13)),
            const ProcessEnded('t1'),
          ]);
          run.askAll([Launched(run.attempt, 't2'), const ProcessEnded('t2')]);
          run.ask(const Resume());
          run.askAll([
            Launched(run.attempt, 't3'),
            const Reported('t3', AgentState.idle),
          ]);

          expect(
            (run.record.movingTo, run.record.moveFailure),
            (null, null),
          );
        },
      );
    },
  );

  group('Given an agent on "t1", its launch\'s label naming 2.1.300,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..ask(const VersionRead('t1', '2.1.300', launched: true));
    });

    test(
      'when its transcript names 2.1.330 in a line it wrote, '
      'then it runs 2.1.330.',
      () {
        run.ask(const VersionRead('t1', '2.1.330'));

        expect(run.record.runningVersion, '2.1.330');
      },
    );

    test(
      'when its transcript names 2.1.330, and its label is read again, '
      'then it runs 2.1.330 still.',
      () {
        run.askAll([
          const VersionRead('t1', '2.1.330'),
          const VersionRead('t1', '2.1.300', launched: true),
        ]);

        expect(run.record.runningVersion, '2.1.330');
      },
    );
  });
}
