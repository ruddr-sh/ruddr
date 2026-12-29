import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Every compaction is one ask of its agent's record (S190; compaction.md):
/// it goes in at rest, where a turn's background shells may run, joins one
/// open, ends on any proof or its limit, is kept through a pause, and ends
/// with its agent; a relaunch still waits for the shells, and the switch
/// off stops what Ruddr starts on its own.
void main() {
  /// The `/compact`s [run] asked, in order.
  List<TypeIn> compactsOf(AgentRun run) => [
    for (final it in run.effects.whereType<TypeIn>())
      if (it.what == Typing.compact) it,
  ];

  /// The causes of [run]'s compactions' asks, each compaction's in order.
  List<List<CompactionFor>> asksOf(AgentRun run) => [
    for (final it in run.record.compactions)
      [for (final ask in it.asks) ask.cause],
  ];

  group(
    'Given an agent on "t1" whose turn ended with two background shells running, hc saying working with them,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const TurnEnded('t1'),
            const Reported('t1', AgentState.working, shells: true),
          ]);
      });

      test(
        'when the idle rule asks to compact it, '
        'then its /compact goes in at once, the shells running.',
        () {
          run.ask(const IdleCompact());

          expect(compactsOf(run), [
            TypeIn('t1', Typing.compact, ask: run.lastAsk),
          ]);
        },
      );

      test(
        'when a new CLI asks to relaunch it, '
        'then it waits for its shells: its terminal doesn\'t end.',
        () {
          run.ask(const Relaunch(RelaunchCause.newCli));

          expect(
            [run.record.stand, run.effects.whereType<EndTerminal>()],
            [const Running(), isEmpty],
          );
        },
      );

      test(
        'when a new CLI asks to relaunch it and hc then says idle, its shells done, '
        'then it relaunches.',
        () {
          run.askAll([
            const Relaunch(RelaunchCause.newCli),
            const Reported('t1', AgentState.idle),
          ]);

          expect(run.effects.whereType<EndTerminal>(), [
            const EndTerminal('t1'),
          ]);
        },
      );
    },
  );

  group('Given a Codex agent working on "t1", its long command running,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.workingOn('t1', kind: AgentKind.codex);
    });

    test('when a unit asks to compact it for S163 and its turn then ends, '
        'then its /compact waits for that end, and goes in at it.', () {
      run.ask(const UnitCompact('S163'));
      final whileWorking = compactsOf(run).length;
      run.askAll([
        const TurnEnded('t1'),
        const Reported('t1', AgentState.idle),
      ]);

      expect(
        [whileWorking, compactsOf(run)],
        [
          0,
          [TypeIn('t1', Typing.compact, ask: run.lastAsk)],
        ],
      );
    });

    // Its turn began after the stretch the idle rule was timed from: the
    // stretch ended (compaction.md, Each compactor).
    test('when the idle rule asks to compact it, '
        'then it refuses, its stretch ended, and nothing is typed.', () {
      final asked = run.ask(const IdleCompact());

      expect(
        [asked, run.record.compactions, compactsOf(run)],
        [
          isA<Refused>(),
          isEmpty,
          isEmpty,
        ],
      );
    });
  });

  group(
    'Given an agent on "t1" whose turn ended, an Allow? of its waiting, its idle rule\'s compaction owed,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const TurnEnded('t1'),
            const Reported('t1', AgentState.blocked, asks: true),
            const IdleCompact(),
          ]);
      });

      test('when a unit asks to compact it for S163, '
          'then one compaction answers both, the idle rule\'s first.', () {
        run.ask(const UnitCompact('S163'));

        expect(asksOf(run), [
          [CompactionFor.idle, CompactionFor.unit],
        ]);
      });

      test(
        'when your typing in its terminal starts a new turn, '
        'then its ask ends with its stretch, never typed.',
        () {
          run.askAll([
            const Typed('t1'),
            const Reported('t1', AgentState.idle),
          ]);

          expect(
            [run.record.compactions.single.phase, compactsOf(run)],
            [CompactionPhase.skipped, isEmpty],
          );
        },
      );

      test(
        'when Pause all takes it, compacting it once the Allow? is answered, '
        'then the pause\'s /compact answers both, the idle rule\'s first.',
        () {
          run.askAll([
            const Pause(why: PauseCause.pauseAll, compactsFirst: true),
            const Reported('t1', AgentState.idle),
          ]);
          run.ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [
              asksOf(run),
              run.record.compactions.single.cause,
              compactsOf(run),
            ],
            [
              [
                [CompactionFor.idle, CompactionFor.pause],
              ],
              CompactionFor.idle,
              [TypeIn('t1', Typing.compact, ask: run.lastAsk)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" whose chat\'s compaction switch is off,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..compacts = false;
      });

      test('when the idle rule asks to compact it, '
          'then it refuses, and nothing is typed.', () {
        final asked = run.ask(const IdleCompact());

        expect([asked, compactsOf(run)], [isA<Refused>(), isEmpty]);
      });

      test('when a unit asks to compact it for S163, '
          'then it refuses, and nothing is typed.', () {
        final asked = run.ask(const UnitCompact('S163'));

        expect([asked, compactsOf(run)], [isA<Refused>(), isEmpty]);
      });

      test('when you pick opus high, '
          'then its pick goes in with no compaction first.', () {
        run.hadTurn = true;

        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));

        expect(
          [compactsOf(run), run.effects.whereType<TypeIn>().last.what],
          [isEmpty, Typing.pick],
        );
      });

      test('when you compact it now, '
          'then its /compact goes in.', () {
        run.ask(const CompactNow());

        expect(compactsOf(run), [
          TypeIn('t1', Typing.compact, ask: run.lastAsk),
        ]);
      });

      test('when its coordinator compacts it, '
          'then its /compact goes in.', () {
        run.ask(const CompactNow(by: Asker.agent));

        expect(compactsOf(run), [
          TypeIn('t1', Typing.compact, ask: run.lastAsk),
        ]);
      });
    },
  );

  group(
    'Given an agent working on "t1" whose unit\'s compaction for S163 is owed, when its chat\'s switch is turned off,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const UnitCompact('S163'));
        run.compacts = false;
        run.askAll([
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
        ]);
      });

      test('then its compaction ends at its rest, never typed.', () {
        expect(
          [run.record.compactions.single.phase, compactsOf(run)],
          [CompactionPhase.skipped, isEmpty],
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" whose /compact for a unit, S163, went in,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const UnitCompact('S163'));
        run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
      });

      test('when its limit passes with no proof, '
          'then it isn\'t seen, and the agent rests.', () {
        run.ask(run.record.compaction!.deadline!.move);

        expect(
          [run.record.compactions.single.phase, run.phase],
          [CompactionPhase.notSeen, AgentPhase.resting],
        );
      });

      test('when it works on it and rests, '
          'then it is done, the agent at rest after its work its proof.', () {
        run.askAll([
          const Reported('t1', AgentState.working),
          const Reported('t1', AgentState.idle),
        ]);

        expect(run.record.compactions.single.phase, CompactionPhase.compacted);
      });

      test('when the server restarts with hc saying "t1" is idle, '
          'then it is still Compacting, open till its proof or its limit.', () {
        run.restart([
          HcTerminal('t1', createdAt: run.now, status: AgentState.idle),
        ]);

        expect(
          [run.record.compactions.single.phase, run.phase],
          [CompactionPhase.asked, AgentPhase.compacting],
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" whose pick of opus high compacts it first, its /compact handed to hc,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..hadTurn = true;
        run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));
        run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
      });

      test('when its limit passes with no proof, '
          'then its pick\'s commands go in.', () {
        run.ask(run.record.compaction!.deadline!.move);

        expect(
          [
            run.record.compactions.single.phase,
            run.effects.whereType<TypeIn>().last.what,
          ],
          [CompactionPhase.notSeen, Typing.pick],
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" whose coordinator compacts it with the focus "Keep the plan.", its /compact asked of hc\'s lane and not yet handed to hc, as behind a pull of its queue,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const CompactNow(focus: 'Keep the plan.', by: Asker.agent));
      });

      test(
        'when another agent\'s message comes, '
        'then it goes in, held by nothing: a compaction holds once its /compact went to hc (S296, R2).',
        () {
          final mark = run.effects.length;
          run.ask(const TheirMessage());

          expect(
            [run.effects.sublist(mark).whereType<Hold>(), run.record.held],
            [isEmpty, 0],
          );
        },
      );

      test(
        'when its /compact is handed to hc, and another agent\'s message comes, '
        'then the message is held behind it.',
        () {
          run.ask(Handed('t1', ask: run.lastAsk, at: run.now));
          run.ask(const TheirMessage());

          expect(run.record.held, 1);
        },
      );
    },
  );

  group(
    'Given an agent working on "t1" whose coordinator compacts it with the focus "Keep the plan.", its compaction owed,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const CompactNow(focus: 'Keep the plan.', by: Asker.agent));
      });

      test(
        'when another agent\'s message comes 10 minutes on, the agent still at work, '
        'then it goes in at once, the compaction owed still: one waiting for rest holds nothing (S296, R2).',
        () {
          run.pass(const Duration(minutes: 10));
          final mark = run.effects.length;
          run.ask(const TheirMessage());

          expect(
            [
              run.effects.sublist(mark),
              run.record.held,
              run.record.compactions.single.phase,
            ],
            [
              [TypeIn('t1', Typing.message, ask: run.lastAsk)],
              0,
              CompactionPhase.owed,
            ],
          );
        },
      );

      test('when its terminal ends for good, its process exiting with code 0, '
          'then its compaction closes.', () {
        run.ask(const ProcessEnded('t1', exitCode: 0));

        expect(
          [run.record.stand, run.record.compactions.single.phase],
          [const Ended(), CompactionPhase.refused],
        );
      });

      test('when you pause it, its pause compacting nothing, '
          'then its ask is kept through the pause, its focus with it.', () {
        run.askAll([
          const Pause(),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
        ]);
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const ProcessEnded('t1'),
        ]);

        expect(
          [
            run.record.stand,
            for (final it in run.record.compactions)
              [it.phase, it.back, it.foci],
          ],
          [
            const Paused(PauseCause.you),
            [
              CompactionPhase.owed,
              true,
              ['Keep the plan.'],
            ],
          ],
        );
      });

      test(
        'when Pause all takes it, its pause compacting it, '
        'then the pause\'s bare /compact answers the coordinator\'s ask first, its focus kept for its note, none typed (S483 A).',
        () {
          run.askAll([
            const Pause(why: PauseCause.pauseAll, compactsFirst: true),
            const TurnEnded('t1'),
            const Reported('t1', AgentState.idle),
          ]);
          run.ask(PauseCompacts(run.attempt, compacts: true));

          final pausing = run.record.compactions.lastWhere((it) => it.open);
          expect(
            [
              [for (final ask in pausing.asks) ask.cause],
              pausing.foci,
              pausing.typedFoci,
              compactsOf(run),
            ],
            [
              [CompactionFor.member, CompactionFor.pause],
              ['Keep the plan.'],
              0,
              [TypeIn('t1', Typing.compact, ask: run.lastAsk)],
            ],
          );
        },
      );
    },
  );

  group(
    'Given an agent whose coordinator\'s ask with the focus "Keep the plan." was kept through its pause, another agent\'s message held for it once its pause marked,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const CompactNow(focus: 'Keep the plan.', by: Asker.agent),
            const Pause(),
            const TurnEnded('t1'),
            const Reported('t1', AgentState.idle),
          ]);
        run.askAll([
          PauseCompacts(run.attempt, compacts: false),
          const TheirMessage(),
          const ProcessEnded('t1'),
        ]);
      });

      test('when you resume it and its terminal "t2" reports idle, '
          'then its /compact goes in first, the message held behind it.', () {
        run.ask(const Resume());
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          [
            [for (final it in run.effects.whereType<TypeIn>()) it.what].last,
            run.record.held,
          ],
          [Typing.compact, 1],
        );
      });
    },
  );

  group(
    'Given an agent resting on "t1" with `sleep 300` left running, whose Pause all compacts it first, its /compact handed to hc,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', leftRunning: 'sleep 300')
          ..ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
        run.ask(PauseCompacts(run.attempt, compacts: true));
        run.askAll([
          Handed('t1', ask: run.lastAsk, at: run.now),
          LaneAnswered('t1', ask: run.lastAsk),
        ]);
      });

      test(
        'when the server restarts three minutes later, hc saying it rests, with no proof of it, '
        'then its compaction stays open, its limit as it was, and nothing is typed again.',
        () {
          final limit = run.record.pauseCompaction!.deadline!.at;
          run.pass(const Duration(minutes: 3));

          run.restart([
            HcTerminal('t1', status: AgentState.idle, createdAt: machineEpoch),
          ]);

          expect(
            [
              run.record.pauseCompaction?.open,
              run.record.pauseCompaction?.deadline?.at,
              compactsOf(run).length,
            ],
            [isTrue, limit, 1],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" that had a turn, whose idle rule\'s /compact was handed to hc,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const IdleCompact());
        run.askAll([
          Handed('t1', ask: run.lastAsk, at: run.now),
          LaneAnswered('t1', ask: run.lastAsk),
        ]);
      });

      test(
        'when you pick opus high and its limit then passes with no proof, '
        'then the pick joins it, no /compact of its own, its commands going in at that end.',
        () {
          final late = run.record.compaction!.deadline!.move;

          run.ask(Pick(RunsOn(model: 'opus', effort: 'high')));
          run.pass(const Duration(minutes: 10));
          run.ask(late);

          expect(
            [for (final it in run.effects.whereType<TypeIn>()) it.what],
            [Typing.compact, Typing.pick],
          );
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" whose coordinator\'s /compact was handed to hc, hc then saying it works,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..ask(const CompactNow(by: Asker.agent));
        run.askAll([
          Handed('t1', ask: run.lastAsk, at: run.now),
          LaneAnswered('t1', ask: run.lastAsk),
          const Reported('t1', AgentState.working),
        ]);
      });

      test(
        'when hc comes back after a lost connection with the terminal idle, '
        'then the rest after its work proves it.',
        () {
          run.hcBack([
            HcTerminal('t1', status: AgentState.idle, createdAt: machineEpoch),
          ]);

          expect(
            run.record.compactions.single.phase,
            CompactionPhase.compacted,
          );
        },
      );
    },
  );

  group(
    'Given an agent on "t1" whose turn ended with two background shells running, whose /compact you asked was handed to hc,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..askAll([
            const TurnEnded('t1'),
            const Reported('t1', AgentState.working, shells: true),
            const CompactNow(),
          ]);
        run.askAll([
          Handed('t1', ask: run.lastAsk, at: run.now),
          LaneAnswered('t1', ask: run.lastAsk),
        ]);
      });

      test(
        'when hc says it works on it, then that it rests with its shells still running, '
        'then the rest after its work proves it.',
        () {
          run.askAll([
            const Reported('t1', AgentState.working),
            const Reported('t1', AgentState.working, shells: true),
          ]);

          expect(
            run.record.compactions.single.phase,
            CompactionPhase.compacted,
          );
        },
      );
    },
  );
}
