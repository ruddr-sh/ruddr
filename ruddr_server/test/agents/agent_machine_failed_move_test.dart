import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A move to another agent is over once that one has its first message
/// (S738; other-agents.md, *A move that fails*): ending before then, in or
/// not, it leaves the chat with the agent it had, as its record had it, its
/// session, the commands its end took and the limit that held it. hc and the
/// transcripts are told as the service tells them.
void main() {
  /// The failed moves [run] told, by the agent it's back on, the one it
  /// didn't move to, the terminal that one ended in, and whether the first
  /// one stays asleep (mechanics only).
  List<(AgentKind, AgentKind, String?, bool)> failedIn(AgentRun run) => [
    for (final effect in run.effects)
      if (effect case HandoverFailed(
        :final left,
        :final to,
        :final terminal,
        :final asleep,
      ))
        (left, to, terminal, asleep),
  ];

  /// Why each wake [run] asked of itself came (mechanics only).
  List<ResumeCause> wakesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect case Wake(:final why)) why,
  ];

  /// [run]'s agent stopped on "t1" for the move, and hc launching the next
  /// one on "t2" (mechanics only).
  void nextOn(AgentRun run, String terminal) => run
    ..ask(const ProcessEnded('t1', killed: true))
    ..ask(Launched(run.attempt, terminal));

  group(
    'Given Claude at rest on "t1", your message moving its chat to Grok, whose terminal "t2" opened,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(NextChoice(AgentKind.grok)))
          ..ask(const YourMessage(handsOver: true));
        nextOn(run, 't2');
      });

      test(
        'when Grok stands at its sign-in and its process ends there, '
        'then the chat is Claude\'s again, and Claude resumes the session it had.',
        () {
          run
            ..ask(const Reported('t2', AgentState.blocked))
            ..ask(const ProcessEnded('t2', exitCode: 1));
          final (failed, wakes) = (failedIn(run), wakesOf(run));
          run.ask(const Resume(why: ResumeCause.handback));

          expect(
            [
              failed,
              wakes,
              run.record.kind,
              run.record.launches.last.kind,
              run.record.launches.last.session,
            ],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
              LaunchKind.resume,
              true,
            ],
          );
        },
      );

      test(
        'when Grok comes in, and its process ends before your message is typed, '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind, run.phase],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
              AgentPhase.paused,
            ],
          );
        },
      );

      test(
        'when Grok is typed your message, and its process ends before hc answers, '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run
            ..ask(const SessionKnown('t2'))
            ..ask(const Reported('t2', AgentState.idle))
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
            ],
          );
        },
      );

      test(
        'when Grok has your message, and its process ends then, '
        'then the chat is Grok\'s, stopped.',
        () {
          run
            ..ask(const SessionKnown('t2'))
            ..ask(const Reported('t2', AgentState.idle))
            ..ask(Typed('t2', ask: run.lastAsk))
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), run.record.kind, run.phase],
            [<Object>[], AgentKind.grok, AgentPhase.stopped],
          );
        },
      );

      test(
        'when the server starts again with Grok in, and its process ends before your message is typed, '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..restart([
              HcTerminal(
                't2',
                createdAt: run.now,
                attempt: run.attempt,
                status: AgentState.working,
              ),
            ])
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Claude at rest on "t1", your command moving its chat to Codex, which on "t2" was typed the note of the move by itself, the command still waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..ask(const YourMessage(handsOver: true));
        nextOn(run, 't2');
        run
          ..ask(const SessionKnown('t2'))
          ..ask(const Reported('t2', AgentState.idle))
          ..ask(const Held());
        final note = run.lastAsk;
        run
          ..ask(Sending('t2', ask: note, form: 'the note', moveNote: true))
          ..ask(LaneAnswered('t2', ask: note))
          ..ask(const Reported('t2', AgentState.working));
      });

      test(
        'when Codex\'s process ends as it works on the note, '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run.ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind],
            [
              [(AgentKind.claude, AgentKind.codex, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
            ],
          );
        },
      );

      test(
        'when the server starts again, and Codex\'s process ends then, '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run
            ..restart([
              HcTerminal(
                't2',
                createdAt: run.now,
                attempt: run.attempt,
                status: AgentState.working,
              ),
            ])
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind],
            [
              [(AgentKind.claude, AgentKind.codex, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
            ],
          );
        },
      );

      test(
        'when the note\'s turn ends, Codex is typed your command, and its process ends then, '
        'then the chat is Codex\'s, stopped.',
        () {
          run
            ..ask(TurnEnded('t2', at: run.now))
            ..ask(const Reported('t2', AgentState.idle));
          run
            ..ask(Typed('t2', ask: run.lastAsk))
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [failedIn(run), run.record.kind, run.phase],
            [<Object>[], AgentKind.codex, AgentPhase.stopped],
          );
        },
      );
    },
  );

  group(
    'Given Claude at rest on "t1", your message moving its chat to Grok, up on "t2" at its sign-in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(NextChoice(AgentKind.grok)))
          ..ask(const YourMessage(handsOver: true));
        nextOn(run, 't2');
        run.ask(const Reported('t2', AgentState.blocked));
      });

      test(
        'when you pause the chat, and "t2" ends, '
        'then the chat is Claude\'s, paused by you, and nothing that waited wakes it.',
        () {
          run
            ..ask(const Pause())
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind, run.record.stand],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              <ResumeCause>[],
              AgentKind.claude,
              const Paused(PauseCause.you),
            ],
          );
        },
      );

      test(
        'when you Stop Grok, and "t2" ends, '
        'then the chat is Claude\'s, paused by you.',
        () {
          run
            ..ask(const Stop())
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [run.record.kind, run.record.stand],
            [AgentKind.claude, const Paused(PauseCause.you)],
          );
        },
      );

      test(
        'when Pause all pauses the chat, and "t2" ends, '
        'then the chat is Claude\'s, held by Pause all.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [run.record.kind, run.record.stand, run.record.heldByAll],
            [AgentKind.claude, const Paused(PauseCause.pauseAll), true],
          );
        },
      );

      test(
        'when you Stop Grok, Pause all pauses the chat, and "t2" ends, '
        'then the chat is Claude\'s, held by Pause all.',
        () {
          run
            ..ask(const Stop())
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [run.record.kind, run.record.heldByAll],
            [AgentKind.claude, true],
          );
        },
      );

      test(
        'when Grok starts to work, you pause the chat, and Grok\'s process ends by itself before it names a session, '
        'then the chat is Claude\'s, paused by you, waking nobody.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(const Pause())
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [run.record.kind, run.record.stand, wakesOf(run)],
            [
              AgentKind.claude,
              const Paused(PauseCause.you),
              <ResumeCause>[],
            ],
          );
        },
      );

      test(
        'when its coordinator\'s pause takes the chat, and "t2" ends, '
        'then the chat is Claude\'s, paused with its team.',
        () {
          run
            ..ask(const Pause(why: PauseCause.team))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [run.record.kind, run.record.stand],
            [AgentKind.claude, const Paused(PauseCause.team)],
          );
        },
      );

      test(
        'when you pick a model for Grok, and its process ends, '
        'then that pick goes with Grok.',
        () {
          run
            ..ask(Pick(RunsOn(model: 'grok-4.7', effort: 'high')))
            ..ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [run.record.kind, run.record.choices.pick],
            [AgentKind.claude, null],
          );
        },
      );

      test(
        'when hc loses "t2", '
        'then the chat is Claude\'s again, and Claude resumes.',
        () {
          run.ask(const TerminalLost('t2'));

          expect(
            [failedIn(run), wakesOf(run), run.record.kind],
            [
              [(AgentKind.claude, AgentKind.grok, 't2', false)],
              [ResumeCause.handback],
              AgentKind.claude,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Claude stopped on "t1" by a usage limit that resets in an hour, your message moving its chat to Codex, whose terminal "t2" opened,',
    () {
      late AgentRun run;
      late InterruptionRec limit;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          Interruption(
            cause: InterruptionCause.usageLimit,
            since: machineEpoch,
            lastAt: machineEpoch,
            attempt: 0,
            nextTryAt: machineEpoch.add(const Duration(hours: 1)),
          ),
        );
        limit = run.record.openInterruption!;
        run
          ..ask(const PickAgent(NextChoice(AgentKind.codex)))
          ..ask(const YourMessage(handsOver: true));
        nextOn(run, 't2');
      });

      test(
        'when Codex\'s process ends before your message is typed, '
        'then the chat is Claude\'s, held by that limit until its reset, waking nobody.',
        () {
          run.ask(const ProcessEnded('t2', exitCode: 1));

          expect(
            [
              failedIn(run),
              wakesOf(run),
              run.record.kind,
              run.phase,
              run.record.openInterruption?.interruption,
            ],
            [
              [(AgentKind.claude, AgentKind.codex, 't2', true)],
              <ResumeCause>[],
              AgentKind.claude,
              AgentPhase.paused,
              limit.interruption,
            ],
          );
        },
      );

      test(
        'when Codex loses its connection before your message is typed, the process of its try ends too, and hc reports nothing new, '
        'then the chat is Claude\'s, held by that limit until its reset.',
        () {
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(
              TurnFailed(
                't2',
                interruptionOf(InterruptionCause.connection, run.now),
              ),
            )
            ..ask(const NextTry(restart: true))
            ..ask(const ProcessEnded('t2', killed: true));
          run
            ..ask(Launched(run.attempt, 't3'))
            ..ask(const ProcessEnded('t3', exitCode: 1))
            ..ask(const HeldGone(-1));

          expect(
            [
              run.record.kind,
              run.phase,
              run.record.openInterruption?.interruption,
            ],
            [AgentKind.claude, AgentPhase.paused, limit.interruption],
          );
        },
      );

      test(
        'when Codex\'s process ends before your message is typed, its coordinator starts the chat fresh while Pause all stands, and hc reports nothing new, '
        'then the chat waits for Resume all, still held by that limit.',
        () {
          run
            ..ask(const ProcessEnded('t2', exitCode: 1))
            ..allPaused = true
            ..ask(const StartFresh(by: Asker.agent))
            ..ask(const HeldGone(-1));

          expect(
            [
              run.record.heldByAll,
              run.record.openInterruption?.interruption,
            ],
            [true, limit.interruption],
          );
        },
      );

      test(
        'when you archive the chat before your message is typed, and "t2" ends, '
        'then the chat is archived, with no limit to wait on.',
        () {
          run
            ..ask(const Reported('t2', AgentState.blocked))
            ..ask(const Archive())
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [run.record.archived, run.phase, run.record.openInterruption],
            [true, AgentPhase.paused, null],
          );
        },
      );

      test(
        'when hc refuses to run Codex, '
        'then the chat is Claude\'s, held by that limit until its reset, waking nobody.',
        () {
          final refused = AgentRun.interruptedOn('t1', limit.interruption)
            ..ask(const PickAgent(NextChoice(AgentKind.codex)))
            ..ask(const YourMessage(handsOver: true))
            ..ask(const ProcessEnded('t1', killed: true));
          refused.ask(LaunchRefused(refused.attempt, 'no room'));

          expect(
            [
              wakesOf(refused),
              refused.record.kind,
              refused.phase,
              refused.record.openInterruption?.interruption,
            ],
            [
              <ResumeCause>[],
              AgentKind.claude,
              AgentPhase.paused,
              limit.interruption,
            ],
          );
        },
      );
    },
  );

  test(
    'Given Claude up on "t1", its connection lost before it named a session, and hc refusing to run Codex, picked in its place, for another agent\'s message, '
    'when its next try comes up on "t3", and its process ends before it names one either, '
    'then the chat is Claude\'s, stopped, with nothing to try again.',
    () {
      final run = AgentRun.launched()
        ..askAll([
          const Launched(1, 't1'),
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.connection, machineEpoch),
          ),
          const NoStatus(1),
          const PickAgent(NextChoice(AgentKind.codex)),
          const TheirMessage(handsOver: true),
          const ProcessEnded('t1', killed: true),
        ]);
      run.ask(LaunchRefused(run.attempt, 'no room'));

      run.ask(const NextTry());
      run
        ..ask(Launched(run.attempt, 't3'))
        ..ask(const Typed('t3'))
        ..ask(const ProcessEnded('t3', exitCode: 1));

      expect(
        [run.record.kind, run.phase, run.record.openInterruption],
        [AgentKind.claude, AgentPhase.stopped, null],
      );
    },
  );

  test(
    'Given Claude stopped on "t1", its process ended, your message moving its chat to Grok, up on "t2" and silent, and the chat archived and reopened, '
    'when hc refuses to run Grok again, '
    'then the chat is Claude\'s, ended as it was.',
    () {
      final run = AgentRun.endedFrom('t1', exitCode: 0)
        ..ask(const PickAgent(NextChoice(AgentKind.grok)))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(NoStatus(run.attempt))
        ..ask(const Archive())
        ..ask(const ProcessEnded('t2', killed: true))
        ..ask(const Reopen());

      run.ask(LaunchRefused(run.attempt, 'no room'));

      expect(
        [run.record.kind, run.phase],
        [AgentKind.claude, AgentPhase.ended],
      );
    },
  );

  test(
    'Given Claude paused by you on "t1", your message moving its chat to Grok, silent on "t2", which you start again, and the server started again since, '
    'when Grok comes up on "t3", and its process ends before your message is typed, '
    'then the chat is Claude\'s, paused by you.',
    () {
      final run = AgentRun.pausedFrom('t1')
        ..ask(const PickAgent(NextChoice(AgentKind.grok)))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(NoStatus(run.attempt))
        ..ask(const Resume())
        ..restart([]);

      run
        ..ask(Launched(run.attempt, 't3'))
        ..ask(const Reported('t3', AgentState.working))
        ..ask(const ProcessEnded('t3', exitCode: 1));

      expect(
        [run.record.kind, run.record.stand],
        [AgentKind.claude, const Paused(PauseCause.you)],
      );
    },
  );

  test(
    'Given Claude stopped on "t1" by a usage limit before it named its session, your message moving its chat to Codex, '
    'when hc refuses to run Codex, '
    'then the chat is Claude\'s, ended, with no limit to wait on.',
    () {
      final run = AgentRun.launched()
        ..askAll([
          const Launched(1, 't1'),
          const Typed('t1'),
          const LaneAnswered('t1'),
          const Reported('t1', AgentState.working),
          TurnFailed(
            't1',
            interruptionOf(InterruptionCause.usageLimit, machineEpoch),
          ),
          const PickAgent(NextChoice(AgentKind.codex)),
          const YourMessage(handsOver: true),
          const ProcessEnded('t1', killed: true),
        ]);

      run.ask(LaunchRefused(run.attempt, 'no room'));

      expect(
        [run.record.kind, run.phase, run.record.openInterruption],
        [AgentKind.claude, AgentPhase.ended, null],
      );
    },
  );

  test(
    'Given Codex at rest on "t1" with `sleep 300` left running, your message moving its chat to Claude, whose terminal "t2" opened, '
    'when Claude\'s process ends before your message is typed, and Codex resumes on "t3", '
    'then "t3" owes Codex the line of `sleep 300`, which ended with "t1".',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..ask(const BackgroundRead('t1', running: {'sleep 300'}))
        ..ask(const PickAgent(NextChoice(AgentKind.claude)))
        ..ask(const YourMessage(handsOver: true));
      nextOn(run, 't2');

      run
        ..ask(const ProcessEnded('t2', exitCode: 1))
        ..ask(const Resume(why: ResumeCause.handback));
      run.ask(Launched(run.attempt, 't3'));

      expect(
        [run.record.kind, run.record.liveTerminal?.owesLine?.commands],
        [
          AgentKind.codex,
          {'sleep 300'},
        ],
      );
    },
  );

  test(
    'Given Codex up on "t1" with no message yet, so no session named, your message moving its chat to Claude, whose terminal "t2" opened, '
    'when Claude\'s process ends before your message is typed, '
    'then the chat is Codex\'s again, and Codex starts anew.',
    () {
      final run = AgentRun.launched(kind: AgentKind.codex)
        ..ask(const Launched(1, 't1'))
        ..ask(const Reported('t1', AgentState.idle))
        ..ask(const BackgroundRead('t1', running: {}))
        ..ask(const PickAgent(NextChoice(AgentKind.claude)))
        ..ask(const YourMessage(handsOver: true));
      nextOn(run, 't2');

      run.ask(const ProcessEnded('t2', exitCode: 1));

      expect(
        [run.record.kind, run.phase, wakesOf(run)],
        [
          AgentKind.codex,
          AgentPhase.paused,
          [ResumeCause.handback],
        ],
      );
    },
  );
}
