import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// What a pause lets in from its pull on, and what keeps its agent up (S685;
/// SPEC §21): what another agent or Ruddr sends waits until it's back, and
/// yours goes in; the turn it was pulled in is waited for, and one of yours,
/// never a command left running nor a turn that began since. hc and the
/// transcript are told as the service tells them.
void main() {
  const sleep = '2026-11-21T09:00:00.000Z sleep 300';

  /// What [run] typed into [terminal], in order (mechanics only).
  List<Typing> typingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        :final what,
        terminal: final into,
      ) when into == terminal)
        what,
  ];

  /// Whether [run]'s pause ended [terminal] (mechanics only).
  bool ends(AgentRun run, String terminal) =>
      run.effects.contains(EndTerminal(terminal));

  /// [run], its agent on [terminal] in a turn its transcript began, hc
  /// saying it works (mechanics only).
  AgentRun inTurn(AgentRun run, String terminal) {
    run
      ..askAll([
        TurnBegan(terminal, at: run.now),
        Typed(terminal, at: run.now),
        Reported(terminal, AgentState.working),
      ])
      ..pass(const Duration(minutes: 1));
    return run;
  }

  /// [run]'s turn on [terminal] over by its transcript, hc told nothing yet
  /// (mechanics only).
  void turnEnds(AgentRun run, String terminal) {
    run
      ..pass(const Duration(seconds: 1))
      ..ask(TurnEnded(terminal, at: run.now));
  }

  /// A command [run]'s agent left running on [terminal] reported back, its
  /// notice beginning a turn at once, hc saying it works (mechanics only).
  void noticeBeginsTurn(AgentRun run, String terminal) {
    run
      ..pass(const Duration(milliseconds: 5))
      ..askAll([
        TurnBegan(terminal, at: run.now),
        Typed(terminal, at: run.now),
        Reported(terminal, AgentState.working),
      ]);
  }

  /// [run]'s latest typing into [terminal], [words], gone in and waiting in
  /// Claude's own queue (mechanics only).
  void queues(AgentRun run, String terminal, String words) => run.askAll([
    Sending(terminal, ask: run.lastAsk, form: words),
    LaneAnswered(terminal, ask: run.lastAsk),
    Took(terminal, form: words, at: run.now, queued: true, line: 'q $words'),
    Queued(terminal, queued: true),
  ]);

  /// [words], which waited in Claude's queue on [terminal], begins [run]'s
  /// next turn, as a message of yours or not (mechanics only).
  void takenIntoTurn(
    AgentRun run,
    String terminal,
    String words, {
    required bool yours,
  }) {
    run
      ..pass(const Duration(milliseconds: 5))
      ..askAll([
        TurnBegan(terminal, at: run.now, yours: yours),
        Took(terminal, form: words, at: run.now, line: 't $words'),
        Queued(terminal, queued: false),
      ]);
  }

  group('Given a Claude in a turn on "t1", which you pause,', () {
    late AgentRun run;

    setUp(() {
      run = inTurn(AgentRun.restingOn('t1'), 't1')..ask(const Pause());
    });

    test(
      'when another agent\'s message comes, '
      'then it waits, nothing typed.',
      () {
        run.ask(const TheirMessage());

        expect([typingsOf(run, 't1'), run.record.held], [<Typing>[], 1]);
      },
    );

    test(
      'when another agent\'s message comes and its turn ends, '
      'then its terminal is ended at its check\'s answer, the message waiting still.',
      () {
        run.ask(const TheirMessage());
        turnEnds(run, 't1');
        run.ask(PauseCompacts(run.attempt, compacts: false));

        expect(
          [ends(run, 't1'), typingsOf(run, 't1'), run.record.held],
          [true, <Typing>[], 1],
        );
      },
    );

    test(
      'when another agent\'s two messages come, it pauses, and you resume it on "t2", '
      'then they go in there, one behind the other, none waiting any more.',
      () {
        run
          ..ask(const TheirMessage())
          ..ask(const TheirMessage());
        turnEnds(run, 't1');
        run
          ..ask(PauseCompacts(run.attempt, compacts: false))
          ..ask(const ProcessEnded('t1', killed: true))
          ..ask(const Resume())
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
            const Reported('t2', AgentState.idle),
          ]);
        final first = run.lastBatch;
        run
          ..ask(LaneAnswered('t2', ask: run.lastAsk))
          ..ask(HeldGone(first))
          ..ask(const Held(yours: false));

        expect(typingsOf(run, 't2'), [Typing.held, Typing.held]);
      },
    );

    test(
      'when your message comes, '
      'then it goes in at once.',
      () {
        run.ask(const YourMessage());

        expect(typingsOf(run, 't1'), [Typing.message]);
      },
    );

    test(
      'when your note on its decision goes in, and its turn ends before the note is taken, '
      'then its terminal stays up for it.',
      () {
        run.ask(const YourNote(goesIn: true));
        queues(run, 't1', 'Too small');
        turnEnds(run, 't1');

        expect(
          [typingsOf(run, 't1'), ends(run, 't1')],
          [
            [Typing.message],
            false,
          ],
        );
      },
    );

    test(
      'when your message comes behind another agent\'s, '
      'then yours goes in alone.',
      () {
        run
          ..ask(const TheirMessage())
          ..ask(const YourMessage());

        expect(
          [typingsOf(run, 't1'), run.record.held],
          [
            [Typing.message],
            1,
          ],
        );
      },
    );

    test(
      'when your message waits in its queue as its turn ends, and begins the next, '
      'then its terminal stays up.',
      () {
        run.ask(const YourMessage());
        queues(run, 't1', 'Go on');
        turnEnds(run, 't1');
        takenIntoTurn(run, 't1', 'Go on', yours: true);

        expect(
          [ends(run, 't1'), run.record.turnOpen],
          [false, true],
        );
      },
    );

    test(
      'when your message begins its next turn, and that one ends, '
      'then its terminal is ended at its check\'s answer.',
      () {
        run.ask(const YourMessage());
        queues(run, 't1', 'Go on');
        turnEnds(run, 't1');
        takenIntoTurn(run, 't1', 'Go on', yours: true);
        turnEnds(run, 't1');
        run.ask(PauseCompacts(run.attempt, compacts: false));

        expect(ends(run, 't1'), isTrue);
      },
    );

    test(
      'when words you typed in its own terminal begin its next turn as its terminal ends, '
      'then that turn is told as it\'s back.',
      () {
        turnEnds(run, 't1');
        run
          ..pass(const Duration(milliseconds: 5))
          ..ask(TurnBegan('t1', at: run.now, yours: true))
          ..ask(const ProcessEnded('t1', killed: true))
          ..ask(
            const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
          )
          ..ask(const Resume());
        run.ask(Launched(run.attempt, 't2'));

        expect(run.record.liveTerminal?.owesLine?.turn, isTrue);
      },
    );

    test(
      'when its turn ends as a command it ran reports back, its notice beginning the next, '
      'then its terminal is ended, that turn cut.',
      () {
        run.ask(const Queued('t1', queued: true));
        turnEnds(run, 't1');
        noticeBeginsTurn(run, 't1');
        run.ask(const Queued('t1', queued: false));

        expect(
          [ends(run, 't1'), typingsOf(run, 't1')],
          [true, <Typing>[]],
        );
      },
    );

    test(
      'when a command\'s notice begins a turn as its turn ends, '
      'then its row says no turn of it open: its step only goes forward.',
      () {
        run
          ..membersPausing = true
          ..ask(const Queued('t1', queued: true));
        turnEnds(run, 't1');
        final ended = run.record.turnOpen;
        noticeBeginsTurn(run, 't1');

        expect([ended, run.record.turnOpen], [false, false]);
      },
    );

    test(
      'when its pause cuts the turn a command\'s notice began, and you resume it on "t2", '
      'then one line goes in there, telling it its turn was cut.',
      () {
        run.ask(const Queued('t1', queued: true));
        turnEnds(run, 't1');
        noticeBeginsTurn(run, 't1');
        run
          ..ask(const Queued('t1', queued: false))
          ..ask(const ProcessEnded('t1', killed: true))
          ..ask(const Resume())
          ..askAll([
            Launched(run.attempt, 't2'),
            const SessionKnown('t2'),
            const Reported('t2', AgentState.idle),
          ]);

        expect(
          [typingsOf(run, 't2'), run.record.liveTerminal!.owesLine?.turn],
          [
            [Typing.resumeNote],
            true,
          ],
        );
      },
    );

    test(
      'when its computer\'s clock steps back five minutes and its turn ends, '
      'then its terminal is ended at its check\'s answer: that end\'s line comes after the pull, whatever its date (S674).',
      () {
        run.step(const Duration(minutes: -5));
        turnEnds(run, 't1');
        run.ask(PauseCompacts(run.attempt, compacts: false));

        expect(ends(run, 't1'), true);
      },
    );

    test(
      'when the server restarts with "t1" still running, and its turn ends, '
      'then its pause goes on, its terminal ended at its check\'s answer.',
      () {
        run.restart([
          HcTerminal(
            't1',
            attempt: 1,
            createdAt: machineEpoch,
            status: AgentState.working,
            named: true,
          ),
        ]);
        turnEnds(run, 't1');
        run.ask(PauseCompacts(run.attempt, compacts: false));

        expect(ends(run, 't1'), isTrue);
      },
    );
  });

  group(
    'Given a Claude in a turn on "t1", another agent\'s message "Mail." waiting in its queue, which you pause,',
    () {
      late AgentRun run;

      setUp(() {
        run = inTurn(AgentRun.restingOn('t1'), 't1')..ask(const TheirMessage());
        queues(run, 't1', 'Mail.');
        run
          ..pass(const Duration(seconds: 1))
          ..ask(const Pause());
      });

      test(
        'when its turn ends, "Mail." in its queue still, '
        'then its terminal stays up: ending it would lose the message.',
        () {
          turnEnds(run, 't1');

          expect(ends(run, 't1'), isFalse);
        },
      );

      test(
        'when its turn ends and "Mail." begins the next, '
        'then its terminal is ended, that turn cut.',
        () {
          turnEnds(run, 't1');
          takenIntoTurn(run, 't1', 'Mail.', yours: false);

          expect(ends(run, 't1'), isTrue);
        },
      );

      test(
        'when "Mail."\'s turn is cut, its transcript shows it had ended as its terminal did, and you resume it on "t2", '
        'then nothing goes in there: no turn of its was lost.',
        () {
          turnEnds(run, 't1');
          takenIntoTurn(run, 't1', 'Mail.', yours: false);
          run
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const Resume())
            ..askAll([
              Launched(run.attempt, 't2'),
              const SessionKnown('t2'),
              const Reported('t2', AgentState.idle),
            ]);

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude in a turn on "t1", over its threshold, Codex picked to take it over with your next message, which Pause all takes, compacting large contexts first,',
    () {
      late AgentRun run;

      setUp(() {
        run = inTurn(AgentRun.restingOn('t1'), 't1')
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
      });

      test(
        'when your message comes for Codex, and its turn ends, '
        'then its terminal is ended, the message waiting for Codex, neither it nor a `/compact` typed.',
        () {
          run.ask(const YourMessage(handsOver: true));
          turnEnds(run, 't1');
          run.ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1'), run.record.held],
            [true, <Typing>[], 1],
          );
        },
      );
    },
  );

  group(
    'Given a Claude whose turn on "t1" ended with `sleep 300` running, hc naming its shell,',
    () {
      late AgentRun run;

      setUp(() {
        run = inTurn(AgentRun.restingOn('t1'), 't1')
          ..ask(const BackgroundRead('t1', running: {sleep}));
        turnEnds(run, 't1');
        run
          ..ask(const Reported('t1', AgentState.working, shells: true))
          ..pass(const Duration(minutes: 1));
      });

      test(
        'when you pause it, '
        'then its terminal is ended, the command never waited for.',
        () {
          run.ask(const Pause());

          expect(ends(run, 't1'), isTrue);
        },
      );

      test(
        'when Pause all takes it, compacting large contexts first, over its threshold, '
        'then its `/compact` goes in at once, beside the command.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(typingsOf(run, 't1'), [Typing.compact]);
        },
      );

      test(
        'when Pause all takes it, compacting large contexts first, and the command reports back before its check answers, '
        'then its notice\'s turn is stopped for its `/compact`, its terminal up.',
        () {
          run.ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
          noticeBeginsTurn(run, 't1');
          run.ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [
              run.effects.whereType<CutTurn>().length,
              ends(run, 't1'),
              typingsOf(run, 't1'),
            ],
            [1, false, <Typing>[]],
          );
        },
      );

      test(
        'when Pause all takes it, compacting large contexts first, another agent\'s message coming before its check answers, '
        'then its terminal is ended, the message waiting.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true))
            ..ask(const TheirMessage())
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1'), run.record.held],
            [true, <Typing>[], 1],
          );
        },
      );

      test(
        'when Pause all takes it, compacting large contexts first, your message coming before its check answers, '
        'then it goes in, its terminal up for its turn.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true))
            ..ask(const YourMessage())
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(
            [typingsOf(run, 't1'), ends(run, 't1')],
            [
              [Typing.message],
              false,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Codex whose turn on "t1" ended with `sleep 300` running, hc calling it work still, its `/compact` in for a Pause all that compacts first,',
    () {
      late AgentRun run;

      setUp(() {
        run = inTurn(AgentRun.restingOn('t1', kind: AgentKind.codex), 't1')
          ..ask(const BackgroundRead('t1', running: {sleep}));
        turnEnds(run, 't1');
        run
          ..pass(const Duration(minutes: 1))
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true))
          ..ask(PauseCompacts(run.attempt, compacts: true))
          ..ask(Handed('t1', ask: run.lastAsk, at: run.now))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..pass(const Duration(seconds: 30));
      });

      test(
        'when its compaction\'s line comes, '
        'then its terminal stays up: the compaction\'s own turn isn\'t over.',
        () {
          run.ask(Compacted('t1', at: run.now));

          expect(
            [ends(run, 't1'), run.record.openPause?.compacted],
            [false, true],
          );
        },
      );

      test(
        'when its compaction\'s line comes, and its transcript ends the compaction\'s turn, '
        'then its terminal is ended, the command never waited for.',
        () {
          run.ask(Compacted('t1', at: run.now));
          turnEnds(run, 't1');

          expect(ends(run, 't1'), isTrue);
        },
      );
    },
  );

  test(
    'Given a Claude whose turn on "t1" ended, hc naming a shell of it that its transcript\'s read hasn\'t told, '
    'when you pause it and its check answers, '
    'then its terminal is ended, the shell never waited for.',
    () {
      final run = inTurn(AgentRun.restingOn('t1'), 't1');
      turnEnds(run, 't1');
      run
        ..ask(const Reported('t1', AgentState.working, shells: true))
        ..pass(const Duration(minutes: 1))
        ..ask(const Pause())
        ..ask(PauseCompacts(run.attempt, compacts: false));

      expect(ends(run, 't1'), isTrue);
    },
  );

  test(
    'Given a Claude whose newest turn on "t1" is over by its transcript, hc saying it works again before that turn\'s line is read, '
    'when you pause it, '
    'then its terminal stays up: a turn is under way.',
    () {
      final run = inTurn(AgentRun.restingOn('t1'), 't1');
      turnEnds(run, 't1');
      run
        ..ask(const Reported('t1', AgentState.idle))
        ..pass(const Duration(minutes: 1))
        ..askAll([
          const Reported('t1', AgentState.working),
          // Its transcript's end, read again as its tail opens anew.
          TurnEnded('t1', at: run.now),
        ])
        ..pass(const Duration(seconds: 1))
        ..ask(const Pause());

      expect(
        [ends(run, 't1'), run.record.openPause?.step],
        [false, PauseStep.turnEnd],
      );
    },
  );

  test(
    'Given a Claude in the turn your message began on "t1", hc saying it rests with that turn\'s end never written, '
    'when you pause it and its check answers, '
    'then its terminal is ended.',
    () {
      final run = AgentRun.restingOn('t1');
      run
        ..askAll([
          TurnBegan('t1', at: run.now, yours: true),
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ])
        ..pass(const Duration(minutes: 1))
        ..ask(const Pause())
        ..ask(PauseCompacts(run.attempt, compacts: false));

      expect(ends(run, 't1'), isTrue);
    },
  );

  test(
    'Given a Codex whose turn on "t1" ended with `sleep 300` running, hc calling it work still, '
    'when you pause it and its check answers, '
    'then its terminal is ended, the command never waited for.',
    () {
      final run = inTurn(
        AgentRun.restingOn('t1', kind: AgentKind.codex),
        't1',
      )..ask(const BackgroundRead('t1', running: {sleep}));
      turnEnds(run, 't1');

      run
        ..pass(const Duration(minutes: 1))
        ..ask(const Pause())
        ..ask(PauseCompacts(run.attempt, compacts: false));

      expect(ends(run, 't1'), isTrue);
    },
  );

  group(
    'Given a Claude at rest on "t1" with `sleep 300` left running, over its threshold, paused by a Pause all that compacts first, its `/compact` in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', leftRunning: 'sleep 300')
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
        run
          ..ask(PauseCompacts(run.attempt, compacts: true))
          ..ask(Handed('t1', ask: run.lastAsk, at: run.now))
          ..ask(LaneAnswered('t1', ask: run.lastAsk))
          ..ask(const Reported('t1', AgentState.working))
          ..pass(const Duration(seconds: 30));
      });

      test(
        'when another agent\'s message comes and it compacts, '
        'then its terminal is ended, the message waiting.',
        () {
          run
            ..ask(const TheirMessage())
            ..ask(Compacted('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.idle));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1'), run.record.held],
            [
              true,
              [Typing.compact],
              1,
            ],
          );
        },
      );

      test(
        'when its compaction\'s line comes, hc saying it works still, '
        'then its terminal stays up: its summary is written after that line.',
        () {
          run.ask(Compacted('t1', at: run.now));

          expect(
            [ends(run, 't1'), run.record.openPause?.compacted],
            [false, true],
          );
        },
      );

      test(
        'when a command\'s notice begins a turn as it compacts, '
        'then its terminal is ended, that turn cut.',
        () {
          run
            ..ask(const Queued('t1', queued: true))
            ..ask(Compacted('t1', at: run.now));
          noticeBeginsTurn(run, 't1');
          run.ask(const Queued('t1', queued: false));

          expect(ends(run, 't1'), isTrue);
        },
      );
    },
  );

  group(
    'Given a coordinator at rest on "t1", which you pause, a member of its team still in its turn,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..membersPausing = true
          ..ask(const Pause());
      });

      test(
        'when a command\'s notice begins a turn of it, and its member has paused, '
        'then its terminal is ended, that turn cut.',
        () {
          noticeBeginsTurn(run, 't1');
          run
            ..membersPausing = false
            ..ask(const TeamMoved());

          expect(ends(run, 't1'), isTrue);
        },
      );

      test(
        'when that member\'s message comes, and the member has paused, '
        'then it waits, the coordinator\'s terminal ended at its check\'s answer.',
        () {
          run
            ..ask(const TheirMessage())
            ..membersPausing = false
            ..ask(const TeamMoved())
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1'), run.record.held],
            [true, <Typing>[], 1],
          );
        },
      );
    },
  );

  test(
    'Given a member in a turn on "t1", which its coordinator\'s pause takes, '
    'when another agent\'s message comes, '
    'then it waits, nothing typed.',
    () {
      final run = inTurn(AgentRun.restingOn('t1'), 't1')
        ..teamPausing = true
        ..ask(const Pause(why: PauseCause.team));

      run.ask(const TheirMessage());

      expect([typingsOf(run, 't1'), run.record.held], [<Typing>[], 1]);
    },
  );

  group('Given an agent you paused from "t1", and Pause all pulled since,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1')..allPaused = true;
    });

    test(
      'when another agent\'s message comes, '
      'then it waits, the agent paused still.',
      () {
        run.ask(const TheirMessage());

        expect(
          [run.record.stand, run.record.held],
          [const Paused(PauseCause.you), 1],
        );
      },
    );

    test(
      'when a unit waits for it, '
      'then it stays paused.',
      () {
        run.ask(const Resume(why: ResumeCause.unit));

        expect(run.record.stand, const Paused(PauseCause.you));
      },
    );

    test(
      'when you resume another chat on its own, and another agent\'s message comes, '
      'then it resumes for it, as ever.',
      () {
        run
          ..allPaused = false
          ..ask(const TheirMessage());

        expect(run.record.stand, isA<Moving>());
      },
    );

    test(
      'when your message comes, '
      'then it resumes for it, as ever.',
      () {
        run.ask(const YourMessage());

        expect(run.record.stand, isA<Moving>());
      },
    );
  });

  group(
    'Given a session you brought in, its agent on "t1" yet to load it (S693),',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.broughtIn(ComingIn.loading)
          ..ask(const Launched(1, 't1'));
      });

      test(
        'when your message comes, you pause it, and it loads the session, '
        'then your message goes in.',
        () {
          run
            ..ask(const YourMessage())
            ..ask(const Pause())
            ..ask(const Reported('t1', AgentState.idle));

          expect(typingsOf(run, 't1'), [Typing.held]);
        },
      );

      test(
        'when another agent\'s message comes, you pause it, and it loads the session, '
        'then the message waits, nothing typed.',
        () {
          run
            ..ask(const TheirMessage())
            ..ask(const Pause())
            ..ask(const Reported('t1', AgentState.idle));

          expect([typingsOf(run, 't1'), run.record.held], [<Typing>[], 1]);
        },
      );

      test(
        'when your message comes, you pause it, and it hasn\'t loaded the session within a pause\'s wait for one, its terminal ending, '
        'then it\'s paused by you, the message waiting for its resume.',
        () {
          run
            ..ask(const YourMessage())
            ..ask(const Pause());
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [ends(run, 't1'), run.record.stand, run.record.held],
            [true, const Paused(PauseCause.you), 1],
          );
        },
      );

      test(
        'when it asks something of its own first, and you pause it, '
        'then its terminal is ended at once.',
        () {
          run
            ..ask(const Reported('t1', AgentState.blocked, ownBlock: true))
            ..ask(const Pause());

          expect(ends(run, 't1'), isTrue);
        },
      );

      test(
        'when hc tells nothing of it for as long as a start is given, and you pause it, '
        'then its terminal is ended at once.',
        () {
          run
            ..ask(const NoStatus(1))
            ..ask(const Pause());

          expect(ends(run, 't1'), isTrue);
        },
      );

      test(
        'when hc tells nothing of it for as long as a start is given, you pause it, its terminal ends, and you resume it on "t2", which loads the session, '
        'then it rests there.',
        () {
          run
            ..ask(const NoStatus(1))
            ..ask(const Pause())
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume());
          run
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const Reported('t2', AgentState.idle));

          expect(run.phase, AgentPhase.resting);
        },
      );
    },
  );

  test(
    'Given a Claude resting on "t1", two messages of yours held for it and not gone in, which you pause, '
    'when they are counted anew, one of them waiting for a member since, '
    'then its terminal stays up, and the other goes in.',
    () {
      final run = AgentRun.restingOn('t1');
      run
        ..ask(const Held())
        ..ask(NotTyped('t1', ask: run.lastAsk))
        ..ask(const Held())
        ..ask(NotTyped('t1', ask: run.lastAsk))
        ..ask(const Pause());
      final typed = typingsOf(run, 't1').length;

      run.ask(
        HeldAnew(
          gone: [
            for (final it in run.record.batches)
              if (it.open) it.id,
          ],
          yours: const [false, true],
        ),
      );

      expect(
        [ends(run, 't1'), typingsOf(run, 't1').skip(typed)],
        [
          false,
          [Typing.held],
        ],
      );
    },
  );

  test(
    'Given an agent resting on "t1" that the weekly pause takes, '
    'when another agent\'s message comes before its check answers, '
    'then it goes in, its terminal up: nobody pulled that pause.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Pause(why: PauseCause.weekly));

      run
        ..ask(const TheirMessage())
        ..ask(PauseCompacts(run.attempt, compacts: false));

      expect(
        [typingsOf(run, 't1'), ends(run, 't1')],
        [
          [Typing.held],
          false,
        ],
      );
    },
  );

  test(
    'Given an agent at work on "t1" that you pause, '
    'when what was in its queue is typed back into it after a pull, '
    'then it goes in, though what comes from others waits by now (S857).',
    () {
      final run = AgentRun.workingOn('t1')..ask(const Pause());

      run.ask(const YourNote(goesIn: true, back: true, yours: false));

      expect(typingsOf(run, 't1'), [Typing.message]);
    },
  );

  test(
    'Given an agent resting on "t1" that the weekly pause takes, '
    'when a note that isn\'t yours goes in before its check answers, '
    'then it goes in, its terminal up: nobody pulled that pause (S853).',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Pause(why: PauseCause.weekly));

      run
        ..ask(const YourNote(goesIn: true, yours: false))
        ..ask(PauseCompacts(run.attempt, compacts: false));

      expect(
        [typingsOf(run, 't1'), ends(run, 't1')],
        [
          [Typing.message],
          false,
        ],
      );
    },
  );
}
