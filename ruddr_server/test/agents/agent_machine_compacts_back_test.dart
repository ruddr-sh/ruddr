import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// An agent brought back more than an hour after its last turn, its context
/// over the threshold (S708; handbrake/p2 C; compaction.md, Each compactor):
/// it compacts before its first turn, whatever paused it and whatever brings
/// it back, and what brought it back goes in after. One back sooner, or with
/// less, comes back as it was. How large it is, and since when, is told as
/// the service tells it ([AgentRun.comesBackLarge]).
void main() {
  const minute = Duration(minutes: 1);

  /// Why each compaction [run] opened ran, its first ask's cause.
  List<CompactionFor> causesOf(AgentRun run) => [
    for (final it in run.record.compactions) it.cause,
  ];

  group(
    'Given a Claude you paused at rest, over the threshold, more than an hour after its last turn,',
    () {
      late AgentRun run;

      setUp(() => run = AgentRun.pausedFrom('t1')..comesBackLarge = true);

      test(
        'when you resume it on "t2", '
        'then its `/compact` goes in, to resume.',
        () {
          resumesOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), causesOf(run)],
            [
              [Typing.compact],
              [CompactionFor.resume],
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", '
        'then its `/compact` goes in, your message waiting.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.held],
            [
              [Typing.compact],
              1,
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", and its compaction is done, '
        'then your message goes in after it.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          compactsOn(run, 't2');
          compactedOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.held]);
        },
      );

      test(
        'when your message resumes it on "t2", and its compaction isn\'t seen within its limit, '
        'then your message goes in then.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          compactsOn(run, 't2');
          run.ask(
            CompactionLate(
              run.record.compactions.single.deadline!.move.attempt,
            ),
          );

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.held]);
        },
      );

      test(
        'when your message resumes it on "t2", and you write another as it compacts, '
        'then both wait behind its compaction.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          compactsOn(run, 't2');
          run.ask(const YourMessage());

          expect(
            [typingsOf(run, 't2'), run.record.held],
            [
              [Typing.compact],
              2,
            ],
          );
        },
      );

      test(
        'when another agent\'s message resumes it on "t2", '
        'then its `/compact` goes in, that message waiting.',
        () {
          run.ask(const TheirMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.held],
            [
              [Typing.compact],
              1,
            ],
          );
        },
      );

      test(
        'when a unit resumes it on "t2", '
        'then its `/compact` goes in first.',
        () {
          run.ask(const Resume(why: ResumeCause.unit));
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );

      test(
        'when your message resumes it on "t2", its subscription out of room, '
        'then your message goes in, to meet that limit, no `/compact` waiting for room.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const YourMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.compaction],
            [
              [Typing.held],
              null,
            ],
          );
        },
      );

      test(
        'when you resume it on "t2", you type in its terminal before its `/compact` is in, and its subscription runs out of room, '
        'then nothing goes in beside your turn.',
        () {
          resumesOn(run, 't2');
          run
            ..ask(const Reported('t2', AgentState.working))
            ..ask(NotTyped('t2', ask: run.lastAsk, waits: false))
            ..subscriptionOut = true
            ..ask(const RoomChanged());

          expect(
            [typingsOf(run, 't2'), run.record.compactions.single.phase],
            [
              [Typing.compact],
              CompactionPhase.owed,
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", hc refuses its `/compact`, and two minutes pass, '
        'then your message goes in.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          run
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..pass(AgentMachine.roleCompactWithin)
            ..ask(run.record.compactions.single.deadline!.move);

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.held]);
        },
      );

      test(
        'when your message resumes it on "t2", hc refuses its `/compact`, and it\'s ready again within two minutes, '
        'then its `/compact` goes in again, your message waiting.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          run
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..ask(const Reported('t2', AgentState.idle));

          expect(
            [typingsOf(run, 't2'), run.record.held],
            [
              [Typing.compact, Typing.compact],
              1,
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", you ask Compact now, hc refuses its `/compact`, and two minutes pass, '
        'then your message goes in, your compaction waiting for its rest.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          run
            ..ask(const CompactNow())
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..pass(AgentMachine.roleCompactWithin)
            ..ask(run.record.compactions.single.deadline!.move);

          expect(
            [typingsOf(run, 't2'), run.record.compaction?.cause],
            [
              [Typing.compact, Typing.held],
              CompactionFor.you,
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", hc refuses its `/compact`, and you turn its chat\'s compaction switch off, '
        'then your message goes in at once.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          run
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..compacts = false
            ..compactionOff = true
            ..ask(const TeamMoved());

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.held]);
        },
      );

      test(
        'when you resume it on "t2" and pause it as it compacts, a minute at most, and resume it on "t3" after, '
        'then its `/compact` goes in on "t3" too, the one cut there not done.',
        () {
          resumesOn(run, 't2');
          compactsOn(run, 't2');
          final by = run.now.add(minute);
          run
            ..ask(Pause(by: by))
            ..ask(PauseDue(by));
          endsAtRest(run, 't2');
          resumesOn(run, 't3');

          expect(typingsOf(run, 't3'), [Typing.compact]);
        },
      );

      test(
        'when your message resumes it on "t2", and the server restarts as it compacts, '
        'then your message goes in once its compaction is done, never before.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          compactsOn(run, 't2');
          run.restart([
            HcTerminal(
              't2',
              attempt: run.record.liveTerminal!.label,
              createdAt: machineEpoch,
              status: AgentState.working,
            ),
          ]);
          final waits = typingsOf(run, 't2');
          compactedOn(run, 't2');

          expect(
            [waits, typingsOf(run, 't2')],
            [
              [Typing.compact],
              [Typing.compact, Typing.held],
            ],
          );
        },
      );

      test(
        'when you start it fresh on "t2", '
        'then nothing goes in: its new session has nothing to compact.',
        () {
          run.ask(const StartFresh());
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude you paused at rest, over the threshold, 20 minutes after its last turn,',
    () {
      late AgentRun run;

      setUp(() => run = AgentRun.pausedFrom('t1')..comesBackLarge = false);

      test(
        'when you resume it on "t2", '
        'then nothing goes in: it comes back as it was.',
        () {
          resumesOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );

      test(
        'when your message resumes it on "t2", '
        'then your message goes in at once.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.held]);
        },
      );
    },
  );

  group(
    'Given a Claude Pause all paused with `sleep 300` left running, over the threshold, more than an hour after its last turn,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom(
          't1',
          why: PauseCause.pauseAll,
          leftRunning: 'sleep 300',
        )..comesBackLarge = true;
      });

      test(
        'when Resume all brings it back on "t2", '
        'then its `/compact` goes in first.',
        () {
          run
            ..ask(const LetGo())
            ..ask(const Resume(why: ResumeCause.all));
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );
    },
  );

  group(
    'Given a Claude the weekly pause paused, over the threshold, more than an hour after its last turn,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', why: PauseCause.weekly)
          ..comesBackLarge = true;
      });

      test(
        'when its routine\'s run brings it back on "t2", '
        'then its `/compact` goes in first.',
        () {
          run.ask(const Resume(why: ResumeCause.routine));
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );
    },
  );

  group(
    'Given a Claude paused in its turn, `sleep 600` cut with it, over the threshold, more than an hour ago,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1');
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(PauseDue(by));
        endsInTurn(run, 't1', calls: {'2026-11-21T09:00:00.000Z sleep 600'});
        run.comesBackLarge = true;
      });

      test(
        'when your message resumes it on "t2", '
        'then its `/compact` goes in, its line and your message waiting.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.liveTerminal?.owesLine?.turn],
            [
              [Typing.compact],
              true,
            ],
          );
        },
      );

      test(
        'when your message resumes it on "t2", and its compaction is done, '
        'then its line goes in next, then your message.',
        () {
          run.ask(const YourMessage());
          upOn(run, 't2');
          compactsOn(run, 't2');
          compactedOn(run, 't2');
          run.askAll([
            Typed('t2', ask: run.lastAsk),
            LaneAnswered('t2', ask: run.lastAsk),
          ]);

          expect(typingsOf(run, 't2'), [
            Typing.compact,
            Typing.resumeNote,
            Typing.held,
          ]);
        },
      );

      test(
        'when your message resumes it on "t2", its subscription out of room, '
        'then its line goes in, to meet that limit, your message behind it.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const YourMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.held],
            [
              [Typing.resumeNote],
              1,
            ],
          );
        },
      );

      test(
        'when you resume it on "t2", and hc refuses its `/compact` for two minutes, '
        'then its line goes in.',
        () {
          resumesOn(run, 't2');
          run
            ..ask(NotTyped('t2', ask: run.lastAsk))
            ..pass(AgentMachine.roleCompactWithin)
            ..ask(run.record.compactions.single.deadline!.move);

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.resumeNote]);
        },
      );

      test(
        'when you resume it on "t2", hc refuses its `/compact`, and you pause it and resume it on "t3", '
        'then its `/compact` goes in there, its line waiting still.',
        () {
          resumesOn(run, 't2');
          run.ask(NotTyped('t2', ask: run.lastAsk));
          final by = run.now.add(minute);
          run
            ..ask(Pause(by: by))
            ..pass(minute)
            ..ask(PauseDue(by));
          endsAtRest(run, 't2');
          resumesOn(run, 't3');

          expect(
            [typingsOf(run, 't3'), run.record.liveTerminal?.owesLine?.turn],
            [
              [Typing.compact],
              true,
            ],
          );
        },
      );

      test(
        'when you resume it on "t2" and pause it as it compacts, and resume it on "t3" within the hour, '
        'then its line goes in there, told of `sleep 600` still.',
        () {
          resumesOn(run, 't2');
          compactsOn(run, 't2');
          final by = run.now.add(minute);
          run
            ..ask(Pause(by: by))
            ..ask(PauseDue(by));
          endsAtRest(run, 't2');
          run.comesBackLarge = false;
          resumesOn(run, 't3');

          expect(
            [
              typingsOf(run, 't3'),
              run.record.liveTerminal?.owesLine?.commands,
            ],
            [
              [Typing.resumeNote],
              {'2026-11-21T09:00:00.000Z sleep 600'},
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude paused before your Compact now went in, 20 minutes after its last turn,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const CompactNow());
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(PauseDue(by));
        endsAtRest(run, 't1');
        run.comesBackLarge = false;
      });

      test(
        'when your message resumes it on "t2", its subscription out of room, '
        'then your message goes in, to meet that limit, your compaction waiting for room.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const YourMessage());
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.compaction?.cause],
            [
              [Typing.held],
              CompactionFor.you,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude whose turn a pause cut, your Compact now kept through it, over the threshold, more than an hour ago,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const CompactNow());
        final by = run.now.add(minute);
        run
          ..ask(Pause(by: by))
          ..ask(PauseDue(by));
        endsInTurn(run, 't1');
        run.comesBackLarge = true;
      });

      test(
        'when you resume it on "t2", its subscription out of room, '
        'then its line goes in, your compaction waiting for room.',
        () {
          run.subscriptionOut = true;
          resumesOn(run, 't2');

          expect(
            [
              typingsOf(run, 't2'),
              run.record.compactions.last.cause,
              run.record.compactions.last.open,
            ],
            [
              [Typing.resumeNote],
              CompactionFor.you,
              true,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude its usage limit stopped, over the threshold, the PC restarted since, more than an hour after its last turn,',
    () {
      late AgentRun run;

      setUp(() {
        run =
            AgentRun.interruptedOn(
                't1',
                interruptionOf(InterruptionCause.usageLimit, machineEpoch),
              )
              ..ask(const TerminalLost('t1'))
              ..ask(
                const TranscriptsRead(lost: 't1', atRest: true, forLoss: true),
              )
              ..comesBackLarge = true;
      });

      test(
        'when its try brings it back on "t2", its subscription out of room still, '
        'then its line goes in, to meet that limit.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const NextTry());
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.resumeNote]);
        },
      );
    },
  );

  group(
    'Given a Claude its usage limit stopped, over the threshold, which Pause all took and held for more than an hour,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.interruptedOn(
          't1',
          interruptionOf(InterruptionCause.usageLimit, machineEpoch),
        );
        run.ask(const Pause(why: PauseCause.pauseAll));
        endsAtRest(run, 't1');
        run.comesBackLarge = true;
      });

      test(
        'when Resume all brings it back on "t2", its subscription out of room still, '
        'then its line goes in, to meet that limit, no `/compact` waiting for room.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const LetGo())
            ..ask(const Resume(why: ResumeCause.all));
          upOn(run, 't2');

          expect(
            [typingsOf(run, 't2'), run.record.compaction],
            [
              [Typing.resumeNote],
              null,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude back on "t2" after more than an hour, whose `/compact` meets its usage limit, your message waiting,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..comesBackLarge = true
          ..ask(const YourMessage());
        upOn(run, 't2');
        compactsOn(run, 't2');
        run
          ..subscriptionOut = true
          ..ask(const LimitMet());
      });

      test(
        'when its limit\'s question is answered, and it rests, '
        'then your message goes in, to meet that limit, never waiting for room.',
        () {
          run.ask(const Reported('t2', AgentState.idle));

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.held]);
        },
      );

      group('and that limit\'s interruption open,', () {
        setUp(
          () => run.ask(
            TurnFailed(
              't2',
              interruptionOf(InterruptionCause.usageLimit, run.now),
            ),
          ),
        );

        test(
          'when it rests there, '
          'then its compaction waits for that interruption\'s try.',
          () {
            run.ask(const Reported('t2', AgentState.idle));

            expect(
              [typingsOf(run, 't2'), run.record.compactions.single.phase],
              [
                [Typing.compact],
                CompactionPhase.owed,
              ],
            );
          },
        );

        test(
          'when it rests there, and its try brings it back on "t3", a subscription with room, '
          'then its `/compact` goes in there first.',
          () {
            run
              ..ask(const Reported('t2', AgentState.idle))
              ..ask(const NextTry(restart: true))
              ..ask(const ProcessEnded('t2', killed: true))
              ..subscriptionOut = false;
            upOn(run, 't3');

            expect(typingsOf(run, 't3'), [Typing.compact]);
          },
        );
      });
    },
  );

  group(
    'Given a Claude whose turn this PC\'s restart cut, over the threshold, more than an hour after its last request,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')..ask(const TerminalLost('t1'));
        run
          ..ask(
            const TranscriptsRead(lost: 't1', atRest: false, forLoss: true),
          )
          ..comesBackLarge = true;
      });

      test(
        'when its try brings it back on "t2", '
        'then its `/compact` goes in first.',
        () {
          run.ask(const NextTry());
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );

      test(
        'when its try brings it back on "t2", its subscription out of room by then, '
        'then it\'s told to go on with its turn at once, to meet that limit.',
        () {
          run
            ..subscriptionOut = true
            ..ask(const NextTry());
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.resumeNote]);
        },
      );

      test(
        'when its try brings it back on "t2", and its compaction is done, '
        'then it\'s told to go on with its turn.',
        () {
          run.ask(const NextTry());
          upOn(run, 't2');
          compactsOn(run, 't2');
          compactedOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact, Typing.resumeNote]);
        },
      );

      test(
        'when its try brings it back on "t2", its `/compact` meets its usage limit there, and that limit\'s try brings it back on "t3", where its compaction is done, '
        'then it\'s told there to go on with its turn.',
        () {
          run.ask(const NextTry());
          upOn(run, 't2');
          compactsOn(run, 't2');
          run
            ..subscriptionOut = true
            ..ask(const LimitMet())
            ..ask(
              TurnFailed(
                't2',
                interruptionOf(InterruptionCause.usageLimit, run.now),
              ),
            )
            ..ask(const Reported('t2', AgentState.idle))
            ..ask(const NextTry(restart: true))
            ..ask(const ProcessEnded('t2', killed: true))
            ..subscriptionOut = false;
          upOn(run, 't3');
          compactsOn(run, 't3');
          compactedOn(run, 't3');

          expect(typingsOf(run, 't3'), [Typing.compact, Typing.resumeNote]);
        },
      );
    },
  );

  group(
    'Given a Claude you paused, over the threshold, more than an hour after its last turn, its chat\'s compaction switch turned off by you,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1')
          ..comesBackLarge = true
          ..compacts = false
          ..compactionOff = true;
      });

      test(
        'when you resume it on "t2", '
        'then nothing goes in, no compaction asked.',
        () {
          resumesOn(run, 't2');

          expect([typingsOf(run, 't2'), causesOf(run)], [isEmpty, isEmpty]);
        },
      );
    },
  );

  group(
    'Given a Codex you paused, over the threshold, more than an hour after its last turn, the idle rule off by its default,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.pausedFrom('t1', kind: AgentKind.codex)
          ..comesBackLarge = true
          ..compacts = false;
      });

      test(
        'when you resume it on "t2", '
        'then its `/compact` goes in first.',
        () {
          resumesOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );
    },
  );

  group(
    'Given a Claude compacted by your Compact now at the end of its work, then paused, its context read over the threshold still,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow());
        compactsOn(run, 't1');
        compactedOn(run, 't1');
        run.ask(Pause(by: run.now.add(minute)));
        endsAtRest(run, 't1');
        run.comesBackLarge = true;
      });

      test(
        'when you resume it on "t2", '
        'then nothing goes in: it had no turn since.',
        () {
          resumesOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );

  group(
    'Given a Claude at rest on "t1", over the threshold, more than an hour after its last turn,',
    () {
      late AgentRun run;

      setUp(() => run = AgentRun.restingOn('t1')..comesBackLarge = true);

      test(
        'when Ruddr relaunches it on "t2" for its role, which nobody paused, '
        'then nothing goes in: the idle rule has it.',
        () {
          run
            ..ask(const TakeRole('reviewer'))
            ..ask(const ProcessEnded('t1', killed: true));
          upOn(run, 't2');

          expect(typingsOf(run, 't2'), isEmpty);
        },
      );
    },
  );
}
