import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// A compaction Ruddr starts on its own goes by what the session holds,
/// never by a clock (S695; compaction.md, Each compactor): one that had no
/// turn since it last compacted, whoever asked for that, or since it began,
/// has nothing to compact again.
void main() {
  final opusHigh = RunsOn(model: 'opus', effort: 'high');
  final haikuLow = RunsOn(model: 'haiku', effort: 'low');

  /// What [run] typed into [terminal], in order.
  List<Typing> typedInto(AgentRun run, String terminal) => [
    for (final it in run.effects.whereType<TypeIn>())
      if (it.terminal == terminal) it.what,
  ];

  /// Has hc take the `/compact` [run] just asked on [terminal] (mechanics
  /// only).
  void goesIn(AgentRun run, String terminal) => run.askAll([
    Handed(terminal, ask: run.lastAsk, at: run.now),
    LaneAnswered(terminal, ask: run.lastAsk),
  ]);

  /// Has hc say [terminal]'s agent works, then rests (mechanics only).
  void worksAndRests(AgentRun run, String terminal) => run.askAll([
    Reported(terminal, AgentState.working),
    Reported(terminal, AgentState.idle),
  ]);

  /// Has [terminal]'s agent do a task Ruddr types, to its turn's end
  /// (mechanics only).
  void doesATask(AgentRun run, String terminal) => run.askAll([
    Typed(terminal),
    LaneAnswered(terminal),
    Reported(terminal, AgentState.working),
    TurnEnded(terminal),
    Reported(terminal, AgentState.idle),
  ]);

  group(
    'Given an agent resting on "t1" that had a turn, picked onto opus high, its /compact gone in and not seen within its limit, and opus high taken since,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(Pick(opusHigh));
        goesIn(run, 't1');
        run.ask(run.record.compaction!.deadline!.move);
        run.ask(PickTaken(run.attempt));
      });

      test('when you pick haiku low, '
          'then its commands go in with no second /compact.', () {
        run.ask(Pick(haikuLow));

        expect(typedInto(run, 't1'), [
          Typing.compact,
          Typing.pick,
          Typing.pick,
        ]);
      });

      test(
        'when hc says only now that it works, then that it rests, and you pick haiku low, '
        'then its commands go in with no second /compact.',
        () {
          worksAndRests(run, 't1');
          run.ask(Pick(haikuLow));

          expect(typedInto(run, 't1'), [
            Typing.compact,
            Typing.pick,
            Typing.pick,
          ]);
        },
      );

      test('when it does a task and you pick haiku low, '
          'then it compacts again first.', () {
        doesATask(run, 't1');
        run.ask(Pick(haikuLow));

        expect(typedInto(run, 't1'), [
          Typing.compact,
          Typing.pick,
          Typing.compact,
        ]);
      });

      test(
        'when it does what you type in its terminal, a turn its transcript begins, and you pick haiku low, '
        'then it compacts again first.',
        () {
          run.pass(const Duration(minutes: 1));
          run.askAll([
            const Reported('t1', AgentState.working),
            TurnBegan('t1', at: run.now),
            const TurnEnded('t1'),
            const Reported('t1', AgentState.idle),
            Pick(haikuLow),
          ]);

          expect(typedInto(run, 't1'), [
            Typing.compact,
            Typing.pick,
            Typing.compact,
          ]);
        },
      );

      test(
        'when a unit asks to compact it for S163, its context read over the threshold still, '
        'then its /compact goes in: one not seen proves nothing.',
        () {
          run.ask(const UnitCompact('S163'));

          expect(typedInto(run, 't1'), [
            Typing.compact,
            Typing.pick,
            Typing.compact,
          ]);
        },
      );
    },
  );

  group(
    'Given an agent resting on "t1" that had a turn, compacted by your Compact now,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const CompactNow());
        goesIn(run, 't1');
        worksAndRests(run, 't1');
      });

      test('when you pick opus high, '
          'then its commands go in with no /compact of their own.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't1'), [Typing.compact, Typing.pick]);
      });

      test('when it does a task and you pick opus high, '
          'then it compacts again first.', () {
        doesATask(run, 't1');
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't1'), [Typing.compact, Typing.compact]);
      });

      test('when a unit asks to compact it for S163, '
          'then it refuses, and nothing more is typed.', () {
        final asked = run.ask(const UnitCompact('S163'));

        expect(
          [asked, typedInto(run, 't1')],
          [
            isA<Refused>(),
            [Typing.compact],
          ],
        );
      });

      test('when the idle rule asks to compact it, '
          'then it refuses, and nothing more is typed.', () {
        final asked = run.ask(const IdleCompact());

        expect(
          [asked, typedInto(run, 't1')],
          [
            isA<Refused>(),
            [Typing.compact],
          ],
        );
      });

      test(
        'when Pause all takes it, compacting large contexts first, its context read over the threshold still, '
        'then it marks with no /compact of its own.',
        () {
          run.ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
          run.ask(PauseCompacts(run.attempt, compacts: true));

          expect(
            [run.record.openPause?.step, typedInto(run, 't1')],
            [
              PauseStep.stop,
              [Typing.compact],
            ],
          );
        },
      );

      test('when you compact it now again, '
          'then its /compact goes in, as you asked.', () {
        run.ask(const CompactNow());

        expect(typedInto(run, 't1'), [Typing.compact, Typing.compact]);
      });
    },
  );

  group(
    'Given an agent compacted by your Compact now, which did a task on "t1" since, relaunched by a new CLI on "t2", hc saying there that it works, then that it rests, with no turn in its transcript,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const CompactNow());
        goesIn(run, 't1');
        worksAndRests(run, 't1');
        doesATask(run, 't1');
        run.askAll([
          const Relaunch(RelaunchCause.newCli),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);
        worksAndRests(run, 't2');
      });

      test('when a unit asks to compact it for S163, '
          'then its /compact goes in, the task to compact.', () {
        run.ask(const UnitCompact('S163'));

        expect(typedInto(run, 't2'), [Typing.compact]);
      });

      test('when the idle rule asks to compact it, '
          'then its /compact goes in, the task to compact.', () {
        run.ask(const IdleCompact());

        expect(typedInto(run, 't2'), [Typing.compact]);
      });

      test(
        'when it leaves `sleep 300` running and Pause all takes it, compacting large contexts first, its context over the threshold, '
        'then the pause compacts it first, the task to compact.',
        () {
          run.ask(AgentRun.leaves('t2', 'sleep 300'));
          run.ask(const Pause(why: PauseCause.pauseAll, compactsFirst: true));
          run.ask(PauseCompacts(run.attempt, compacts: true));

          expect(typedInto(run, 't2'), [Typing.compact]);
        },
      );

      test('when you pick opus high, '
          'then it compacts first, the task to compact.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't2'), [Typing.compact]);
      });

      test(
        'when a second new CLI relaunches it on "t3" and you pick opus high, '
        'then it compacts first there, the task to compact.',
        () {
          run.askAll([
            const Relaunch(RelaunchCause.newCli),
            const ProcessEnded('t2'),
          ]);
          run.askAll([
            Launched(run.attempt, 't3'),
            const SessionKnown('t3'),
            const Reported('t3', AgentState.idle),
            Pick(opusHigh),
          ]);

          expect(typedInto(run, 't3'), [Typing.compact]);
        },
      );

      test(
        'when you compact it now there, and pick opus high once it\'s compacted, '
        'then the pick\'s commands go in with no /compact of their own.',
        () {
          run.ask(const CompactNow());
          goesIn(run, 't2');
          worksAndRests(run, 't2');
          run.ask(Pick(opusHigh));

          expect(typedInto(run, 't2'), [Typing.compact, Typing.pick]);
        },
      );
    },
  );

  group(
    'Given an agent compacted by your Compact now, which did what you typed in its terminal "t1" since, a turn its transcript began, relaunched by a new CLI on "t2",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const CompactNow());
        goesIn(run, 't1');
        worksAndRests(run, 't1');
        run.pass(const Duration(minutes: 1));
        run.askAll([
          const Reported('t1', AgentState.working),
          TurnBegan('t1', at: run.now),
          const TurnEnded('t1'),
          const Reported('t1', AgentState.idle),
          const Relaunch(RelaunchCause.newCli),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);
      });

      test('when a unit asks to compact it for S163, '
          'then its /compact goes in, that turn to compact.', () {
        run.ask(const UnitCompact('S163'));

        expect(typedInto(run, 't2'), [Typing.compact]);
      });

      test(
        'when the server restarts, hc saying it rests, and a unit asks to compact it for S163, '
        'then its /compact goes in, that turn to compact.',
        () {
          run.restart([
            HcTerminal('t2', createdAt: run.now, status: AgentState.idle),
          ]);
          run.ask(const UnitCompact('S163'));

          expect(typedInto(run, 't2'), [Typing.compact]);
        },
      );
    },
  );

  group(
    'Given an agent compacted by your Compact now, with no turn since, relaunched by a new CLI on "t2", hc saying there that it works, then that it rests, with no turn in its transcript,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const CompactNow());
        goesIn(run, 't1');
        worksAndRests(run, 't1');
        run.askAll([
          const Relaunch(RelaunchCause.newCli),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);
        worksAndRests(run, 't2');
      });

      test('when you pick opus high, '
          'then its commands go in there with no /compact first.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't2'), [Typing.pick]);
      });

      test('when a unit asks to compact it for S163, '
          'then it refuses, and nothing is typed there.', () {
        final asked = run.ask(const UnitCompact('S163'));

        expect([asked, typedInto(run, 't2')], [isA<Refused>(), isEmpty]);
      });
    },
  );

  group(
    'Given an agent resting on "t1" that had a turn, compacted by your Compact now, its compaction\'s line read before hc said it works,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const CompactNow());
        goesIn(run, 't1');
        run.ask(Compacted('t1', at: run.now));
      });

      test('when hc says it works, then that it rests, and you pick opus high, '
          'then its commands go in with no /compact of their own.', () {
        worksAndRests(run, 't1');
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't1'), [Typing.compact, Typing.pick]);
      });
    },
  );

  group(
    'Given an agent resting on "t1" that had a turn, compacted by a /compact you typed in its terminal,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..hadTurn = true
          ..ask(const Reported('t1', AgentState.working));
        run.askAll([
          Compacted('t1', at: run.now),
          const Reported('t1', AgentState.idle),
        ]);
      });

      test('when you pick opus high, '
          'then its commands go in with no /compact first.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't1'), [Typing.pick]);
      });

      test('when a new CLI relaunches it on "t2" and you pick opus high, '
          'then its commands go in there with no /compact first.', () {
        run.askAll([
          const Relaunch(RelaunchCause.newCli),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
          Pick(opusHigh),
        ]);

        expect(typedInto(run, 't2'), [Typing.pick]);
      });

      test('when it does a task and you pick opus high, '
          'then it compacts first.', () {
        doesATask(run, 't1');
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't1'), [Typing.compact]);
      });
    },
  );

  group(
    'Given an agent working on "t1" on a turn its transcript began, which compacted on its own at its window and went on,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1');
        run.ask(TurnBegan('t1', at: run.now));
        run.pass(const Duration(minutes: 5));
        run.ask(Compacted('t1', at: run.now));
      });

      test('when that turn ends and you pick opus high, '
          'then it compacts first, the rest of the turn to compact.', () {
        run.pass(const Duration(minutes: 5));
        run.askAll([
          TurnEnded('t1', at: run.now),
          const Reported('t1', AgentState.idle),
          Pick(opusHigh),
        ]);

        expect(typedInto(run, 't1'), [Typing.compact]);
      });
    },
  );

  group(
    'Given an agent that had a turn on "t1", started fresh, its new session resting on "t2",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..hadTurn = true;
        doesATask(run, 't1');
        run.askAll([const StartFresh(), const ProcessEnded('t1')]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);
      });

      test('when you pick opus high, '
          'then its commands go in with no /compact first.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't2'), [Typing.pick]);
      });

      test(
        'when the server restarts, hc saying it rests, and you pick opus high, '
        'then its commands go in with no /compact first.',
        () {
          run.restart([
            HcTerminal('t2', createdAt: run.now, status: AgentState.idle),
          ]);
          run.ask(Pick(opusHigh));

          expect(typedInto(run, 't2'), [Typing.pick]);
        },
      );

      test('when a new CLI relaunches it on "t3" and you pick opus high, '
          'then its commands go in there with no /compact first.', () {
        run.askAll([
          const Relaunch(RelaunchCause.newCli),
          const ProcessEnded('t2'),
        ]);
        run.askAll([
          Launched(run.attempt, 't3'),
          const SessionKnown('t3'),
          const Reported('t3', AgentState.idle),
          Pick(opusHigh),
        ]);

        expect(typedInto(run, 't3'), [Typing.pick]);
      });

      test('when a unit asks to compact it for S163, '
          'then it refuses, and nothing is typed.', () {
        final asked = run.ask(const UnitCompact('S163'));

        expect([asked, typedInto(run, 't2')], [isA<Refused>(), isEmpty]);
      });

      test('when it does a task and you pick opus high, '
          'then it compacts first.', () {
        doesATask(run, 't2');
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't2'), [Typing.compact]);
      });

      test(
        'when its Start fresh is undone, its session before back on "t3", and you pick opus high, '
        'then it compacts first, that session\'s turn to compact.',
        () {
          run.askAll([const UndoFresh(), const ProcessEnded('t2')]);
          run.askAll([
            Launched(run.attempt, 't3'),
            const SessionKnown('t3'),
            const Reported('t3', AgentState.idle),
            Pick(opusHigh),
          ]);

          expect(typedInto(run, 't3'), [Typing.compact]);
        },
      );
    },
  );

  group(
    'Given an agent that did a task on "t1", started fresh on "t2", its new session compacted there by your Compact now, and its Start fresh undone, its session before back on "t3",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..hadTurn = true;
        doesATask(run, 't1');
        run.askAll([const StartFresh(), const ProcessEnded('t1')]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);
        doesATask(run, 't2');
        run.ask(const CompactNow());
        goesIn(run, 't2');
        worksAndRests(run, 't2');
        run.askAll([const UndoFresh(), const ProcessEnded('t2')]);
        run.askAll([
          Launched(run.attempt, 't3'),
          const SessionKnown('t3'),
          const Reported('t3', AgentState.idle),
        ]);
      });

      test('when a unit asks to compact it for S163, '
          'then its /compact goes in: that session was never compacted.', () {
        run.ask(const UnitCompact('S163'));

        expect(typedInto(run, 't3'), [Typing.compact]);
      });

      test('when you pick opus high, '
          'then it compacts first: that session was never compacted.', () {
        run.ask(Pick(opusHigh));

        expect(typedInto(run, 't3'), [Typing.compact]);
      });
    },
  );

  group(
    'Given a Claude agent that had a turn on "t1", its chat moving to Codex by your message, terra high picked for that Codex on its way,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')..hadTurn = true;
        doesATask(run, 't1');
        run.askAll([
          const PickAgent(NextChoice(AgentKind.codex)),
          const YourMessage(handsOver: true),
          const ProcessEnded('t1'),
          Pick(RunsOn(model: 'terra', effort: 'high')),
        ]);
      });

      test('when its Codex\'s new session rests on "t2", '
          'then the pick\'s commands go in with no /compact first.', () {
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(typedInto(run, 't2'), [Typing.pick]);
      });
    },
  );
}
