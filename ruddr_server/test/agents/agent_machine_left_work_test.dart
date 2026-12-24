import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// What the end of a terminal takes of its agent's work, told to it in one
/// line of Ruddr's as its session comes back (S683; startup.md, The agents
/// after a restart): the commands it had left running, each once, however it
/// comes back and through a pause or a restart before the line goes in; the
/// turn a restart cut while a pause waited for it; never a command that had
/// reported back, and nothing in a chat you archived or a session started
/// fresh. hc and the transcript are told as the service tells them.
void main() {
  const sleep = '2026-11-21T09:00:00.000Z sleep 300';
  const tests = '2026-11-21T09:01:00.000Z dart test';

  /// What [run] typed into [terminal], in order (mechanics only).
  List<Typing> typingsOf(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        :final what,
        terminal: final into,
      ) when into == terminal)
        what,
  ];

  /// The commands the line [run] owes its live terminal's agent names
  /// (mechanics only).
  Set<String>? owedOn(AgentRun run) =>
      run.record.liveTerminal?.owesLine?.commands;

  /// [run], resting on [from], paused for [why], its terminal ended
  /// (mechanics only).
  void pause(
    AgentRun run,
    String from, {
    PauseCause why = PauseCause.you,
  }) {
    run.ask(Pause(why: why));
    run.askAll([
      PauseCompacts(run.attempt, compacts: false),
      ProcessEnded(from, killed: true),
    ]);
  }

  /// [run]'s launch in on [into], its agent there reporting idle (mechanics
  /// only).
  void comesUpOn(AgentRun run, String into) => run.askAll([
    Launched(run.attempt, into),
    SessionKnown(into),
    Reported(into, AgentState.idle),
  ]);

  /// [run]'s latest typing into [terminal], the line [words], gone in and
  /// taken there, its agent working on it (mechanics only).
  void takesLine(AgentRun run, String terminal, String words) {
    final ask = run.lastAsk;
    run.askAll([
      Sending(terminal, ask: ask, form: words),
      LaneAnswered(terminal, ask: ask),
      Took(terminal, form: words, at: run.now, line: 'line-$terminal'),
      Reported(terminal, AgentState.working),
    ]);
  }

  /// [run]'s turn on [terminal] over, its agent idle (mechanics only).
  void turnEnds(AgentRun run, String terminal) => run.askAll([
    TurnEnded(terminal, at: run.now),
    Reported(terminal, AgentState.idle),
  ]);

  group(
    'Given a Claude at rest on "t1" with `sleep 300` left running, paused by you,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {sleep}));
        pause(run, 't1');
      });

      test(
        'when you resume it on "t2" and its agent reports idle, '
        'then one line goes into "t2", naming `sleep 300`.',
        () {
          run.ask(const Resume());
          comesUpOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), owedOn(run)],
            [
              [Typing.resumeNote],
              {sleep},
            ],
          );
        },
      );

      test(
        'when a message of yours wakes it on "t2", its agent reports idle, and hc says the line went in, '
        'then your message goes into "t2" right after the line, in the turn the line began.',
        () {
          run.ask(const YourMessage());
          comesUpOn(run, 't2');
          final before = typingsOf(run, 't2');
          run.ask(LaneAnswered('t2', ask: run.lastAsk));

          expect(
            [before, typingsOf(run, 't2')],
            [
              [Typing.resumeNote],
              [Typing.resumeNote, Typing.held],
            ],
          );
        },
      );

      test(
        'when another agent\'s message wakes it on "t2", its agent reports idle, and hc says the line went in, '
        'then that message goes into "t2" right after the line.',
        () {
          run.ask(const TheirMessage());
          comesUpOn(run, 't2');
          run.ask(LaneAnswered('t2', ask: run.lastAsk));

          expect(typingsOf(run, 't2'), [Typing.resumeNote, Typing.held]);
        },
      );

      test(
        'when its transcript, read as its terminal ended, tells that `sleep 300` had reported back, and you resume it on "t2", '
        'then nothing goes into "t2".',
        () {
          run
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const Resume());
          comesUpOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when the server restarts and you resume it on "t2", its agent reporting idle, '
        'then one line goes into "t2", naming `sleep 300`.',
        () {
          run
            ..restart(const [])
            ..ask(const Resume());
          comesUpOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), owedOn(run)],
            [
              [Typing.resumeNote],
              {sleep},
            ],
          );
        },
      );

      test(
        'when you resume it on "t2", the server restarts with "t2" still up, and its agent then reports idle, '
        'then one line goes into "t2", naming `sleep 300`.',
        () {
          run.ask(const Resume());
          run
            ..ask(Launched(run.attempt, 't2'))
            ..restart([
              HcTerminal(
                't2',
                createdAt: run.now,
                attempt: run.attempt,
                named: true,
              ),
            ])
            ..ask(const Reported('t2', AgentState.idle));

          expect(
            [typingsOf(run, 't2'), owedOn(run)],
            [
              [Typing.resumeNote],
              {sleep},
            ],
          );
        },
      );

      test(
        'when you archive it, reopen it on "t2" and its agent reports idle, '
        'then nothing goes into "t2": what its terminal ended went with the archive (S683, the coordinator\'s answer 2).',
        () {
          run
            ..ask(const Archive())
            ..ask(const Reopen());
          comesUpOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when you start it fresh on "t2" and its agent reports idle, '
        'then nothing goes into "t2": its new session left no command running.',
        () {
          run.ask(const StartFresh());
          comesUpOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when you resume it on "t2", pause it before its agent reports, and resume it on "t3", whose agent reports idle, '
        'then the line goes into "t3" alone, naming `sleep 300` still.',
        () {
          run
            ..ask(const Resume())
            ..ask(Launched(run.attempt, 't2'))
            ..ask(const SessionKnown('t2'))
            ..ask(const Pause(why: PauseCause.you))
            ..ask(const Reported('t2', AgentState.idle))
            ..ask(PauseCompacts(run.attempt, compacts: false))
            ..ask(const ProcessEnded('t2', killed: true))
            ..ask(const Resume());
          comesUpOn(run, 't3');

          expect(
            [typingsOf(run, 't2'), typingsOf(run, 't3'), owedOn(run)],
            [
              isEmpty,
              [Typing.resumeNote],
              {sleep},
            ],
          );
        },
      );

      test(
        'when you resume it on "t2" and hc refuses the line there, '
        'then it waits as an interrupted agent does, to be told on its next try.',
        () {
          run.ask(const Resume());
          comesUpOn(run, 't2');
          run.ask(NotTyped('t2', ask: run.lastAsk));

          expect(
            [run.phase, run.record.openInterruption?.ended, owedOn(run)],
            [
              AgentPhase.interrupted,
              {RestartEnded.commands},
              {sleep},
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude at rest on "t1" with `sleep 300` left running, paused by you and resumed on "t2", the line asked of hc there,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {sleep}));
        pause(run, 't1');
        run.ask(const Resume());
        comesUpOn(run, 't2');
      });

      test(
        'when a restart loses "t2" before the line is in, and its transcript reads at rest with nothing of its own running, '
        'then it goes on by itself, told of `sleep 300` on "t3".',
        () {
          run
            ..ask(const TerminalLost('t2'))
            ..ask(
              const TranscriptsRead(
                lost: 't2',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const NextTry());
          comesUpOn(run, 't3');

          expect(
            [typingsOf(run, 't3'), owedOn(run)],
            [
              [Typing.resumeNote],
              {sleep},
            ],
          );
        },
      );

      test(
        'when the line is taken and its turn ends, and you pause it and resume it on "t3", its agent reporting idle, '
        'then nothing goes into "t3": it was told once.',
        () {
          takesLine(run, 't2', 'the line');
          turnEnds(run, 't2');
          pause(run, 't2');
          run.ask(const Resume());
          comesUpOn(run, 't3');

          expect(typingsOf(run, 't3'), isEmpty);
        },
      );

      test(
        'when the line is taken and its turn ends, and a restart loses "t2", its transcript reading at rest with nothing of its own running, '
        'then it stays paused, with nothing to go on with.',
        () {
          takesLine(run, 't2', 'the line');
          turnEnds(run, 't2');
          run
            ..ask(const TerminalLost('t2'))
            ..ask(
              const TranscriptsRead(
                lost: 't2',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            );

          expect(
            (run.phase, run.record.openInterruption),
            (AgentPhase.paused, null),
          );
        },
      );

      test(
        'when the line is taken, its agent leaves `dart test` running and rests, and you pause it and resume it on "t3", '
        'then the line that goes into "t3" names `dart test` alone.',
        () {
          takesLine(run, 't2', 'the line');
          run.ask(const BackgroundRead('t2', running: {tests}));
          turnEnds(run, 't2');
          pause(run, 't2');
          run.ask(const Resume());
          comesUpOn(run, 't3');

          expect(
            [typingsOf(run, 't3'), owedOn(run)],
            [
              [Typing.resumeNote],
              {tests},
            ],
          );
        },
      );
    },
  );

  test(
    'Given a Claude at rest on "t1" with `sleep 300` and `dart test` left running, held by Pause all, '
    'when Resume all brings it back on "t2" and its agent reports idle, '
    'then one line goes into "t2", naming both.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const BackgroundRead('t1', running: {sleep, tests}));
      pause(run, 't1', why: PauseCause.pauseAll);

      run
        ..ask(const LetGo())
        ..ask(const Resume(why: ResumeCause.all));
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), [Typing.resumeNote]);
      expect(owedOn(run), {sleep, tests});
    },
  );

  test(
    'Given a Claude at rest on "t1" whose `sleep 300` had reported back, paused by you, '
    'when you resume it on "t2" and its agent reports idle, '
    'then nothing goes into "t2".',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const BackgroundRead('t1', running: {sleep}))
        ..ask(const BackgroundRead('t1', running: {}));
      pause(run, 't1');

      run.ask(const Resume());
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), isEmpty);
    },
  );

  test(
    'Given a Codex at rest on "t1" with `sleep 300` left running, paused by you and given a role since, '
    'when you resume it on "t2", its agent reports idle, takes the line and ends its turn, '
    'then its role\'s `/compact` goes into "t2" after the line.',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..hadTurn = true
        ..ask(const BackgroundRead('t1', running: {sleep}));
      pause(run, 't1');
      run.ask(const TakeRole('reviewer'));

      run.ask(const Resume());
      comesUpOn(run, 't2');
      takesLine(run, 't2', 'the line');
      turnEnds(run, 't2');

      expect(typingsOf(run, 't2'), [Typing.resumeNote, Typing.compact]);
    },
  );

  group(
    'Given a Claude at work on "t1" on your message, your pause waiting for its turn\'s end,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(TurnBegan('t1', at: machineEpoch))
          ..ask(const Pause(why: PauseCause.you));
      });

      test(
        'when a restart loses "t1", its transcript telling that turn open, '
        'then it stays paused, and goes on by itself no more than any chat you paused.',
        () {
          run
            ..ask(const TerminalLost('t1'))
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: false,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            );

          expect(
            (run.phase, run.record.openInterruption),
            (AgentPhase.paused, null),
          );
        },
      );

      test(
        'when a restart loses "t1", its transcript telling that turn open, and you resume it on "t2", its agent reporting idle, '
        'then one line goes into "t2", telling it its turn was cut (S683, the coordinator\'s answer 1).',
        () {
          run
            ..ask(const TerminalLost('t1'))
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: false,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const Resume());
          comesUpOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.liveTerminal?.owesLine?.turn],
            [
              [Typing.resumeNote],
              true,
            ],
          );
        },
      );

      test(
        'when a restart loses "t1", its transcript telling that its turn had ended by then, and you resume it on "t2", its agent reporting idle, '
        'then nothing goes into "t2".',
        () {
          run
            ..ask(const TerminalLost('t1'))
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: true,
                left: (running: {}, wakes: {}, crons: {}),
                forLoss: true,
              ),
            )
            ..ask(const Resume());
          comesUpOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when Pause now interrupts that turn, its terminal ends, and you resume it on "t2", its agent reporting idle, '
        'then nothing goes into "t2": you ended that turn (S683, the coordinator\'s answer 1).',
        () {
          run
            ..ask(const Pause(why: PauseCause.you, now: true))
            ..ask(const TurnEnded('t1'))
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(PauseCompacts(run.attempt, compacts: false))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume());
          comesUpOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );

  test(
    'Given a Claude at rest on "t1" with `sleep 300` left running, paused by a restart that lost "t1", its try yet to come, '
    'when a message of yours wakes it on "t2", its agent reports idle, and hc says the line went in, '
    'then your message goes into "t2" right after the line.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const BackgroundRead('t1', running: {sleep}))
        ..ask(const TerminalLost('t1'))
        ..ask(
          const TranscriptsRead(
            lost: 't1',
            atRest: true,
            left: (running: {sleep}, wakes: {}, crons: {}),
            forLoss: true,
          ),
        );

      run.ask(const YourMessage());
      comesUpOn(run, 't2');
      run.ask(LaneAnswered('t2', ask: run.lastAsk));

      expect(typingsOf(run, 't2'), [Typing.resumeNote, Typing.held]);
    },
  );

  test(
    'Given a Claude paused by a restart that lost "t1" in its turn on your message, its try yet to come, '
    'when another message of yours wakes it on "t2" and its agent reports idle, '
    'then that message alone goes into "t2": it goes on from there (S233).',
    () {
      final run = AgentRun.workingOn('t1')
        ..ask(TurnBegan('t1', at: machineEpoch))
        ..ask(const TerminalLost('t1'))
        ..ask(
          const TranscriptsRead(
            lost: 't1',
            atRest: false,
            left: (running: {}, wakes: {}, crons: {}),
            forLoss: true,
          ),
        );

      run.ask(const YourMessage());
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), [Typing.held]);
    },
  );

  test(
    'Given a Claude at rest on "t1" with `sleep 300` left running, '
    'when you archive it, its terminal ends, and you reopen it on "t2", its agent reporting idle, '
    'then nothing goes into "t2" (S683, the coordinator\'s answer 2).',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const BackgroundRead('t1', running: {sleep}));

      run.ask(const Archive());
      run
        ..ask(PauseCompacts(run.attempt, compacts: false))
        ..ask(const ProcessEnded('t1', killed: true))
        ..ask(const Reopen());
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), isEmpty);
    },
  );

  test(
    'Given a Claude on "t1" with `sleep 300` left running, paused by a restart that lost "t1" while its Allow? waited on you, '
    'when you resume it on "t2" and its agent reports idle, '
    'then nothing goes into "t2": it comes back as one blocked on an Allow? does.',
    () {
      final run = AgentRun.blockedOn('t1')
        ..ask(const BackgroundRead('t1', running: {sleep}))
        ..ask(const TerminalLost('t1'));

      run.ask(const Resume());
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), isEmpty);
    },
  );

  test(
    'Given a Claude archived by a server from before S683, its record still holding `sleep 300`, which its terminal "t1" ended with, '
    'when you reopen it and it comes up at rest on "t2", '
    'then nothing goes in there: it\'s told of no command (S685).',
    () {
      final run = AgentRun.pausedFrom('t1', why: PauseCause.archive);
      // As that server left it: archived, what was running kept.
      run.record = run.record.copyWith(
        archivedAt: run.now,
        terminals: [
          for (final it in run.record.terminals) it.copyWith(tasks: {sleep}),
        ],
      );

      run.ask(const Reopen());
      comesUpOn(run, 't2');

      expect(typingsOf(run, 't2'), isEmpty);
    },
  );
}
