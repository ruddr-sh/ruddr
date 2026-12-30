import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Whether an agent rests is one question on its record (S896), asked with what
/// may still run of what it started. A routine's run and the words you saved in
/// its page go in beside a command it left running, which may never end; a
/// member's next unit and `ruddr wake rest` wait for its own runs, and its
/// coordinator hears that it has nothing to start only once none goes on
/// (S297, S439). hc and the transcript are told as the service tells them.
void main() {
  const server = '2026-11-21T09:00:00.000Z npm run dev';
  const tests = '2026-11-21T09:00:00.000Z dart test';

  /// An agent of [kind] on "t1", in a turn its transcript began, hc saying it
  /// works (mechanics only).
  AgentRun inTurn({AgentKind kind = AgentKind.claude}) {
    final run = AgentRun.restingOn('t1', kind: kind);
    return run
      ..askAll([
        TurnBegan('t1', at: run.now),
        Typed('t1', at: run.now),
        const Reported('t1', AgentState.working),
      ])
      ..pass(const Duration(minutes: 1));
  }

  /// [run]'s transcript tells its turn's end (mechanics only).
  void transcriptEnds(AgentRun run) {
    run
      ..pass(const Duration(seconds: 1))
      ..ask(TurnEnded('t1', at: run.now));
  }

  group(
    'Given a Claude in its turn, nothing it started running beside it,',
    () {
      group('when that turn ends, hc saying it rests,', () {
        late AgentRecord record;

        setUpAll(() {
          final run = inTurn();
          transcriptEnds(run);
          run.ask(const Reported('t1', AgentState.idle));
          record = run.record;
        });

        test(
          'then a routine\'s run and the words you saved in its page go in.',
          () {
            expect(record.takesRuddrsOwn, isTrue);
          },
        );

        test(
          'then its next unit goes in.',
          () {
            expect(record.rests(StillRuns.unheard), isTrue);
          },
        );

        test(
          'then a wake at its rest goes, and one of its coordinator\'s once it has nothing to start.',
          () {
            expect(record.rests(StillRuns.nothing), isTrue);
          },
        );
      });
    },
  );

  group('Given a Claude in its turn, `npm run dev` started in it,', () {
    group(
      'when that turn ends with it running, hc saying "1 shell still running",',
      () {
        late AgentRecord record;

        setUpAll(() {
          final run = inTurn()
            ..ask(const BackgroundRead('t1', running: {server}));
          transcriptEnds(run);
          run.ask(const Reported('t1', AgentState.working, shells: true));
          record = run.record;
        });

        test(
          'then a routine\'s run and the words you saved in its page go in beside it.',
          () {
            expect(record.takesRuddrsOwn, isTrue);
          },
        );

        test(
          'then its next unit waits.',
          () {
            expect(record.rests(StillRuns.unheard), isFalse);
          },
        );

        test(
          'then a wake at its rest waits, and one of its coordinator\'s once it has nothing to start.',
          () {
            expect(record.rests(StillRuns.nothing), isFalse);
          },
        );
      },
    );
  });

  group(
    'Given a Claude in its turn, its own tests started in it in the background,',
    () {
      late AgentRun run;

      setUp(() {
        run = inTurn()..ask(const BackgroundRead('t1', running: {tests}));
      });

      group(
        'when that turn ends with them running, hc saying "1 shell still running",',
        () {
          late AgentRecord record;

          setUp(() {
            transcriptEnds(run);
            run.ask(const Reported('t1', AgentState.working, shells: true));
            record = run.record;
          });

          test(
            'then a routine\'s run and the words you saved in its page go in beside them.',
            () {
              expect(record.takesRuddrsOwn, isTrue);
            },
          );

          test(
            'then its next unit waits for them.',
            () {
              expect(record.rests(StillRuns.unheard), isFalse);
            },
          );

          test(
            'then a wake at its rest waits, and one of its coordinator\'s once it has nothing to start.',
            () {
              expect(record.rests(StillRuns.nothing), isFalse);
            },
          );
        },
      );

      group(
        'when that turn ends with them running, hc saying it rests,',
        () {
          late AgentRecord record;

          setUp(() {
            transcriptEnds(run);
            run.ask(const Reported('t1', AgentState.idle));
            record = run.record;
          });

          test(
            'then a routine\'s run and the words you saved in its page go in beside them.',
            () {
              expect(record.takesRuddrsOwn, isTrue);
            },
          );

          test(
            'then its next unit waits for them.',
            () {
              expect(record.rests(StillRuns.unheard), isFalse);
            },
          );

          test(
            'then a wake at its rest waits, and one of its coordinator\'s once it has nothing to start.',
            () {
              expect(record.rests(StillRuns.nothing), isFalse);
            },
          );
        },
      );
    },
  );

  group('Given a Codex in its turn, `npm run dev` started in it,', () {
    group(
      'when that turn ends with it running, hc calling it at work still,',
      () {
        late AgentRecord record;

        setUpAll(() {
          final run = inTurn(kind: AgentKind.codex)
            ..ask(const BackgroundRead('t1', running: {server}));
          transcriptEnds(run);
          record = run.record;
        });

        test(
          'then a routine\'s run and the words you saved in its page go in beside it.',
          () {
            expect(record.takesRuddrsOwn, isTrue);
          },
        );

        test(
          'then its next unit waits.',
          () {
            expect(record.rests(StillRuns.unheard), isFalse);
          },
        );

        test(
          'then a wake at its rest waits, and one of its coordinator\'s once it has nothing to start.',
          () {
            expect(record.rests(StillRuns.nothing), isFalse);
          },
        );
      },
    );
  });

  group('Given a Codex in its turn, its own tests started in it,', () {
    group('when that turn ends with them running, hc saying it rests,', () {
      late AgentRecord record;

      setUpAll(() {
        final run = inTurn(kind: AgentKind.codex)
          ..ask(const BackgroundRead('t1', running: {tests}));
        transcriptEnds(run);
        run.ask(const Reported('t1', AgentState.idle));
        record = run.record;
      });

      test(
        'then its next unit goes in, as their end begins no turn of its (S368).',
        () {
          expect(record.rests(StillRuns.unheard), isTrue);
        },
      );

      test(
        'then a wake at its rest waits for them, and one of its coordinator\'s once it has nothing to start.',
        () {
          expect(record.rests(StillRuns.nothing), isFalse);
        },
      );
    });
  });

  test(
    'Given a Codex at rest beside the `npm run dev` it left running, hc calling it at work still, '
    'when its next turn begins, '
    'then a routine\'s run and the words you saved in its page wait.',
    () {
      final run = inTurn(kind: AgentKind.codex)
        ..ask(const BackgroundRead('t1', running: {server}));
      transcriptEnds(run);

      run
        ..pass(const Duration(seconds: 1))
        ..askAll([
          TurnBegan('t1', at: run.now),
          Typed('t1', at: run.now),
        ]);

      expect(run.record.takesRuddrsOwn, isFalse);
    },
  );

  test(
    'Given a Claude in its turn, '
    'when a usage limit ends that turn short, hc saying it rests, '
    'then a routine\'s run and the words you saved in its page wait.',
    () {
      final run = AgentRun.interruptedOn(
        't1',
        Interruption(
          cause: InterruptionCause.usageLimit,
          since: machineEpoch,
          lastAt: machineEpoch,
          attempt: 0,
        ),
      );

      expect(run.record.takesRuddrsOwn, isFalse);
    },
  );

  test(
    'Given a Claude at rest with `npm run dev` left running, '
    'when you pause it, '
    'then a routine\'s run and the words you saved in its page wait.',
    () {
      final run = AgentRun.pausedFrom('t1', leftRunning: 'npm run dev');

      expect(run.record.takesRuddrsOwn, isFalse);
    },
  );
}
