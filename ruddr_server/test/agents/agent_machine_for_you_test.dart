import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// One event for you, from the agent's machine (S211; shell.md, One event
/// for you): its record keeps the newest, its time written once, across a
/// restart. At work is its turn as its transcript reads it (chat-list/p2
/// A; the ruling on round 3): Starting, Working, Compacting or Moving
/// while a line that starts a turn was read after its newest end on its
/// live terminal; shells, a compaction at rest, a launch or a move that
/// opened no turn (L237), a block on you, a pause and an end never are.
void main() {
  final at5 = machineEpoch.add(const Duration(seconds: 5));
  final at3 = machineEpoch.add(const Duration(seconds: 3));
  final at7 = machineEpoch.add(const Duration(seconds: 7));

  group('Given a resting agent on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    test(
      'when an Allow?\'s event for you comes at 09:00:05, '
      'then its record keeps it, an Allow?\'s at 09:00:05.',
      () {
        run.ask(ForYouCame(ForYouKind.allow, at5));

        expect(run.record.forYou, ForYou(ForYouKind.allow, at5));
      },
    );

    test(
      'when a reply\'s event for you comes at 09:00:05, '
      'then it is still Resting, and the event asks nothing done.',
      () {
        final asked = run.ask(ForYouCame(ForYouKind.reply, at5));

        expect(
          [run.phase, (asked as Moved).effects],
          [AgentPhase.resting, isEmpty],
        );
      },
    );

    test(
      'when an Allow?\'s event for you comes at 09:00:05, and then a reply\'s at 09:00:03, '
      'then its record still keeps the Allow?\'s: the older one is stale.',
      () {
        run.ask(ForYouCame(ForYouKind.allow, at5));
        final older = run.ask(ForYouCame(ForYouKind.reply, at3));

        expect(
          [run.record.forYou, (older as Refused).kind],
          [ForYou(ForYouKind.allow, at5), Refusal.stale],
        );
      },
    );

    test(
      'when an Allow?\'s event for you comes at 09:00:05, and then a stop\'s at that same time, '
      'then its record still keeps the Allow?\'s: an event\'s time is written once.',
      () {
        run.ask(ForYouCame(ForYouKind.allow, at5));
        final again = run.ask(ForYouCame(ForYouKind.stop, at5));

        expect(
          [run.record.forYou, (again as Refused).kind],
          [ForYou(ForYouKind.allow, at5), Refusal.stale],
        );
      },
    );

    test(
      'when a page\'s event for you comes at 09:00:05, and the server restarts with hc saying "t1" is idle, '
      'then its record keeps it, a page\'s at 09:00:05.',
      () {
        run.ask(ForYouCame(ForYouKind.page, at5));
        run.restart([
          HcTerminal('t1', createdAt: machineEpoch, status: AgentState.idle),
        ]);

        expect(run.record.forYou, ForYou(ForYouKind.page, at5));
      },
    );

    test(
      'when it is given a task, hc saying it works, before its transcript reads the task\'s line, '
      'then it is not at work yet: its turn is read from its transcript alone.',
      () {
        run.askAll([
          const Typed('t1'),
          const LaneAnswered('t1'),
          const Reported('t1', AgentState.working),
        ]);

        expect([run.phase, run.record.atWork], [AgentPhase.working, false]);
      },
    );

    test(
      'when it is given a task, hc saying it works, and its transcript reads the task\'s line at 09:00:03, '
      'then it is at work.',
      () {
        run.askAll([
          const Typed('t1'),
          const LaneAnswered('t1'),
          const Reported('t1', AgentState.working),
          TurnBegan('t1', at: at3),
        ]);

        expect(run.record.atWork, true);
      },
    );

    test(
      'when the idle rule compacts it, its /compact going in and hc saying it works on it, and its line closes the compaction before hc says idle, '
      'then it is not at work: a compaction\'s lines start no turn.',
      () {
        run.ask(const IdleCompact());
        run.askAll([
          LaneAnswered('t1', ask: run.lastAsk),
          const Reported('t1', AgentState.working),
          Compacted('t1', at: run.now),
        ]);

        expect(run.record.atWork, false);
      },
    );

    test(
      'when the server restarts with hc saying "t1" works with a background shell, and its transcript\'s read back finds a background job\'s notice at 09:00:05 begun while it was down, '
      'then it is at work, the shell still running.',
      () {
        run.restart([
          HcTerminal(
            't1',
            createdAt: machineEpoch,
            status: AgentState.working,
            shells: true,
          ),
        ]);
        run.ask(TurnBegan('t1', at: at5));

        expect(run.record.atWork, true);
      },
    );

    test(
      'when the server restarts with hc saying "t1" works with a background shell, and its transcript\'s read back finds no turn begun since its end, '
      'then it is not at work: shells never decide it.',
      () {
        run.restart([
          HcTerminal(
            't1',
            createdAt: machineEpoch,
            status: AgentState.working,
            shells: true,
          ),
        ]);

        expect([run.phase, run.record.atWork], [AgentPhase.working, false]);
      },
    );

    test(
      'when you pause it, '
      'then it is not at work.',
      () {
        run
          ..ask(const Pause(why: PauseCause.you))
          ..askAll([
            PauseCompacts(run.attempt, compacts: false),
            const ProcessEnded('t1'),
          ]);

        expect([run.phase, run.record.atWork], [AgentPhase.paused, false]);
      },
    );
  });

  group(
    'Given an agent working on "t1", its transcript having read your message\'s line at 09:00:03,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(TurnBegan('t1', at: at3));
      });

      test(
        'when Claude compacts its context on its own in its turn, its line read, '
        'then it is at work: a compaction within a run is its turn\'s.',
        () {
          run.ask(Compacted('t1', at: run.now));

          expect([run.phase, run.record.atWork], [AgentPhase.working, true]);
        },
      );

      test(
        'when you ask Compact now while it works, '
        'then it is at work: its /compact waits for its turn, which still runs.',
        () {
          run.ask(const CompactNow());

          expect([run.phase, run.record.atWork], [AgentPhase.compacting, true]);
        },
      );

      test(
        'when you ask Compact now while it works, and its turn ends, its /compact going in, '
        'then it is not at work: its compaction is at rest.',
        () {
          run.askAll([
            const CompactNow(),
            TurnEnded('t1', at: at5),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [run.phase, run.record.atWork],
            [AgentPhase.compacting, false],
          );
        },
      );

      test(
        'when its turn ends, and the idle rule compacts it, its /compact going in and hc saying it works on it, '
        'then it is not at work: a compaction at rest isn\'t work.',
        () {
          run.askAll([
            TurnEnded('t1', at: at5),
            const Reported('t1', AgentState.idle),
            const IdleCompact(),
          ]);
          run.askAll([
            LaneAnswered('t1', ask: run.lastAsk),
            const Reported('t1', AgentState.working),
          ]);

          expect(
            [run.phase, run.record.atWork],
            [AgentPhase.compacting, false],
          );
        },
      );

      test(
        'when you start it fresh, its old terminal "t1" asked to end, '
        'then it is at work while it moves: its turn still runs on "t1".',
        () {
          run.ask(const StartFresh());

          expect([run.phase, run.record.atWork], [AgentPhase.moving, true]);
        },
      );

      test(
        'when you start it fresh, and its transcript reads its turn\'s end at 09:00:05 before "t1" ends, '
        'then it is not at work while it moves: its turn ended.',
        () {
          run.askAll([const StartFresh(), TurnEnded('t1', at: at5)]);

          expect([run.phase, run.record.atWork], [AgentPhase.moving, false]);
        },
      );

      test(
        'when you start it fresh, and "t1" ends, '
        'then it is not at work while it moves: its turn ended with its terminal.',
        () {
          run.askAll([const StartFresh(), const ProcessEnded('t1')]);

          expect([run.phase, run.record.atWork], [AgentPhase.moving, false]);
        },
      );

      test(
        'when its transcript reads its turn\'s end at 09:00:05, before hc says idle, '
        'then it is not at work: its end is read from its transcript.',
        () {
          run.ask(TurnEnded('t1', at: at5));

          expect(run.record.atWork, false);
        },
      );

      test(
        'when its turn ends at 09:00:05 with two background shells running, hc saying it works with them, '
        'then it is not at work: shells never decide it.',
        () {
          run.askAll([
            TurnEnded('t1', at: at5),
            const Reported('t1', AgentState.working, shells: true),
          ]);

          expect(run.record.atWork, false);
        },
      );

      test(
        'when its turn ends at 09:00:05 with two background shells running, and its transcript reads the first job\'s completion notice at 09:00:07, the other still running, '
        'then it is at work: the notice starts its turn, shells running or not.',
        () {
          run.askAll([
            TurnEnded('t1', at: at5),
            const Reported('t1', AgentState.working, shells: true),
            TurnBegan('t1', at: at7),
          ]);

          expect(run.record.atWork, true);
        },
      );

      test(
        'when its Allow? comes to wait for you, '
        'then it is not at work: it is Blocked on you.',
        () {
          run.ask(const Reported('t1', AgentState.blocked, asks: true));

          expect([run.phase, run.record.atWork], [AgentPhase.blocked, false]);
        },
      );

      test(
        'when the server restarts with hc saying "t1" works, its turn\'s start still the newest its transcript read, '
        'then it is at work as it was.',
        () {
          run.restart([
            HcTerminal(
              't1',
              createdAt: machineEpoch,
              status: AgentState.working,
            ),
          ]);

          expect(run.record.atWork, true);
        },
      );
    },
  );

  group('Given a launched agent,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.launched();
    });

    test(
      'when hc runs its terminal "t1", before its first report, '
      'then it is not at work while it starts: a launch is no turn of its own (L237).',
      () {
        run.ask(const Launched(1, 't1'));

        expect([run.phase, run.record.atWork], [AgentPhase.starting, false]);
      },
    );

    test(
      'when hc runs its terminal "t1", and its transcript reads its task\'s line at 09:00:05 before its first report, '
      'then it is at work while it starts: the turn is its own.',
      () {
        run.askAll([const Launched(1, 't1'), TurnBegan('t1', at: at5)]);

        expect([run.phase, run.record.atWork], [AgentPhase.starting, true]);
      },
    );
  });

  group(
    'Given an agent on "t1" whose turn stopped on its usage limit, switching to the "Second" subscription,',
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
        );
      });

      group(
        'when its try restarts it, "t1" ending, and its new terminal "t2" reporting idle as "Continue where you stopped." is typed into it,',
        () {
          setUp(() {
            run.ask(const NextTry(restart: true));
            run.ask(const ProcessEnded('t1'));
            run.askAll([
              Launched(run.attempt, 't2'),
              const Reported('t2', AgentState.idle),
            ]);
          });

          test(
            'then it is not at work while it moves: the note is not read yet.',
            () {
              expect(
                [(run.record.stand as Moving).step, run.record.atWork],
                [MoveStep.typing, false],
              );
            },
          );

          test(
            'and its transcript reads the note\'s line at 09:00:05, before its ask is proved, '
            'then it is at work while it moves: the note\'s turn is its own.',
            () {
              run.ask(TurnBegan('t2', at: at5));

              expect(
                [(run.record.stand as Moving).step, run.record.atWork],
                [MoveStep.typing, true],
              );
            },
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
      'when you resume it, '
      'then it is not at work while it moves: a resume from rest is no turn of its own (L237).',
      () {
        run.ask(const Resume());

        expect([run.phase, run.record.atWork], [AgentPhase.moving, false]);
      },
    );

    test(
      'when you resume it, hc runs its new terminal "t2", and its transcript reads a line that starts a turn at 09:00:05, '
      'then it is at work while it moves: the turn is its own.',
      () {
        run.ask(const Resume());
        run.askAll([Launched(run.attempt, 't2'), TurnBegan('t2', at: at5)]);

        expect([run.phase, run.record.atWork], [AgentPhase.moving, true]);
      },
    );
  });
}
