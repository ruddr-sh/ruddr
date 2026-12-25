import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Where a pause stops an agent at work (S699; handbrake/p1 A; SPEC §21): at
/// the end of the step it's on, a command it runs or a message it writes,
/// and a minute after its pull at the latest, whatever it's still at; and
/// what its resume tells it, to go on from there. hc, its transcript and its
/// step's end are told as the service tells them.
void main() {
  const minute = Duration(minutes: 1);

  /// Whether [run]'s pause ended [terminal] (mechanics only).
  bool ends(AgentRun run, String terminal) =>
      run.effects.contains(EndTerminal(terminal));

  /// What [run] typed into [terminal], in order (mechanics only).
  List<Typing> typingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        :final what,
        terminal: final into,
      ) when into == terminal)
        what,
  ];

  /// A Claude in a turn its transcript began, on [terminal], hc saying it
  /// works (mechanics only).
  AgentRun atWorkOn(String terminal, {AgentKind kind = AgentKind.claude}) {
    final run = AgentRun.restingOn(terminal, kind: kind);
    return run..askAll([
      TurnBegan(terminal, at: run.now),
      Typed(terminal, at: run.now),
      Reported(terminal, AgentState.working),
    ]);
  }

  /// [run]'s [terminal] gone at its pause's end, its transcript, read once
  /// more, ending in a turn still open, with [calls] running in it
  /// (mechanics only).
  void endsInTurn(
    AgentRun run,
    String terminal, {
    Set<String> calls = const {},
  }) => run.askAll([
    ProcessEnded(terminal, killed: true),
    TranscriptsRead(lost: terminal, atRest: false, calls: calls, forLoss: true),
  ]);

  /// [run] resumed by you on [terminal], up and at rest there (mechanics
  /// only).
  void resumesOn(AgentRun run, String terminal) {
    run
      ..ask(const Resume())
      ..askAll([
        Launched(run.attempt, terminal),
        SessionKnown(terminal),
        Reported(terminal, AgentState.idle),
      ]);
  }

  group('Given a Claude running a command in its turn on "t1",', () {
    late AgentRun run;

    setUp(() => run = atWorkOn('t1'));

    test(
      'when you pause it, a minute at most, '
      'then its step\'s end is asked for, its terminal up meanwhile.',
      () {
        run.ask(Pause(by: run.now.add(minute)));

        expect(
          [run.effects.contains(CheckPauseStep(run.attempt)), ends(run, 't1')],
          [true, false],
        );
      },
    );

    test(
      'when you pause it, a minute at most, and that command\'s result is in, '
      'then its terminal is ended, before its next step, with no `/compact` first.',
      () {
        run
          ..ask(Pause(by: run.now.add(minute)))
          ..ask(PauseStepOver(run.attempt));

        expect(
          [ends(run, 't1'), typingsOf(run, 't1')],
          [true, isEmpty],
        );
      },
    );

    test(
      'when you pause it, a minute at most, and 59 seconds pass, '
      'then its terminal is up still.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..pass(const Duration(seconds: 59))
          ..ask(const TeamMoved());

        expect(ends(run, 't1'), false);
      },
    );

    test(
      'when you pause it, a minute at most, and that minute is over, '
      'then its terminal is ended, the command with it.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(PauseDue(by));

        expect(ends(run, 't1'), true);
      },
    );

    test(
      'when Pause now takes it, a minute at most, '
      'then its turn is interrupted, its step\'s end not asked for.',
      () {
        run.ask(Pause(now: true, by: run.now.add(minute)));

        expect(
          [
            run.effects.contains(const Interrupt('t1')),
            run.effects.whereType<CheckPauseStep>().isEmpty,
          ],
          [true, true],
        );
      },
    );

    test(
      'when you pause it, a minute at most, Pause now joins in, and the step it was on is over, '
      'then its terminal stays up until its interrupted turn is over.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(Pause(now: true, by: by))
          ..ask(PauseStepOver(run.attempt));

        expect(ends(run, 't1'), false);
      },
    );

    test(
      'when a rename pauses it, which waits for its turn\'s end, '
      'then its step\'s end isn\'t asked for.',
      () {
        run.ask(const Pause(why: PauseCause.rename));

        expect(run.effects.whereType<CheckPauseStep>(), isEmpty);
      },
    );

    test(
      'when its pause cuts it in `sleep 600`, and you resume it on "t2", '
      'then one line goes in there, telling it it was paused in its turn, that command with it.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(PauseDue(by));
        endsInTurn(run, 't1', calls: {'2026-11-21T09:00:00.000Z sleep 600'});
        resumesOn(run, 't2');

        final owed = run.record.liveTerminal?.owesLine;
        expect(
          [typingsOf(run, 't2'), owed?.paused, owed?.turn, owed?.commands],
          [
            [Typing.resumeNote],
            true,
            true,
            {'2026-11-21T09:00:00.000Z sleep 600'},
          ],
        );
      },
    );
  });

  group('Given a Claude running a command, its turn\'s row open,', () {
    late AgentRun run;

    setUp(() => run = atWorkOn('t1'));

    test(
      'when its pause cuts that turn, its terminal ending still, '
      'then its row keeps its turn open until it has stopped.',
      () {
        run
          ..ask(Pause(by: run.now.add(minute)))
          ..ask(PauseStepOver(run.attempt));

        expect(run.record.turnOpen, true);
      },
    );
  });

  group(
    'Given a Claude on "t1" whose rename\'s pause waits for its turn\'s end,',
    () {
      late AgentRun run;

      setUp(
        () => run = atWorkOn('t1')..ask(const Pause(why: PauseCause.rename)),
      );

      test(
        'when Pause all is pulled, a minute at most, and that minute is over, '
        'then its terminal is ended.',
        () {
          final by = run.now.add(minute);
          run
            ..ask(Pause(why: PauseCause.pauseAll, by: by))
            ..ask(PauseDue(by));

          expect(ends(run, 't1'), true);
        },
      );
    },
  );

  group('Given a Claude at rest on "t1",', () {
    late AgentRun run;

    setUp(() => run = AgentRun.restingOn('t1'));

    test(
      'when you pause it, a minute at most, '
      'then its compaction is checked at once, no step\'s end asked for.',
      () {
        run.ask(Pause(by: run.now.add(minute)));

        expect(
          [
            run.effects.contains(CheckPauseCompaction(run.attempt)),
            run.effects.whereType<CheckPauseStep>().isEmpty,
          ],
          [true, true],
        );
      },
    );
  });

  group('Given a Claude at rest on "t1", its `/compact` in for you,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..hadTurn = true
        ..ask(const CompactNow());
      run.askAll([
        Handed('t1', ask: run.lastAsk, at: run.now),
        Typed('t1', ask: run.lastAsk),
        LaneAnswered('t1', ask: run.lastAsk),
        const Reported('t1', AgentState.working),
      ]);
    });

    test(
      'when Pause all is pulled, a minute at most, and it compacts still at that minute, '
      'then its terminal is ended.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(why: PauseCause.pauseAll, by: by))
          ..ask(PauseDue(by));

        expect(ends(run, 't1'), true);
      },
    );

    test(
      'when Pause all\'s minute cuts it, and you resume it on "t2", '
      'then nothing goes in there: it had no turn to go on with.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(why: PauseCause.pauseAll, by: by))
          ..ask(PauseDue(by))
          ..ask(const ProcessEnded('t1', killed: true));
        resumesOn(run, 't2');

        expect(typingsOf(run, 't2'), isEmpty);
      },
    );
  });

  group(
    'Given a Claude whose hc says it\'s done, its last message not in its transcript yet,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const Reported('t1', AgentState.done));
      });

      test(
        'when you pause it, a minute at most, and it\'s on no step, '
        'then its terminal stays up until that message is in.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), false);
        },
      );

      test(
        'when you pause it, a minute at most, and that message ends its turn, '
        'then its terminal is ended at its check\'s answer.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt))
            ..pass(const Duration(seconds: 1))
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(ends(run, 't1'), true);
        },
      );
    },
  );

  group(
    'Given a Claude running a command on "t1", another agent\'s message waiting in its queue,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const TheirMessage());
        run.askAll([
          Sending('t1', ask: run.lastAsk, form: 'Mail.'),
          LaneAnswered('t1', ask: run.lastAsk),
          Took('t1', form: 'Mail.', at: run.now, queued: true, line: 'q'),
          const Queued('t1', queued: true),
        ]);
      });

      test(
        'when you pause it, a minute at most, and that command\'s result is in, '
        'then its terminal is ended: its queue goes along, held for its resume.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), true);
        },
      );
    },
  );

  group(
    'Given a Claude whose message of yours is on its way into its turn on "t1",',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const YourMessage());
      });

      test(
        'when you pause it, a minute at most, and the step it was on is over, '
        'then its terminal stays up until its transcript shows your message.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), false);
        },
      );
    },
  );

  group(
    'Given a Claude whose turn failed on its limit on "t1", its reset to come,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.usageLimit, machineEpoch),
        );
      });

      test(
        'when you pause it, a minute at most, and resume it on "t2", '
        'then one line goes in there, for the turn its limit cut short.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseCompacts(run.attempt, compacts: false))
            ..ask(const ProcessEnded('t1', killed: true));
          resumesOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.resumeNote]);
        },
      );
    },
  );

  group(
    'Given a Claude running a command on "t1", in the turn your message began,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1');
        run.askAll([
          TurnBegan('t1', at: run.now, yours: true),
          Typed('t1', at: run.now),
          const Reported('t1', AgentState.working),
        ]);
      });

      test(
        'when you pause it, a minute at most, and that command\'s result is in, '
        'then its terminal is ended there, not at that turn\'s end.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), true);
        },
      );

      test(
        'when you pause it, a minute at most, its turn ends and another message of yours begins the next, '
        'then its terminal stays up for it.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..pass(const Duration(seconds: 1))
            ..askAll([
              TurnEnded('t1', at: run.now),
              TurnBegan('t1', at: run.now, yours: true),
            ])
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), false);
        },
      );
    },
  );

  group(
    'Given a coordinator running a command on "t1", a member of its team at work too,',
    () {
      late AgentRun run;

      setUp(() => run = atWorkOn('t1')..membersPausing = true);

      test(
        'when you pause it with its team, a minute at most, and its command\'s result is in, '
        'then its terminal is ended, its member still at its step.',
        () {
          run
            ..ask(Pause(by: run.now.add(minute)))
            ..ask(PauseStepOver(run.attempt));

          expect(ends(run, 't1'), true);
        },
      );

      test(
        'when the weekly pause takes it with its team, and its turn ends, '
        'then its terminal waits for its members.',
        () {
          run
            ..ask(const Pause(why: PauseCause.weekly))
            ..pass(const Duration(seconds: 1))
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(ends(run, 't1'), false);
        },
      );
    },
  );

  group(
    'Given a Claude running a command on "t1", pausing for Pause all within a minute,',
    () {
      late AgentRun run;
      late DateTime by;

      setUp(() {
        run = atWorkOn('t1');
        by = run.now.add(minute);
        run.ask(Pause(why: PauseCause.pauseAll, by: by));
      });

      test(
        'when the server restarts with "t1" still running, 20 seconds in, '
        'then its step\'s end is asked for again, its terminal up.',
        () {
          run
            ..effects.clear()
            ..pass(const Duration(seconds: 20))
            ..restart([
              HcTerminal(
                't1',
                attempt: 1,
                createdAt: machineEpoch,
                status: AgentState.working,
              ),
            ]);

          expect(
            [
              run.effects.contains(CheckPauseStep(run.attempt)),
              ends(run, 't1'),
            ],
            [true, false],
          );
        },
      );

      test(
        'when the server comes back past that minute, "t1" still running, '
        'then its terminal is ended at once.',
        () {
          run
            ..effects.clear()
            ..pass(const Duration(minutes: 3))
            ..restart([
              HcTerminal(
                't1',
                attempt: 1,
                createdAt: machineEpoch,
                status: AgentState.working,
              ),
            ]);

          expect(ends(run, 't1'), true);
        },
      );
    },
  );

  group('Given a Claude Pause all paused from "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
        ..allPaused = false;
    });

    test(
      'when Resume all lets go of it, its resume not begun, '
      'then its row says it resumes, held no longer.',
      () {
        run.ask(const LetGo());

        final row = AgentMachine.rowOf(run.record);
        expect([row.resuming, row.inPauseAll], [true, false]);
      },
    );

    test(
      'when Resume all lets go of it, and it can\'t come back, '
      'then its row says it\'s paused, resuming no longer.',
      () {
        run
          ..ask(const LetGo())
          ..ask(const NotBack());

        final row = AgentMachine.rowOf(run.record);
        expect(
          [row.resuming, row.inPauseAll, row.pausedAt != null],
          [false, false, true],
        );
      },
    );
  });
}
