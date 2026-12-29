import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show AgentKind, AgentState;
import 'package:test/test.dart';

import 'support/agent_run.dart';
import 'support/paused_runs.dart';

/// Compact now on an agent at rest with no process, as Resume all or a
/// restart left it (S783), does what it does on one with a process (S785;
/// compaction.md, Each compactor): it starts, compacts on its own session and
/// rests. The chats' own cases are compact_at_rest_test's.
void main() {
  /// Every launch [run] asked of hc, in order (mechanics only).
  List<LaunchKind> launchesOf(AgentRun run) => [
    for (final effect in run.effects)
      if (effect is Launch) effect.kind,
  ];

  group('Given a chat at rest with no process, as Resume all left it,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1', why: PauseCause.pauseAll)
        ..ask(const LetGo());
    });

    test(
      'when you press Compact now and it comes up on "t2", '
      'then its `/compact` alone goes in, on its session.',
      () {
        run.ask(const CompactNow());
        upOn(run, 't2');

        expect(launchesOf(run).last, LaunchKind.resume);
        expect(typingsOf(run, 't2'), [Typing.compact]);
      },
    );

    test(
      'when you press Compact now and it compacts on "t2", '
      'then it rests there, with nothing more typed or launched.',
      () {
        run.ask(const CompactNow());
        upOn(run, 't2');
        compactsOn(run, 't2');
        compactedOn(run, 't2');

        expect(run.record.settled, isTrue);
        expect(typingsOf(run, 't2'), [Typing.compact]);
        expect(launchesOf(run), hasLength(2));
      },
    );

    test(
      'when you press Compact now twice before it\'s up on "t2", '
      'then it starts once and one `/compact` goes in.',
      () {
        run
          ..ask(const CompactNow())
          ..ask(const CompactNow());
        upOn(run, 't2');

        expect(launchesOf(run), hasLength(2));
        expect(typingsOf(run, 't2'), [Typing.compact]);
      },
    );

    test(
      'when you resume it and press Compact now before it\'s up on "t2", '
      'then its `/compact` goes in.',
      () {
        run
          ..ask(const Resume())
          ..ask(const CompactNow());
        upOn(run, 't2');

        expect(typingsOf(run, 't2'), [Typing.compact]);
      },
    );

    test(
      'when you resume it and press Compact now with "t2" there, before it first reports, '
      'then its `/compact` goes in once it does.',
      () {
        run
          ..ask(const Resume())
          ..ask(Launched(run.attempt, 't2'))
          ..ask(const CompactNow())
          ..ask(const SessionKnown('t2'))
          ..ask(const Reported('t2', AgentState.idle));

        expect(typingsOf(run, 't2'), [Typing.compact]);
      },
    );

    test(
      'when you press Compact now, '
      'then its launch keeps it as it ran.',
      () {
        run.ask(const CompactNow());

        expect(run.effects.last, isA<Launch>());
        expect((run.effects.last as Launch).asItRan, isTrue);
      },
    );

    test(
      'when you press Compact now and the server restarts before hc answers, '
      'then its launch, to be sent again, still keeps it as it ran.',
      () {
        run
          ..ask(const CompactNow())
          ..restart([]);

        expect(run.record.openMove?.asItRan, isTrue);
      },
    );

    test(
      'when you resume it, '
      'then its launch takes what\'s the latest for it.',
      () {
        run.ask(const Resume());

        expect((run.effects.last as Launch).asItRan, isFalse);
      },
    );

    test(
      'when its coordinator compacts it, to carry on from "the parser", '
      'then it starts, and that focus goes with its `/compact`.',
      () {
        run.ask(const CompactNow(focus: 'the parser', by: Asker.agent));
        upOn(run, 't2');

        expect(typingsOf(run, 't2'), [Typing.compact]);
        expect(run.record.compactions.last.foci, ['the parser']);
      },
    );

    test(
      'when you press Compact now, hc refuses its launch, and you press it again, '
      'then it\'s launched again, with one compaction to go in.',
      () {
        run.ask(const CompactNow());
        run.ask(LaunchRefused(run.attempt, 'refused'));
        run.ask(const CompactNow());
        upOn(run, 't2');

        expect(launchesOf(run), hasLength(3));
        expect(typingsOf(run, 't2'), [Typing.compact]);
      },
    );

    group('and its project is being renamed,', () {
      setUp(() {
        run.projectHeld = true;
      });

      test(
        'when you press Compact now, '
        'then it is refused for that rename.',
        () {
          final asked = run.ask(const CompactNow());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'why',
              AgentMachine.heldByRename,
            ),
          );
        },
      );
    });

    group('and Pause all was pulled again,', () {
      setUp(() {
        run.allPaused = true;
      });

      test(
        'when you press Compact now, '
        'then it is refused as a paused one is and no agent is launched.',
        () {
          final asked = run.ask(const CompactNow());

          expect(
            asked,
            isA<Refused>().having(
              (it) => it.reason,
              'why',
              'no agent running at rest or at work to compact',
            ),
          );
          expect(launchesOf(run), hasLength(1));
        },
      );
    });
  });

  group(
    'Given a Codex chat whose role owes it a fresh start, at rest with no process since Resume all,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1', kind: AgentKind.codex)
          ..ask(const Owes(OwedLaunch.fresh))
          ..ask(const Pause(why: PauseCause.pauseAll));
        run
          ..ask(PauseCompacts(run.attempt, compacts: false))
          ..ask(const ProcessEnded('t1'))
          ..ask(const LetGo());
      });

      test(
        'when you press Compact now and it comes up on "t2", '
        'then its `/compact` goes in on its own session.',
        () {
          run.ask(const CompactNow());
          upOn(run, 't2');

          expect(launchesOf(run).last, LaunchKind.resume);
          expect(typingsOf(run, 't2'), [Typing.compact]);
        },
      );

      test(
        'when you press Compact now and it finishes compacting on "t2", '
        'then it rests on the same terminal with the fresh start still owed.',
        () {
          run.ask(const CompactNow());
          upOn(run, 't2');
          compactsOn(run, 't2');
          compactedOn(run, 't2');

          expect(ends(run, 't2'), isFalse);
          expect(run.record.settled, isTrue);
          expect(run.record.choices.owes, OwedLaunch.fresh);
        },
      );
    },
  );

  group(
    'Given a chat whose tab has a newer model, owed to it, at rest with no process, and compacting on "t2" since you pressed Compact now,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.restingOn('t1')
          ..ask(const Owes(OwedLaunch.latest))
          ..ask(const Pause(why: PauseCause.pauseAll));
        run
          ..ask(PauseCompacts(run.attempt, compacts: false))
          ..ask(const ProcessEnded('t1'))
          ..ask(const LetGo())
          ..ask(const CompactNow());
        upOn(run, 't2');
        compactsOn(run, 't2');
      });

      test(
        'when it finishes compacting, '
        'then it rests on "t2", that launch owed still.',
        () {
          compactedOn(run, 't2');

          expect(ends(run, 't2'), isFalse);
          expect(run.record.liveTerminal?.address, 't2');
          expect(run.record.settled, isTrue);
          expect(run.record.choices.owes, OwedLaunch.latest);
        },
      );

      test(
        'when your message comes and it finishes compacting, '
        'then "t2" is ended for that launch, your message not typed there.',
        () {
          run.ask(const YourMessage());
          compactedOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
          expect(ends(run, 't2'), isTrue);
        },
      );

      test(
        'when your message comes once its transcript tells it compacted, before hc says it rests, '
        'then "t2" is ended for that launch, your message not typed there.',
        () {
          run
            ..ask(Compacted('t2', at: run.now))
            ..ask(const YourMessage())
            ..ask(const Reported('t2', AgentState.idle));

          expect(typingsOf(run, 't2'), [Typing.compact]);
          expect(ends(run, 't2'), isTrue);
        },
      );

      test(
        'when another agent\'s message comes and it finishes compacting, '
        'then "t2" is ended for that launch, the message not typed there.',
        () {
          run.ask(const TheirMessage());
          compactedOn(run, 't2');

          expect(typingsOf(run, 't2'), [Typing.compact]);
          expect(ends(run, 't2'), isTrue);
        },
      );
    },
  );

  test(
    'Given a chat compacting on its existing terminal with a newer model owed, '
    'when your message comes and it finishes compacting, '
    'then its terminal is ended for the owed launch before the message goes in.',
    () {
      final run = AgentRun.restingOn('t1')
        ..ask(const Owes(OwedLaunch.latest))
        ..ask(const CompactNow());
      compactsOn(run, 't1');

      run.ask(const YourMessage());
      compactedOn(run, 't1');

      expect(typingsOf(run, 't1'), [Typing.compact]);
      expect(ends(run, 't1'), isTrue);
    },
  );

  test(
    'Given a chat you paused by itself, '
    'when you press Compact now, '
    'then it\'s refused, and stays paused.',
    () {
      final run = AgentRun.pausedFrom('t1');

      final asked = run.ask(const CompactNow());

      expect(asked, isA<Refused>());
      expect(run.record.stand, isA<Paused>());
    },
  );
}
