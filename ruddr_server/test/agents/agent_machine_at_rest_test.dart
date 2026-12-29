import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentState, AgentStop;
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// An agent at rest has nothing to come back to (S783; startup.md, The
/// agents after a restart; shell.md, A handbrake, not a button): Resume all,
/// or a restart that found it so, lets go of it with no process, and work
/// that comes for it, or you, starts it. The chats' own cases are
/// resume_at_rest_test's.
void main() {
  /// Every launch [run] asked of hc, in order (mechanics only).
  List<LaunchKind> launchesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect is Launch) effect.kind,
  ];

  /// How [run] stands, and how many times it launched (mechanics only).
  (String, int) standsAs(AgentRun run) => (
    switch (run.record.stand) {
      Paused() when run.record.asleep => 'at rest, no process',
      Paused() when run.record.comingBack => 'coming back',
      Paused(:final cause) => 'paused by ${cause.name}',
      _ => run.phase.name,
    },
    launchesOf(run).length,
  );

  /// One on "t1" that hc lost with this PC, its transcript read to end as
  /// [atRest] says (mechanics only).
  void lostWithPc(AgentRun run, {required bool atRest}) => run
    ..restart([])
    ..ask(TranscriptsRead(lost: 't1', atRest: atRest, forLoss: true));

  group('Given a chat at rest that Pause all paused,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
        ..allPaused = true;
    });

    test(
      'when Resume all lets go of it, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..allPaused = false
          ..ask(const LetGo());

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when the server restarts and Resume all lets go of it, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..restart([])
          ..allPaused = false
          ..ask(const LetGo());

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when another agent\'s message comes for it and Resume all lets go of it, '
      'then it\'s to come back.',
      () {
        run
          ..ask(const TheirMessage())
          ..allPaused = false
          ..ask(const LetGo());

        expect(standsAs(run), ('coming back', 1));
      },
    );

    test(
      'when a unit waits for it and Resume all lets go of it, '
      'then it\'s to come back.',
      () {
        run
          ..workWaits = true
          ..allPaused = false
          ..ask(const LetGo());

        expect(standsAs(run), ('coming back', 1));
      },
    );
  });

  test(
    'Given a chat at rest with no process, '
    'when you resume it, its terminal not up yet, '
    'then its row reads at rest and resuming.',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
        ..ask(const LetGo())
        ..ask(const Resume());

      final AgentColumns(:asleep, :resuming) = AgentMachine.rowOf(run.record);

      expect((asleep, resuming), (true, true));
    },
  );

  test(
    'Given a chat at rest that Resume all let go of as its terminal was ending for Pause all, '
    'when you pull Pause all again and that terminal ends, '
    'then Pause all holds it.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Pause(why: PauseCause.pauseAll));
      run
        ..ask(PauseCompacts(run.attempt, compacts: false))
        ..ask(const Resume(why: ResumeCause.all))
        ..ask(const Pause(why: PauseCause.pauseAll))
        ..ask(const ProcessEnded('t1'));

      expect(
        (standsAs(run), AgentMachine.rowOf(run.record).inPauseAll),
        (('paused by pauseAll', 1), true),
      );
    },
  );

  group('Given a chat with `sleep 600` left running that Pause all paused,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom(
        't1',
        why: PauseCause.pauseAll,
        leftRunning: 'sleep 600',
      );
    });

    test(
      'when its transcript shows it running to the end, and Resume all lets go of it, '
      'then it\'s to come back.',
      () {
        run
          ..ask(const TranscriptsRead(lost: 't1', atRest: true, forLoss: true))
          ..ask(const LetGo());

        expect(standsAs(run), ('coming back', 1));
      },
    );

    test(
      'when Resume all lets go of it, and its transcript then shows that the command had ended, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..ask(const LetGo())
          ..ask(
            const TranscriptsRead(
              lost: 't1',
              atRest: true,
              left: (running: {}, wakes: {}, crons: {}),
              forLoss: true,
            ),
          );

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );
  });

  group('Given a chat at work whose terminal Pause all ends in its turn,', () {
    late AgentRun run;

    /// Its transcript, read once its terminal has gone, ends at rest, its turn
    /// ended [byItself], by a line past those told so far, or by an
    /// interrupt's (mechanics only).
    void readsAtRest({required bool byItself}) => run.ask(
      TranscriptsRead(
        lost: 't1',
        atRest: true,
        endedIn: byItself
            ? const TranscriptPlace(AgentRun.transcript, 8000)
            : null,
        forLoss: true,
      ),
    );

    setUp(() {
      run = atWorkOn('t1');
      run
        ..ask(
          Pause(
            why: PauseCause.pauseAll,
            by: run.now.add(const Duration(minutes: 1)),
          ),
        )
        ..ask(PauseStepOver(run.attempt));
    });

    test(
      'when that turn ends by itself before its terminal has gone, and Resume all lets go of it, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..pass(const Duration(seconds: 1))
          ..ask(TurnEnded('t1', at: run.now, byItself: true))
          ..ask(const ProcessEnded('t1', killed: true))
          ..ask(const LetGo());

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when its transcript shows, its terminal gone, that the turn had ended by itself, and Resume all lets go of it, '
      'then it\'s at rest with no process, not started.',
      () {
        run.ask(const ProcessEnded('t1', killed: true));
        readsAtRest(byItself: true);
        run.ask(const LetGo());

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when Resume all lets go of it, and its transcript then shows that the turn had ended by itself, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..ask(const ProcessEnded('t1', killed: true))
          ..ask(const LetGo());
        readsAtRest(byItself: true);

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when Resume all is pulled as its terminal ends, and its transcript then shows that the turn had ended by itself, '
      'then it\'s at rest with no process, not started.',
      () {
        run
          ..ask(const Resume(why: ResumeCause.all))
          ..ask(const ProcessEnded('t1', killed: true));
        readsAtRest(byItself: true);

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when Resume all is pulled as its terminal ends, and its transcript then shows the turn open, '
      'then it\'s to come back.',
      () {
        run.ask(const Resume(why: ResumeCause.all));
        endsInTurn(run, 't1');

        expect(standsAs(run), ('coming back', 1));
      },
    );

    test(
      'when an interrupt\'s line ends that turn, and Resume all lets go of it, '
      'then it\'s to come back.',
      () {
        run.ask(const ProcessEnded('t1', killed: true));
        readsAtRest(byItself: false);
        run.ask(const LetGo());

        expect(standsAs(run), ('coming back', 1));
      },
    );
  });

  test(
    'Given a chat resumed after a turn that ended by itself, its `/compact` typed by you running since, '
    'when Pause all\'s minute ends its terminal, its transcript shows that turn\'s end alone, and Resume all lets go of it, '
    'then it\'s to come back.',
    () {
      final run = AgentRun.pausedFrom('t1')..ask(const Resume());
      run
        ..askAll([
          Launched(
            run.attempt,
            't2',
            resumedAt: (path: AgentRun.transcript, offset: 8000),
          ),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ])
        ..ask(const CompactNow())
        ..ask(const LaneAnswered('t2'))
        ..ask(const Reported('t2', AgentState.working));

      final by = run.now.add(const Duration(minutes: 1));
      run
        ..ask(Pause(why: PauseCause.pauseAll, by: by))
        ..pass(const Duration(minutes: 1))
        ..askAll([
          PauseDue(by),
          const ProcessEnded('t2', killed: true),
          const TranscriptsRead(
            lost: 't2',
            atRest: true,
            endedIn: TranscriptPlace(AgentRun.transcript, 7000),
            forLoss: true,
          ),
          const LetGo(),
        ]);

      expect(standsAs(run), ('coming back', 2));
    },
  );

  test(
    'Given a chat at rest that you paused by itself, '
    'when Resume all is pulled, '
    'then it stays paused by you.',
    () {
      final run = AgentRun.pausedFrom('t1');

      run.ask(const LetGo());

      expect(standsAs(run), ('paused by you', 1));
    },
  );

  group('Given a chat at rest with no process, as Resume all left it,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
        ..ask(const LetGo());
    });

    test(
      'when the server restarts, '
      'then it\'s at rest with no process still.',
      () {
        run.restart([]);

        expect(standsAs(run), ('at rest, no process', 1));
      },
    );

    test(
      'when work comes for it, '
      'then it starts.',
      () {
        run.ask(const Resume(why: ResumeCause.work));

        expect(standsAs(run), ('moving', 2));
      },
    );

    test(
      'when work comes for it and its program ends at once with code 1, '
      'then its row reads stopped, not at rest.',
      () {
        run.ask(const Resume(why: ResumeCause.work));
        run.askAll([
          Launched(run.attempt, 't2'),
          const ProcessEnded('t2', exitCode: 1),
        ]);

        expect(
          (
            AgentMachine.stopOf(run.record),
            AgentMachine.rowOf(run.record).asleep,
          ),
          (AgentStop.exited, false),
        );
      },
    );

    test(
      'when a unit wakes it, '
      'then it starts.',
      () {
        run.ask(const Resume(why: ResumeCause.unit));

        expect(standsAs(run), ('moving', 2));
      },
    );

    test(
      'when another agent\'s message comes for it, '
      'then it starts.',
      () {
        run.ask(const TheirMessage());

        expect(standsAs(run), ('moving', 2));
      },
    );

    test(
      'when you resume it, '
      'then it starts.',
      () {
        run.ask(const Resume());

        expect(standsAs(run), ('moving', 2));
      },
    );

    test(
      'when you pause it, '
      'then it\'s paused by you.',
      () {
        run.ask(const Pause());

        expect(standsAs(run), ('paused by you', 1));
      },
    );
  });

  group(
    'Given a chat at rest with no process, and Pause all pulled again,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
          ..ask(const LetGo())
          ..allPaused = true;
      });

      test(
        'when work comes for it, '
        'then Pause all holds it, not started.',
        () {
          run.ask(const Resume(why: ResumeCause.work));

          expect(standsAs(run), ('paused by pauseAll', 1));
        },
      );

      test(
        'when a unit wakes it, '
        'then Pause all holds it, not started.',
        () {
          run.ask(const Resume(why: ResumeCause.unit));

          expect(standsAs(run), ('paused by pauseAll', 1));
        },
      );

      test(
        'when another agent\'s message comes for it, and Resume all lets go of it, '
        'then it\'s to come back.',
        () {
          run
            ..ask(const TheirMessage())
            ..allPaused = false
            ..ask(const LetGo());

          expect(standsAs(run), ('coming back', 1));
        },
      );
    },
  );

  test(
    'Given a chat at rest, '
    'when this PC restarts, '
    'then it\'s at rest with no process, not started.',
    () {
      final run = AgentRun.restingOn('t1');

      lostWithPc(run, atRest: true);

      expect(standsAs(run), ('at rest, no process', 1));
    },
  );

  test(
    'Given a chat waiting on your Allow?, '
    'when this PC restarts, '
    'then it\'s paused, not at rest.',
    () {
      final run = AgentRun.blockedOn('t1');

      lostWithPc(run, atRest: true);

      expect(standsAs(run), ('paused by server', 1));
    },
  );

  test(
    'Given a chat at rest as Pause all is pulled and this PC restarts, '
    'when Resume all lets go of it before its transcript is read, '
    'then it\'s at rest with no process once that is read.',
    () {
      final run = AgentRun.restingOn('t1')
        ..allPaused = true
        ..ask(const Pause(why: PauseCause.pauseAll))
        ..restart([]);

      run
        ..allPaused = false
        ..ask(const LetGo())
        ..ask(const TranscriptsRead(lost: 't1', atRest: true, forLoss: true));

      expect(standsAs(run), ('at rest, no process', 1));
    },
  );
}
