import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// Where an agent lands that a pause or an archive takes before it has a
/// session, or as it waits on you (S751; shell.md, *A handbrake, not a
/// button*): paused with something to come back to, or ended, never between
/// the two. The machine's generated runs found most of them, among steps
/// nobody would think to write down (agent_machine_generated_test).
void main() {
  const minute = Duration(minutes: 1);

  /// A Codex up on "t1", at rest, no session named yet (mechanics only).
  AgentRun unnamedOn(String terminal) =>
      AgentRun.launched(kind: AgentKind.codex)..askAll([
        Launched(1, terminal),
        Reported(terminal, AgentState.idle),
      ]);

  /// What [run] launched, in order (mechanics only).
  List<LaunchKind> launchesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect is Launch) effect.kind,
  ];

  /// How many times [run] pressed its agent's stop key (mechanics only).
  int stopKeysOf(AgentRun run) => run.effects.whereType<Interrupt>().length;

  group(
    'Given a new Codex on "t1" that hc has told nothing of in time, another agent\'s first message waiting for it, archived,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(kind: AgentKind.codex)
          ..ask(const Launched(1, 't1'))
          ..ask(const NoStatus(1))
          ..ask(const Held(yours: false))
          ..ask(const Archive());
      });

      test(
        'when words typed in its terminal begin a turn, and hc loses "t1", '
        'then it\'s ended: it has no session to come back to.',
        () {
          run
            ..ask(const Typed('t1'))
            ..ask(const TerminalLost('t1'));

          expect(run.phase, AgentPhase.ended);
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, Claude picked to take its chat over, archived, its minute for a session over,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')
          ..ask(const PickAgent(NextChoice(AgentKind.claude)))
          ..ask(const Reported('t1', AgentState.working))
          ..ask(const TheirMessage(handsOver: true))
          ..ask(const Archive());
        run.ask(NoSession(run.attempt));
      });

      test(
        'when it rests before "t1" ends, '
        'then Claude doesn\'t take it over.',
        () {
          run
            ..ask(const Reported('t1', AgentState.idle))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [run.phase, launchesOf(run)],
            [
              AgentPhase.ended,
              [LaunchKind.first],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, a turn of it begun, paused by you, Claude picked to take its chat over,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')
          ..askAll(const [
            Typed('t1'),
            Reported('t1', AgentState.working),
            Reported('t1', AgentState.idle),
            Pause(),
            PickAgent(NextChoice(AgentKind.claude)),
          ]);
      });

      test(
        'when you write to the chat, its minute for a session is over, and "t1" ends, '
        'then Claude launches.',
        () {
          run.ask(const YourMessage(handsOver: true));
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(launchesOf(run), [LaunchKind.first, LaunchKind.handover]);
        },
      );

      test(
        'when its minute for a session is over, you write to the chat, and "t1" ends, '
        'then Claude launches.',
        () {
          run.ask(NoSession(run.attempt));
          run
            ..ask(const YourMessage(handsOver: true))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(launchesOf(run), [LaunchKind.first, LaunchKind.handover]);
        },
      );

      test(
        'when its minute for a session is over, and you write to the chat, "t1" running still, '
        'then Claude isn\'t launched yet.',
        () {
          run.ask(NoSession(run.attempt));
          run.ask(const YourMessage(handsOver: true));

          expect(launchesOf(run), [LaunchKind.first]);
        },
      );

      test(
        'when its minute for a session is over, another agent writes to the chat, and "t1" ends, '
        'then Claude launches.',
        () {
          run.ask(NoSession(run.attempt));
          run
            ..ask(const TheirMessage(handsOver: true))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(launchesOf(run), [LaunchKind.first, LaunchKind.handover]);
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, a turn of it under way, Claude picked to take its chat over at your message, then paused by you,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')
          ..askAll(const [
            Typed('t1'),
            Reported('t1', AgentState.working),
            PickAgent(NextChoice(AgentKind.claude)),
            YourMessage(handsOver: true),
            Pause(),
          ]);
      });

      test(
        'when its minute for a session is over, and "t1" ends, '
        'then it\'s paused, Claude not launched.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [run.phase, launchesOf(run)],
            [
              AgentPhase.paused,
              [LaunchKind.first],
            ],
          );
        },
      );

      test(
        'when its minute for a session is over, "t1" ends, and you resume it, '
        'then Claude launches.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Resume());

          expect(launchesOf(run), [LaunchKind.first, LaunchKind.handover]);
        },
      );

      test(
        'when its minute for a session is over, "t1" ends, and Claude is taken back, '
        'then it\'s ended: it has no session to come back to.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const PickAgent(null));

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when its minute for a session is over, "t1" ends, and your message is cancelled, '
        'then it\'s ended: it has no session to come back to.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const HeldCancelled());

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when its minute for a session is over, "t1" ends, and you archive it, '
        'then it\'s ended: nobody is to take it over.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(const Archive());

          expect(run.phase, AgentPhase.ended);
        },
      );

      test(
        'when its minute for a session is over, hc loses "t1", and you resume it, '
        'then Claude launches.',
        () {
          run
            ..ask(NoSession(run.attempt))
            ..ask(const TerminalLost('t1'))
            ..ask(const Resume());

          expect(launchesOf(run), [LaunchKind.first, LaunchKind.handover]);
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, a turn of it begun, Claude picked to take its chat over, paused with its coordinator\'s team, its minute for a session over,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')
          ..askAll(const [
            Typed('t1'),
            Reported('t1', AgentState.working),
            PickAgent(NextChoice(AgentKind.claude)),
          ])
          ..teamPausing = true
          ..ask(const Pause(why: PauseCause.team));
        run.ask(NoSession(run.attempt));
      });

      test(
        'when another agent writes to the chat, and "t1" ends, '
        'then its message is refused, and Claude isn\'t launched.',
        () {
          final asked = run.ask(const TheirMessage(handsOver: true));
          run.ask(const ProcessEnded('t1', killed: true));

          expect(
            [asked, launchesOf(run)],
            [
              isA<Refused>(),
              [LaunchKind.first],
            ],
          );
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, archived, its minute for a session over,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')..ask(const Archive());
        run.ask(NoSession(run.attempt));
      });

      test(
        'when the server restarts, "t1" running still, '
        'then its end is asked again.',
        () {
          final before = run.effects.length;
          run.restart([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.idle,
            ),
          ]);

          expect(
            run.effects.sublist(before),
            contains(const EndTerminal('t1')),
          );
        },
      );

      test(
        'when hc comes back while the server runs, "t1" running still, '
        'then its end is asked again.',
        () {
          final before = run.effects.length;
          run.hcBack([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.idle,
            ),
          ]);

          expect(
            run.effects.sublist(before),
            contains(const EndTerminal('t1')),
          );
        },
      );
    },
  );

  group(
    'Given a new Claude at rest on "t1" on claude-opus-5-6 that has named no session, archived, its minute for a session over,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched()
          ..model = 'claude-opus-5-6'
          ..askAll([
            const Launched(1, 't1'),
            const Reported('t1', AgentState.idle),
            const Archive(),
          ]);
        run.ask(NoSession(run.attempt));
      });

      test(
        'when your settings save another auto-compact window for that model before "t1" ends, '
        'then no `/autocompact` is typed into it.',
        () {
          run
            ..windows = const CompactWindows({'claude-opus-5-6': 600000})
            ..ask(const WindowChanged());

          expect(typingsOf(run, 't1'), isNot(contains(Typing.window)));
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that has named no session, archived, its coordinator\'s compaction owed since, its minute for a session over,',
    () {
      late AgentRun run;

      setUp(() {
        run = unnamedOn('t1')
          ..ask(const Archive())
          ..ask(const CompactNow(by: Asker.agent));
        run.ask(NoSession(run.attempt));
      });

      test(
        'when it rests before "t1" ends, '
        'then no `/compact` is typed into it.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            const Reported('t1', AgentState.idle),
          ]);

          expect(typingsOf(run, 't1'), isNot(contains(Typing.compact)));
        },
      );
    },
  );

  group(
    'Given a Claude whose turn a restart cut, held by Pause all as its try was on its way on "t2", and let go by Resume all,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..restart([])
          ..ask(
            const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
          )
          ..ask(const NextTry());
        run
          ..ask(Launched(run.attempt, 't2'))
          ..ask(Pause(why: PauseCause.pauseAll, by: run.now.add(minute)))
          ..ask(const ProcessEnded('t2', killed: true))
          ..ask(const LetGo());
      });

      test(
        'when Pause all is pulled again before it\'s back, and anything comes for it after, '
        'then its try waits still.',
        () {
          run
            ..ask(Pause(why: PauseCause.pauseAll, by: run.now.add(minute)))
            ..ask(const RoomChanged());

          expect(
            run.record.openInterruption?.interruption.cause,
            InterruptionCause.restart,
          );
        },
      );
    },
  );

  group(
    'Given a session an agent brought in under Pause all, paused where it waited, archived,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.broughtIn(
          ComingIn.onceClosed,
          by: Asker.agent,
          allPaused: true,
        )..ask(const Archive());
      });

      test(
        'when you delete it, '
        'then it no longer reads as starting.',
        () {
          run.ask(const Delete());

          expect(run.phase, AgentPhase.ended);
        },
      );
    },
  );

  group(
    'Given a new Codex on "t1" that hc has told nothing of yet, paused by you, another agent\'s first message come since,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.launched(kind: AgentKind.codex)
          ..ask(const Launched(1, 't1'))
          ..ask(const Pause())
          ..ask(const TheirMessage());
      });

      test(
        'when a turn fails there on its login, and "t1" ends, '
        'then it\'s paused, with no interruption of its own left.',
        () {
          run
            ..ask(
              TurnFailed(
                't1',
                interruptionOf(InterruptionCause.login, machineEpoch),
              ),
            )
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [run.phase, run.record.interruption],
            [AgentPhase.paused, null],
          );
        },
      );
    },
  );

  group(
    'Given a Claude at work on "t1" as Pause all was pulled, compacting large contexts first,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1');
        run.ask(
          Pause(
            why: PauseCause.pauseAll,
            by: run.now.add(minute),
            compactsFirst: true,
          ),
        );
      });

      test(
        'when its minute is over and an event for you is the first thing to come, '
        'then its context is checked at once.',
        () {
          run
            ..pass(minute)
            ..ask(ForYouCame(ForYouKind.values.first, run.now));

          expect(run.effects, contains(CheckPauseCompaction(run.attempt)));
        },
      );
    },
  );

  group('Given a Claude at work on "t1" that waits on your Allow?,', () {
    late AgentRun run;

    setUp(() {
      run = atWorkOn('t1')
        ..ask(const Reported('t1', AgentState.blocked, asks: true));
    });

    test(
      'when you press Pause now, '
      'then its terminal ends as it stands, its stop key never pressed.',
      () {
        run.ask(const Pause(now: true));

        expect([ends(run, 't1'), stopKeysOf(run)], [true, 0]);
      },
    );

    test(
      'when Pause all is pulled, and Pause now after it, '
      'then its terminal ends as it stands, its stop key never pressed.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(Pause(why: PauseCause.pauseAll, by: by))
          ..ask(Pause(why: PauseCause.pauseAll, now: true, by: by));

        expect([ends(run, 't1'), stopKeysOf(run)], [true, 0]);
      },
    );

    test(
      'when you press Pause now, and resume it on "t2", '
      'then it owes the line of its turn, so that it asks again.',
      () {
        run.ask(const Pause(now: true));
        endsInTurn(run, 't1');
        resumesOn(run, 't2');

        expect(run.record.liveTerminal?.owesLine?.turn, isTrue);
      },
    );
  });

  group('Given a Claude at work on "t1" as you pressed Pause now,', () {
    late AgentRun run;

    setUp(() => run = atWorkOn('t1')..ask(const Pause(now: true)));

    test(
      'when it comes to wait on your Allow? before its turn stopped, '
      'then its terminal ends as it stands.',
      () {
        run.ask(const Reported('t1', AgentState.blocked, asks: true));

        expect(ends(run, 't1'), isTrue);
      },
    );
  });
}
