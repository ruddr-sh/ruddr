import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// A Pause all pulled with Compact large contexts first (S708; handbrake/p2 C;
/// SPEC §21): one over the threshold finishes its step as every other, then
/// compacts, then stops, with no limit but Pause now, and goes on from where
/// it was stopped. No other pause compacts, but the weekly one. hc, its
/// transcript and its row's context are told as the service tells them.
void main() {
  const minute = Duration(minutes: 1);
  const second = Duration(seconds: 1);

  /// Pause all, a minute at most, compacting large contexts first, pulled now
  /// in [run].
  Pause compactingFirst(AgentRun run) => Pause(
    why: PauseCause.pauseAll,
    by: run.now.add(minute),
    compactsFirst: true,
  );

  /// Pause now on it, a minute from now at most.
  Pause hurrying(AgentRun run) =>
      Pause(why: PauseCause.pauseAll, now: true, by: run.now.add(minute));

  group(
    'Given a Claude running `sleep 600` in its turn on "t1", its Pause all compacting large contexts first,',
    () {
      late AgentRun run;
      late DateTime by;

      setUp(() {
        run = atWorkOn('t1');
        by = run.now.add(minute);
        run.ask(compactingFirst(run));
      });

      test(
        'when that command\'s result is in and its context is under the threshold, '
        'then its terminal is ended, nothing typed first.',
        () {
          run
            ..ask(PauseStepOver(run.attempt))
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when that command\'s result is in and its context is over the threshold, '
        'then its turn is stopped there, its terminal up.',
        () {
          run
            ..ask(PauseStepOver(run.attempt))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [
              run.effects.contains(CutTurn(run.attempt, 't1')),
              ends(run, 't1'),
            ],
            [true, false],
          );
        },
      );

      test(
        'when its minute is over in that command still, its context over the threshold, '
        'then its turn is stopped there, its terminal up.',
        () {
          run
            ..pass(minute)
            ..ask(PauseDue(by))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [
              run.effects.contains(CutTurn(run.attempt, 't1')),
              ends(run, 't1'),
            ],
            [true, false],
          );
        },
      );

      test(
        'when its minute is over in that command still, its context under the threshold, '
        'then its terminal is ended, the command with it.',
        () {
          run
            ..pass(minute)
            ..ask(PauseDue(by))
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(ends(run, 't1'), true);
        },
      );

      test(
        'when it waits on your Allow? as its minute is over, its context over the threshold, '
        'then its terminal is ended, uncompacted.',
        () {
          run
            ..ask(const Reported('t1', AgentState.blocked, asks: true))
            ..pass(minute)
            ..ask(PauseDue(by))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when Pause now takes it 30 seconds later, '
        'then it has a minute from that press.',
        () {
          run.pass(const Duration(seconds: 30));
          final pressed = run.now;
          run.ask(hurrying(run));

          expect(run.record.openPause?.by, pressed.add(minute));
        },
      );

      test(
        'when Pause now takes it in that command, '
        'then its turn is interrupted, and it compacts nothing at its end.',
        () {
          run
            ..ask(hurrying(run))
            ..pass(const Duration(seconds: 1))
            ..askAll([
              TurnEnded('t1', at: run.now),
              const Reported('t1', AgentState.idle),
            ]);

          expect(
            [
              run.effects.contains(const Interrupt('t1')),
              ends(run, 't1'),
              typingsOf(run, 't1'),
            ],
            [true, true, isEmpty],
          );
        },
      );
    },
  );

  group(
    'Given a Claude running a command on "t1", in the turn your message began, its Pause all compacting large contexts first,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1');
        run
          ..askAll([
            TurnBegan('t1', at: run.now, yours: true),
            Typed('t1', at: run.now),
            const Reported('t1', AgentState.working),
          ])
          ..ask(compactingFirst(run));
      });

      test(
        'when its turn ends, and another message of yours begins the next as its context is read, '
        'then its terminal stays up for it.',
        () {
          run
            ..pass(const Duration(seconds: 1))
            ..askAll([
              TurnEnded('t1', at: run.now),
              TurnBegan('t1', at: run.now, yours: true),
            ])
            ..ask(PauseCompacts(run.attempt, compacts: false));

          expect(ends(run, 't1'), false);
        },
      );
    },
  );

  group(
    'Given a Claude over the threshold in its turn on "t1", its chat\'s compaction switch turned off by you,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1')
          ..compacts = false
          ..compactionOff = true;
      });

      test(
        'when a Pause all compacting large contexts first is pulled, and its step is over, '
        'then its terminal is ended, uncompacted.',
        () {
          run
            ..ask(compactingFirst(run))
            ..ask(PauseStepOver(run.attempt))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );
    },
  );

  group(
    'Given a Codex at rest on "t1" with `sleep 300` left running, over the threshold, whose idle rule is off by default,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn(
          't1',
          kind: AgentKind.codex,
          leftRunning: 'sleep 300',
        )..compacts = false;
      });

      test(
        'when a Pause all compacting large contexts first is pulled, '
        'then its `/compact` goes in, its terminal up.',
        () {
          run
            ..ask(compactingFirst(run))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [typingsOf(run, 't1'), ends(run, 't1')],
            [
              [Typing.compact],
              false,
            ],
          );
        },
      );
    },
  );

  test(
    'Given a Claude your Compact now compacts on "t1", a Pause all compacting large contexts first pulled since, '
    'when Pause now takes it, '
    'then its terminal is ended there, no key pressed.',
    () {
      final run = AgentRun.restingOn('t1')..ask(const CompactNow());
      compactsOn(run, 't1');
      run
        ..ask(compactingFirst(run))
        ..ask(hurrying(run));

      expect(
        [ends(run, 't1'), run.effects.contains(const Interrupt('t1'))],
        [true, false],
      );
    },
  );

  group(
    'Given a Claude whose turn its Pause all stops at `sleep 600`, on "t1", to compact it first,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1');
        final by = run.now.add(minute);
        run
          ..ask(compactingFirst(run))
          ..pass(minute)
          ..ask(PauseDue(by))
          ..ask(PauseCompacts(run.attempt, compacts: true));
      });

      test(
        'when that turn stopped, hc saying it rests, '
        'then its `/compact` goes in.',
        () {
          stopsTurnOf(run, 't1');

          expect(
            [typingsOf(run, 't1'), ends(run, 't1')],
            [
              [Typing.compact],
              false,
            ],
          );
        },
      );

      test(
        'when its stop key stopped nothing, '
        'then its terminal is ended, uncompacted.',
        () {
          run.ask(TurnCut(run.attempt, stopped: false));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when its key stopped it, and hc says it works still, '
        'then no second key goes in.',
        () {
          run.effects.clear();
          run
            ..ask(TurnCut(run.attempt, stopped: true))
            ..ask(const TeamMoved());

          expect(run.effects.whereType<CutTurn>(), isEmpty);
        },
      );

      test(
        'when its key stopped it, and what its queue held begins a turn of its own, '
        'then that one is stopped too.',
        () {
          run
            ..effects.clear()
            ..ask(TurnCut(run.attempt, stopped: true))
            ..ask(TurnBegan('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.working));

          expect(run.effects.whereType<CutTurn>(), hasLength(1));
        },
      );

      test(
        'when its key stopped it, and what its queue held begins a turn at once, hc saying it works all along, '
        'then that one is stopped too.',
        () {
          run
            ..effects.clear()
            ..ask(const Queued('t1', queued: true))
            ..pass(second)
            ..ask(TurnEnded('t1', at: run.now))
            ..ask(TurnCut(run.attempt, stopped: true))
            ..pass(second)
            ..ask(TurnBegan('t1', at: run.now))
            ..ask(const Queued('t1', queued: false));

          expect(run.effects.whereType<CutTurn>(), hasLength(1));
        },
      );

      test(
        'when its first step runs on for a minute more, no key pressed, '
        'then its server is to stop it there, its terminal up.',
        () {
          run
            ..pass(minute)
            ..ask(PauseDue(run.now));

          expect(
            [run.record.openPause?.cutLate, ends(run, 't1')],
            [true, false],
          );
        },
      );

      test(
        'when it took no step in a minute more, and its server presses no key, '
        'then its terminal is ended, uncompacted.',
        () {
          run
            ..pass(minute)
            ..ask(PauseDue(run.now))
            ..ask(TurnCut(run.attempt, stopped: false, pressed: false));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when nothing says it stopped for two minutes more, '
        'then its terminal is ended, uncompacted.',
        () {
          run
            ..pass(minute)
            ..ask(PauseDue(run.now))
            ..pass(minute)
            ..ask(PauseDue(run.now));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when its key stopped it, and the turn its queue begins next runs on for a minute, '
        'then that one\'s terminal is up still.',
        () {
          run
            ..ask(TurnCut(run.attempt, stopped: true))
            ..ask(TurnBegan('t1', at: run.now))
            ..ask(const Reported('t1', AgentState.working))
            ..pass(minute)
            ..ask(PauseDue(run.now));

          expect(
            [run.record.openPause?.cutLate, ends(run, 't1')],
            [true, false],
          );
        },
      );

      test(
        'when that turn ends by itself, its key not answered yet, '
        'then no `/compact` goes in under that key.',
        () {
          run.askAll([
            TurnEnded('t1', at: run.now),
            const Reported('t1', AgentState.idle),
          ]);

          expect(typingsOf(run, 't1'), isEmpty);
        },
      );

      test(
        'when that turn ends by itself, no key pressed, and it compacts, is paused, and you resume it on "t2", '
        'then nothing tells it to go on.',
        () {
          run
            ..askAll([
              TurnEnded('t1', at: run.now),
              const Reported('t1', AgentState.idle),
            ])
            ..ask(TurnCut(run.attempt, stopped: true, pressed: false));
          compactsOn(run, 't1');
          compactedOn(run, 't1');
          endsAtRest(run, 't1');
          resumesOn(run, 't2');

          expect(
            [typingsOf(run, 't1'), typingsOf(run, 't2')],
            [
              [Typing.compact],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when its key stopped it, and hc says it works still a minute later, '
        'then its terminal is ended, uncompacted.',
        () {
          run
            ..ask(TurnCut(run.attempt, stopped: true))
            ..pass(minute)
            ..ask(PauseDue(run.now));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when the server restarts before its key\'s answer, "t1" at work still, '
        'then its turn is stopped again once its context is read.',
        () {
          run
            ..effects.clear()
            ..restart([
              HcTerminal(
                't1',
                attempt: 1,
                createdAt: machineEpoch,
                status: AgentState.working,
              ),
            ])
            ..pass(minute)
            ..ask(PauseDue(run.now))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(run.effects.whereType<CutTurn>(), hasLength(1));
        },
      );
    },
  );

  group(
    'Given a Claude stopped at `sleep 600` in its turn on "t1" by its Pause all, its `/compact` under way,',
    () {
      late AgentRun run;

      setUp(() {
        run = atWorkOn('t1');
        final by = run.now.add(minute);
        run
          ..ask(compactingFirst(run))
          ..pass(minute)
          ..ask(PauseDue(by))
          ..ask(PauseCompacts(run.attempt, compacts: true));
        stopsTurnOf(run, 't1', calls: {'2026-11-21T09:00:00.000Z sleep 600'});
        compactsOn(run, 't1');
      });

      test(
        'when it compacts for three minutes more, '
        'then its terminal is up still.',
        () {
          run
            ..pass(const Duration(minutes: 3))
            ..ask(PauseDue(run.now));

          expect(ends(run, 't1'), false);
        },
      );

      test(
        'when its compaction is done, '
        'then its terminal is ended, one `/compact` typed.',
        () {
          compactedOn(run, 't1');

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [
              true,
              [Typing.compact],
            ],
          );
        },
      );

      test(
        'when its compaction\'s line comes past its minute, its summary to be written still, '
        'then its terminal is up until hc says it rests.',
        () {
          run
            ..pass(const Duration(minutes: 2))
            ..ask(Compacted('t1', at: run.now));

          expect(ends(run, 't1'), false);
        },
      );

      test(
        'when Pause now takes it, '
        'then its terminal is ended there, its compaction not done.',
        () {
          run
            ..ask(hurrying(run))
            ..ask(const ProcessEnded('t1', killed: true));

          expect(
            [ends(run, 't1'), run.record.compactions.single.phase],
            [true, CompactionPhase.refused],
          );
        },
      );

      test(
        'when the server restarts, "t1" compacting still, and its compaction is done, '
        'then its terminal is ended then, one `/compact` typed.',
        () {
          run.restart([
            HcTerminal(
              't1',
              attempt: 1,
              createdAt: machineEpoch,
              status: AgentState.working,
            ),
          ]);
          final upMeanwhile = !ends(run, 't1');
          compactedOn(run, 't1');

          expect(
            [upMeanwhile, ends(run, 't1'), typingsOf(run, 't1')],
            [
              true,
              true,
              [Typing.compact],
            ],
          );
        },
      );

      test(
        'when it\'s done and paused, and you resume it on "t2", '
        'then one line goes in there, telling it it was paused in its turn, `sleep 600` with it.',
        () {
          compactedOn(run, 't1');
          endsAtRest(run, 't1');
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

      test(
        'when it\'s done and paused, its transcript telling the turn its key stopped as one that ended by itself, as Grok\'s does, and Resume all lets go of it, '
        'then it\'s to come back.',
        () {
          compactedOn(run, 't1');
          run
            ..ask(const ProcessEnded('t1', killed: true))
            ..ask(
              const TranscriptsRead(
                lost: 't1',
                atRest: true,
                endedIn: TranscriptPlace(AgentRun.transcript, 8000),
                forLoss: true,
              ),
            )
            ..ask(const LetGo());

          expect(run.record.comingBack, isTrue);
        },
      );

      test(
        'when Resume all calls it off, '
        'then it stops at once and comes back on "t2", told to go on with its turn.',
        () {
          run.ask(const Resume(why: ResumeCause.all));
          endsAtRest(run, 't1');
          upOn(run, 't2');

          expect(
            [
              ends(run, 't1'),
              typingsOf(run, 't2'),
              run.record.liveTerminal?.owesLine?.turn,
            ],
            [
              true,
              [Typing.resumeNote],
              true,
            ],
          );
        },
      );
    },
  );

  group(
    'Given a Claude at rest on "t1" with `sleep 300` left running, over the threshold,',
    () {
      late AgentRun run;

      setUp(() => run = AgentRun.restingOn('t1', leftRunning: 'sleep 300'));

      test(
        'when a Pause all compacting large contexts first is pulled, '
        'then its `/compact` goes in at once, no turn stopped for it.',
        () {
          run
            ..ask(compactingFirst(run))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [typingsOf(run, 't1'), run.effects.whereType<CutTurn>()],
            [
              [Typing.compact],
              isEmpty,
            ],
          );
        },
      );

      test(
        'when Pause all is held, compacting nobody, '
        'then its terminal is ended at once, nothing typed.',
        () {
          run.ask(Pause(why: PauseCause.pauseAll, by: run.now.add(minute)));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when you pause its chat, '
        'then its terminal is ended at once, nothing typed.',
        () {
          run.ask(Pause(by: run.now.add(minute)));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when its coordinator\'s pause takes it, '
        'then its terminal is ended at once, nothing typed.',
        () {
          run.ask(Pause(why: PauseCause.team, by: run.now.add(minute)));

          expect(
            [ends(run, 't1'), typingsOf(run, 't1')],
            [true, isEmpty],
          );
        },
      );

      test(
        'when the weekly pause takes it, '
        'then its `/compact` goes in first.',
        () {
          run
            ..ask(const Pause(why: PauseCause.weekly))
            ..ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [typingsOf(run, 't1'), ends(run, 't1')],
            [
              [Typing.compact],
              false,
            ],
          );
        },
      );
    },
  );

  group('Given a Claude at rest on "t1", its `/compact` in for you,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')
        ..hadTurn = true
        ..ask(const CompactNow());
      compactsOn(run, 't1');
    });

    test(
      'when a Pause all compacting large contexts first is pulled, and its minute is over, '
      'then its terminal is up still.',
      () {
        final by = run.now.add(minute);
        run
          ..ask(compactingFirst(run))
          ..ask(PauseDue(by));

        expect(ends(run, 't1'), false);
      },
    );

    test(
      'when a Pause all compacting large contexts first is pulled, and that compaction is done, '
      'then its terminal is ended, no second `/compact` typed.',
      () {
        run.ask(compactingFirst(run));
        compactedOn(run, 't1');
        run.ask(PauseCompacts(run.attempt, compacts: true));

        expect(
          [ends(run, 't1'), typingsOf(run, 't1')],
          [
            true,
            [Typing.compact],
          ],
        );
      },
    );

    test(
      'when Pause now takes it, '
      'then its terminal is ended there, its compaction not done.',
      () {
        run
          ..ask(hurrying(run))
          ..ask(const ProcessEnded('t1', killed: true));

        expect(
          [ends(run, 't1'), run.record.compactions.single.phase],
          [true, CompactionPhase.refused],
        );
      },
    );
  });
}
