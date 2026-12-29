import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart' show AgentStop;
import 'package:test/test.dart';

import 'support/agent_run.dart';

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
