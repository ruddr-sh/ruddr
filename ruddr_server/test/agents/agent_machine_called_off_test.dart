import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Another agent picked while a chat is on its way to one, whose first
/// message isn't in (S746; other-agents.md, *It moves with your next
/// message*): the agent on its way ends, at whichever step it stands, before
/// any other starts, and the chat goes to the one picked, from the first
/// agent's record, or is the first agent's again. hc and the transcripts are
/// told as the service tells them.
void main() {
  const codex = NextChoice(AgentKind.codex);
  const claude = NextChoice(AgentKind.claude);
  const grok = NextChoice(AgentKind.grok);

  /// Each launch [run] asked hc for, by its kind and the agent a move goes
  /// to, null for the chat's own (mechanics only).
  List<(LaunchKind, AgentKind?)> launchesIn(AgentRun run) => [
    for (final effect in run.effects)
      if (effect case Launch(:final kind, :final next)) (kind, next?.kind),
  ];

  /// The terminals [run] asked hc to end, in order (mechanics only).
  List<String> endsIn(AgentRun run) => [
    for (final effect in run.effects)
      if (effect case EndTerminal(:final terminal)) terminal,
  ];

  /// Whether [run] told that a move failed (mechanics only).
  bool failed(AgentRun run) => run.effects.any((it) => it is HandoverFailed);

  /// Runs what [run]'s last wake of itself asks, if any, as the service does
  /// (mechanics only).
  void wake(AgentRun run) {
    if (run.effects.lastOrNull case Wake(:final why)) run.ask(Resume(why: why));
  }

  /// Has hc launch what [run] asked it for last on [terminal], up and idle
  /// on a session of its own (mechanics only).
  void comesIn(AgentRun run, String terminal) => run
    ..ask(Launched(run.attempt, terminal))
    ..ask(SessionKnown(terminal))
    ..ask(Reported(terminal, AgentState.idle));

  /// The batches typed into [terminal] in [run], by their ids (mechanics
  /// only).
  List<int?> typedInto(AgentRun run, String terminal) => [
    for (final effect in run.effects)
      if (effect case TypeIn(
        terminal: final into,
        what: Typing.held,
        :final batch,
      ) when into == terminal)
        batch,
  ];

  group(
    'Given Claude at rest on "t1", your message moving its chat to Grok, and "t1" still stopping,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(grok))
          ..ask(const YourMessage(handsOver: true));
      });

      test(
        'when you pick Codex, and "t1" ends, '
        'then Codex alone is launched, and takes your message.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t1', killed: true));
          comesIn(run, 't2');

          expect(
            [
              launchesIn(run),
              run.record.kind,
              typedInto(run, 't2'),
            ],
            [
              [
                (LaunchKind.first, null),
                (LaunchKind.handover, AgentKind.codex),
              ],
              AgentKind.codex,
              [run.lastBatch],
            ],
          );
        },
      );

      test(
        'when you pick Claude again, and "t1" ends, '
        'then Claude alone resumes its session, and takes your message.',
        () {
          run
            ..ask(const PickAgent(claude))
            ..ask(const ProcessEnded('t1', killed: true));
          wake(run);
          comesIn(run, 't2');

          expect(
            [
              launchesIn(run),
              run.record.kind,
              typedInto(run, 't2'),
              run.record.stillMoving,
            ],
            [
              [(LaunchKind.first, null), (LaunchKind.resume, null)],
              AgentKind.claude,
              [run.lastBatch],
              null,
            ],
          );
        },
      );

      test(
        'when you cancel your message, pick Claude again, and "t1" ends, '
        'then Claude resumes, at rest as it was.',
        () {
          run
            ..ask(HeldGone(run.lastBatch))
            ..ask(const HeldCancelled())
            ..ask(const PickAgent(claude))
            ..ask(const ProcessEnded('t1', killed: true));
          wake(run);
          comesIn(run, 't2');

          expect(
            [launchesIn(run).last, run.record.kind, run.phase],
            [
              (LaunchKind.resume, null),
              AgentKind.claude,
              AgentPhase.resting,
            ],
          );
        },
      );

      test(
        'when you pick Codex, then Grok again, and "t1" ends, '
        'then Grok alone is launched.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const PickAgent(grok))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(launchesIn(run), [
            (LaunchKind.first, null),
            (LaunchKind.handover, AgentKind.grok),
          ]);
        },
      );

      test(
        'when Pause all holds the chat, you pick Codex, "t1" ends, and Resume all goes, '
        'then Codex alone is launched.',
        () {
          run
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t1', killed: true));
          final held = run.record.heldByAll;
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [held, launchesIn(run)],
            [
              true,
              [
                (LaunchKind.first, null),
                (LaunchKind.handover, AgentKind.codex),
              ],
            ],
          );
        },
      );
    },
  );

  group(
    'Given Claude at rest on "t1", your message moving its chat to Grok, "t1" ended, and hc yet to answer Grok\'s launch,',
    () {
      late AgentRun run;
      late int first;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(grok))
          ..ask(const YourMessage(handsOver: true))
          ..ask(const ProcessEnded('t1', killed: true));
        first = run.attempt;
      });

      test(
        'when you pick Codex, and hc answers with "t2", '
        'then "t2" is ended, and Codex is launched only once it has.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(Launched(first, 't2'));
          final (ends, before) = (endsIn(run), launchesIn(run).last);
          run.ask(const ProcessEnded('t2', killed: true));

          expect(
            [ends.last, before, launchesIn(run).last],
            [
              't2',
              (LaunchKind.handover, AgentKind.grok),
              (LaunchKind.handover, AgentKind.codex),
            ],
          );
        },
      );

      test(
        'when you pick Codex, and hc refuses to run Grok, '
        'then Codex is launched, and nothing tells of a move that failed.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(LaunchRefused(first, 'no room'));

          expect(
            [launchesIn(run).last, failed(run)],
            [(LaunchKind.handover, AgentKind.codex), false],
          );
        },
      );

      test(
        'when you pick Claude again, hc answers with "t2", and "t2" ends, '
        'then Claude resumes its session, and takes your message.',
        () {
          run
            ..ask(const PickAgent(claude))
            ..ask(Launched(first, 't2'))
            ..ask(const ProcessEnded('t2', killed: true));
          wake(run);
          comesIn(run, 't3');

          expect(
            [
              launchesIn(run).last,
              run.record.kind,
              typedInto(run, 't3'),
              failed(run),
            ],
            [
              (LaunchKind.resume, null),
              AgentKind.claude,
              [run.lastBatch],
              false,
            ],
          );
        },
      );

      test(
        'when you pick Codex, then Grok again, and hc answers with "t2", '
        'then Grok is up on "t2", nothing else launched.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const PickAgent(grok));
          comesIn(run, 't2');

          expect(
            [run.record.kind, run.record.liveTerminal?.address, endsIn(run)],
            [
              AgentKind.grok,
              't2',
              ['t1'],
            ],
          );
        },
      );

      test(
        'when you pick Codex, and the server starts again with no terminal of Grok\'s in hc, '
        'then Codex is launched, and Grok not again.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..restart([]);

          expect(launchesIn(run), [
            (LaunchKind.first, null),
            (LaunchKind.handover, AgentKind.grok),
            (LaunchKind.handover, AgentKind.codex),
          ]);
        },
      );

      test(
        'when hc\'s answer is lost, you pick Codex, and hc has nothing of Grok\'s, '
        'then what became of it is asked again, and Codex is launched.',
        () {
          run
            ..ask(LaunchLost(first))
            ..ask(const PickAgent(codex));
          final asked = run.effects.last;
          run.ask(LaunchNotRun(first, 'another agent was picked'));

          expect(
            [asked, launchesIn(run).last],
            [Replay(first), (LaunchKind.handover, AgentKind.codex)],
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
          ..ask(const PickAgent(grok))
          ..ask(const YourMessage(handsOver: true))
          ..ask(const ProcessEnded('t1', killed: true));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const Reported('t2', AgentState.blocked));
      });

      test(
        'when you pick Codex, '
        'then "t2" is ended, and nothing is launched before it has.',
        () {
          run.ask(const PickAgent(codex));

          expect(
            [endsIn(run), launchesIn(run).last],
            [
              ['t1', 't2'],
              (LaunchKind.handover, AgentKind.grok),
            ],
          );
        },
      );

      test(
        'when you pick Codex, "t2" ends, and Codex comes in, '
        'then Codex takes your message, and Grok\'s record is gone.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));
          comesIn(run, 't3');

          expect(
            [
              run.record.kind,
              typedInto(run, 't2'),
              typedInto(run, 't3'),
              run.record.terminalAt('t2'),
              failed(run),
            ],
            [
              AgentKind.codex,
              <int>[],
              [run.lastBatch],
              null,
              false,
            ],
          );
        },
      );

      test(
        'when you pick Codex, "t2" ends, and Codex ends at its own sign-in, '
        'then the chat is Claude\'s again, as the move that failed left it, and Claude resumes.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));
          run
            ..ask(Launched(run.attempt, 't3'))
            ..ask(const Reported('t3', AgentState.blocked))
            ..ask(const ProcessEnded('t3', exitCode: 1));
          final told = run.effects.whereType<HandoverFailed>().single;
          wake(run);

          expect(
            [told.left, told.to, launchesIn(run).last, run.record.kind],
            [
              AgentKind.claude,
              AgentKind.codex,
              (LaunchKind.resume, null),
              AgentKind.claude,
            ],
          );
        },
      );

      test(
        'when you pick Claude again, and "t2" ends, '
        'then Claude resumes the session it had, and takes your message.',
        () {
          run
            ..ask(const PickAgent(claude))
            ..ask(const ProcessEnded('t2', killed: true));
          wake(run);
          final resumed = run.record.launches.last.session;
          comesIn(run, 't3');

          expect(
            [
              launchesIn(run).last,
              resumed,
              run.record.kind,
              typedInto(run, 't3'),
            ],
            [
              (LaunchKind.resume, null),
              true,
              AgentKind.claude,
              [run.lastBatch],
            ],
          );
        },
      );

      test(
        'when you pick Codex twice, and "t2" ends, '
        'then "t2" is ended once, and Codex launched once.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [endsIn(run), launchesIn(run)],
            [
              ['t1', 't2'],
              [
                (LaunchKind.first, null),
                (LaunchKind.handover, AgentKind.grok),
                (LaunchKind.handover, AgentKind.codex),
              ],
            ],
          );
        },
      );

      test(
        'when you pick Codex, and the server starts again with "t2" still ending, '
        'then "t2" is ended again, and Codex launched once it has.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..restart([
              HcTerminal(
                't2',
                createdAt: run.now,
                attempt: run.attempt - 1,
                status: AgentState.blocked,
              ),
            ]);
          final before = launchesIn(run).last;
          run.ask(const ProcessEnded('t2', killed: true));

          expect(
            [endsIn(run), before, launchesIn(run).last],
            [
              ['t1', 't2', 't2'],
              (LaunchKind.handover, AgentKind.grok),
              (LaunchKind.handover, AgentKind.codex),
            ],
          );
        },
      );

      test(
        'when you pause the chat, "t2" ends, and you pick Codex, '
        'then the chat stays paused by you, and your resume launches Codex.',
        () {
          run
            ..ask(const Pause())
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));
          final paused = (run.record.kind, run.record.stand);
          final before = launchesIn(run).last;
          run.ask(const Resume());

          expect(
            [paused, before, launchesIn(run).last],
            [
              (AgentKind.claude, const Paused(PauseCause.you)),
              (LaunchKind.handover, AgentKind.grok),
              (LaunchKind.handover, AgentKind.codex),
            ],
          );
        },
      );

      test(
        'when you pick Codex, and Pause all holds the chat before "t2" ends, '
        'then the chat is held as Claude\'s, and Resume all launches Codex.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const Pause(why: PauseCause.pauseAll))
            ..ask(const ProcessEnded('t2', killed: true));
          final held = (run.record.kind, run.record.heldByAll);
          run.ask(const Resume(why: ResumeCause.all));

          expect(
            [held, launchesIn(run).last],
            [(AgentKind.claude, true), (LaunchKind.handover, AgentKind.codex)],
          );
        },
      );
    },
  );

  // Claude's alone is found so (S763; AgentProgram.asksToTellStatus).
  group(
    'Given Codex at rest on "t1", your message moving its chat to Claude, up on "t2", and "t2" found to tell no status, stopping for Claude to start again,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(claude))
          ..ask(const YourMessage(handsOver: true))
          ..ask(const ProcessEnded('t1', killed: true));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const SessionKnown('t2'))
          ..ask(const FoundMute('t2'));
      });

      test(
        'when you pick the Grok the chat had before, and "t2" ends, '
        'then Grok alone is launched, on the session it had.',
        () {
          run.effects.clear();
          run
            ..ask(const PickAgent(NextChoice(AgentKind.grok, back: true)))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [
              for (final effect in run.effects)
                if (effect case Launch(:final kind, :final next, :final begins))
                  (kind, next?.kind, next?.back, begins),
            ],
            [(LaunchKind.handover, AgentKind.grok, true, false)],
          );
        },
      );

      test(
        'when you pick Grok, "t2" ends, and Grok comes in, '
        'then Grok takes your message, and Claude\'s record is gone.',
        () {
          run
            ..ask(const PickAgent(grok))
            ..ask(const ProcessEnded('t2', killed: true));
          comesIn(run, 't3');

          expect(
            [
              run.record.kind,
              typedInto(run, 't3'),
              [for (final it in run.record.terminals) it.address],
              failed(run),
            ],
            [
              AgentKind.grok,
              [run.lastBatch],
              ['t1', 't3'],
              false,
            ],
          );
        },
      );

      test(
        'when you pick Codex again, and "t2" ends, '
        'then Codex resumes the session it had, and takes your message.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));
          wake(run);
          comesIn(run, 't3');

          expect(
            [
              launchesIn(run),
              run.record.kind,
              typedInto(run, 't3'),
              run.record.stillMoving,
            ],
            [
              [
                (LaunchKind.first, null),
                (LaunchKind.handover, AgentKind.claude),
                (LaunchKind.resume, null),
              ],
              AgentKind.codex,
              [run.lastBatch],
              null,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Codex at rest on "t1", your message moving its chat back to the Claude it had, up on "t2", and "t2" found to tell no status, stopping for Claude to start again,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(NextChoice(AgentKind.claude, back: true)))
          ..ask(const YourMessage(handsOver: true))
          ..ask(const ProcessEnded('t1', killed: true));
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const SessionKnown('t2'))
          ..ask(const FoundMute('t2'))
          ..effects.clear();
      });

      test(
        'when you pick Grok, and "t2" ends, '
        'then Grok alone is launched, and Claude not again on its session.',
        () {
          run
            ..ask(const PickAgent(grok))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(launchesIn(run), [(LaunchKind.handover, AgentKind.grok)]);
        },
      );
    },
  );

  group(
    'Given Claude at rest on "t1", its chat moved to Grok, in on "t2", your message cancelled before it went in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(grok))
          ..ask(const YourMessage(handsOver: true));
        run
          ..ask(HeldGone(run.lastBatch))
          ..ask(const HeldCancelled())
          ..ask(const ProcessEnded('t1', killed: true));
        comesIn(run, 't2');
      });

      test(
        'when you pick Codex, and "t2" ends, '
        'then Codex is launched, as the move goes on to it.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', killed: true));

          expect(
            [endsIn(run), launchesIn(run).last],
            [
              ['t1', 't2'],
              (LaunchKind.handover, AgentKind.codex),
            ],
          );
        },
      );

      test(
        'when you pick Claude again, and "t2" ends, '
        'then Claude resumes, at rest as it was.',
        () {
          run
            ..ask(const PickAgent(claude))
            ..ask(const ProcessEnded('t2', killed: true));
          wake(run);
          comesIn(run, 't3');

          expect(
            [launchesIn(run).last, run.record.kind, run.phase],
            [
              (LaunchKind.resume, null),
              AgentKind.claude,
              AgentPhase.resting,
            ],
          );
        },
      );
    },
  );

  group(
    'Given Claude at rest on "t1", its chat moved to Grok, in on "t2", and your message going in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const BackgroundRead('t1', running: {}))
          ..ask(const PickAgent(grok))
          ..ask(const YourMessage(handsOver: true))
          ..ask(const ProcessEnded('t1', killed: true));
        comesIn(run, 't2');
      });

      test(
        'when you pick Codex, and your message is in, '
        'then the chat is Grok\'s, "t2" runs on, and Codex waits for your next message.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(Typed('t2', ask: run.lastAsk));

          expect(
            [
              run.record.kind,
              endsIn(run),
              run.record.choices.next,
              run.record.handsOver,
            ],
            [
              AgentKind.grok,
              ['t1'],
              codex,
              false,
            ],
          );
        },
      );

      test(
        'when you pick Codex, and hc refuses your message, '
        'then "t2" is ended, and Codex takes your message once it\'s in.',
        () {
          run.ask(const PickAgent(codex));
          final before = endsIn(run);
          run
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..ask(const ProcessEnded('t2', killed: true));
          comesIn(run, 't3');

          expect(
            [before, endsIn(run), run.record.kind, typedInto(run, 't3')],
            [
              ['t1'],
              ['t1', 't2'],
              AgentKind.codex,
              [run.lastBatch],
            ],
          );
        },
      );

      test(
        'when you pick Codex, and "t2" ends before hc answers, '
        'then Codex is launched, and takes your message.',
        () {
          run
            ..ask(const PickAgent(codex))
            ..ask(const ProcessEnded('t2', exitCode: 1));
          comesIn(run, 't3');

          expect(
            [run.record.kind, typedInto(run, 't3'), failed(run)],
            [
              AgentKind.codex,
              [run.lastBatch],
              false,
            ],
          );
        },
      );
    },
  );

  test(
    'Given Claude paused by you on "t1", your message moving its chat to Grok, up on "t2" at its sign-in, '
    'when you cancel your message, pick Claude again, and "t2" ends, '
    'then the chat is Claude\'s, paused by you as it was.',
    () {
      final run = AgentRun.pausedFrom('t1')
        ..ask(const PickAgent(grok))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked));

      run
        ..ask(HeldGone(run.lastBatch))
        ..ask(const PickAgent(claude))
        ..ask(const ProcessEnded('t2', killed: true));

      expect(
        [run.record.kind, run.record.stand, run.effects.last],
        [
          AgentKind.claude,
          const Paused(PauseCause.you),
          const HandoverCalledOff(
            AgentKind.grok,
            terminal: 't2',
            back: true,
            asleep: true,
          ),
        ],
      );
    },
  );

  test(
    'Given Claude paused by you on "t1", your message moving its chat to Grok, up on "t2" at its sign-in, '
    'when you pick Claude again, and "t2" ends, '
    'then Claude resumes for your message, as it would have with none picked.',
    () {
      final run = AgentRun.pausedFrom('t1')
        ..ask(const PickAgent(grok))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked));

      run
        ..ask(const PickAgent(claude))
        ..ask(const ProcessEnded('t2', killed: true));
      wake(run);

      expect(launchesIn(run).last, (LaunchKind.resume, null));
    },
  );

  test(
    'Given Claude\'s process ended on "t1", your message moving its chat to Grok, up on "t2" at its sign-in, '
    'when you pick Claude again, and "t2" ends, '
    'then Claude resumes its session for your message.',
    () {
      final run = AgentRun.endedFrom('t1', exitCode: 0)
        ..ask(const PickAgent(grok))
        ..ask(const YourMessage(handsOver: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked));

      run
        ..ask(const PickAgent(claude))
        ..ask(const ProcessEnded('t2', killed: true));
      wake(run);
      comesIn(run, 't3');

      expect(
        [run.record.kind, launchesIn(run).last, typedInto(run, 't3')],
        [
          AgentKind.claude,
          (LaunchKind.resume, null),
          [run.lastBatch],
        ],
      );
    },
  );

  test(
    'Given Claude stopped on "t1" by a usage limit, your message moving its chat to Grok, up on "t2" at its sign-in, '
    'when you cancel your message, pick Claude again, and "t2" ends, '
    'then the chat is Claude\'s, held by that limit until its reset.',
    () {
      final limit = interruptionOf(
        InterruptionCause.usageLimit,
        machineEpoch,
      );
      final run = AgentRun.interruptedOn('t1', limit)
        ..ask(const PickAgent(grok))
        ..ask(const YourMessage(handsOver: true))
        ..ask(const ProcessEnded('t1', killed: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked));

      run
        ..ask(HeldGone(run.lastBatch))
        ..ask(const PickAgent(claude))
        ..ask(const ProcessEnded('t2', killed: true));

      expect(
        [
          run.record.kind,
          run.phase,
          run.record.openInterruption?.interruption,
          launchesIn(run).last,
        ],
        [
          AgentKind.claude,
          AgentPhase.paused,
          limit,
          (LaunchKind.handover, AgentKind.grok),
        ],
      );
    },
  );

  test(
    'Given Codex at rest on "t1" with `sleep 300` left running, your message moving its chat to Grok, up on "t2" at its sign-in, '
    'when you pick Codex again, "t2" ends, and Codex resumes on "t3", '
    'then "t3" owes Codex the line of `sleep 300`, which ended with "t1".',
    () {
      final run = AgentRun.restingOn('t1', kind: AgentKind.codex)
        ..ask(const BackgroundRead('t1', running: {'sleep 300'}))
        ..ask(const PickAgent(grok))
        ..ask(const YourMessage(handsOver: true))
        ..ask(const ProcessEnded('t1', killed: true));
      run
        ..ask(Launched(run.attempt, 't2'))
        ..ask(const Reported('t2', AgentState.blocked));

      run
        ..ask(const PickAgent(codex))
        ..ask(const ProcessEnded('t2', killed: true));
      wake(run);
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
}
