import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// Your note or answer on its decision, page or review, owed to an agent
/// asleep, wakes it as your message does (S462; SPEC §21), by the same
/// rules ([YourNote]), and holds nothing: the note waits where it is,
/// typed once its agent is ready. What your message doesn't wake, it
/// doesn't either.
void main() {
  group('Given an agent paused from "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.pausedFrom('t1');
    });

    test(
      'when your note comes, '
      'then it is Moving to a resume, launching on its session, holding nothing.',
      () {
        run.ask(const YourNote());

        expect(
          [run.record.stand, run.effects.last, run.record.held],
          [
            const Moving(
              MoveKind.resume,
              from: Paused(PauseCause.you),
              step: MoveStep.launching,
            ),
            Launch(run.attempt, LaunchKind.resume),
            0,
          ],
        );
      },
    );

    test(
      'when you archive it and your note comes, '
      'then the note is refused, as your message is, and it stays Paused.',
      () {
        run.ask(const Archive());
        final archived = run.record.stand;

        final asked = run.ask(const YourNote());

        expect(
          [asked.toString(), run.record.stand],
          [
            'Refused(refused: archived: Reopen brings it back)',
            archived,
          ],
        );
      },
    );

    test(
      'when a rename holds its project and your note comes, '
      'then the note is refused, and it stays Paused for the rename\'s resume.',
      () {
        run.projectHeld = true;

        final asked = run.ask(const YourNote());

        expect(
          [asked.toString(), run.record.stand],
          [
            'Refused(refused: ${AgentMachine.heldByRename})',
            const Paused(PauseCause.you),
          ],
        );
      },
    );
  });

  group('Given an agent on "t1" whose pause is marked,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const Pause());
      run.ask(PauseCompacts(run.attempt, compacts: false));
    });

    test(
      'when your note comes, '
      'then the agent resumes after the stop, holding nothing.',
      () {
        run.ask(const YourNote());

        expect(
          [(run.record.stand as Pausing).goal, run.record.held],
          [PauseGoal.resume, 0],
        );
      },
    );
  });

  group(
    'Given an agent on "t1" whose process exited with code 0, its session kept,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.endedFrom('t1', exitCode: 0);
      });

      test(
        'when your note comes, '
        'then it is paused at its end on its last session, and asks its resume for your note (S111).',
        () {
          run.ask(const YourNote());

          expect(
            [run.record.stand, run.effects.last, run.record.held],
            [
              const Paused(PauseCause.you),
              const Wake(ResumeCause.note),
              0,
            ],
          );
        },
      );

      test(
        'when you archive it and your note comes, '
        'then your note wakes nothing, and it stays Ended.',
        () {
          run.ask(const Archive());

          final asked = run.ask(const YourNote());

          expect(
            [asked.toString(), run.phase],
            [
              'Refused(refused: archived: your note wakes nothing)',
              AgentPhase.ended,
            ],
          );
        },
      );
    },
  );

  test(
    'Given an agent resting on "t1", '
    'when your note comes, '
    'then it is refused as sharing the readiness the note waits for, changing nothing.',
    () {
      final run = AgentRun.restingOn('t1');

      final asked = run.ask(const YourNote());

      expect(
        asked.toString(),
        'Refused(shares: awake: it takes your note once it\'s ready)',
      );
    },
  );

  group(
    'Given an agent at work on "t1" that Ruddr types a note into, which gives your answer on "shell/p1",',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const YourNote(goesIn: true, gives: 'shell/p1'));
      });

      test(
        'when its process ends before hc answers, '
        'then your answer is owed still.',
        () {
          run
            ..answering = {'t1'}
            ..ask(const ProcessEnded('t1'));

          expect([for (final it in run.record.asks) ?it.gives], <String>[]);
        },
      );

      test(
        'when its process ends with hc\'s answer lost, as with the server before this one, '
        'then your answer counts as given, by that note.',
        () {
          run.ask(const ProcessEnded('t1'));

          expect([for (final it in run.record.asks) ?it.gives], ['shell/p1']);
        },
      );

      test(
        'when its agent is seen without it, and it waits to go in again, '
        'then your answer counts as given, by that note (S853).',
        () {
          run.ask(LeftInBox('t1', ask: run.lastAsk, again: true));

          expect([for (final it in run.record.asks) ?it.gives], ['shell/p1']);
        },
      );

      test(
        'when its agent is seen without it, and nothing has it go in again, '
        'then your answer is owed still.',
        () {
          run.ask(LeftInBox('t1', ask: run.lastAsk));

          expect([for (final it in run.record.asks) ?it.gives], <String>[]);
        },
      );
    },
  );

  group('Given an agent at rest on "t1",', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1');
    });

    test(
      'when your message comes, a note you wrote before it owed still, '
      'then it\'s held, and its typing is asked at once (S967).',
      () {
        final asked = run.ask(const YourMessage(behindYours: true));

        expect(
          [
            for (final effect in (asked as Moved).effects)
              if (effect case Hold() || TypeIn()) _named(effect),
          ],
          ['hold', 'held'],
        );
      },
    );
  });

  group('Given an agent at rest on "t1", your message held for it,', () {
    late AgentRun run;

    setUp(() {
      run = AgentRun.restingOn('t1')..ask(const YourMessage(behindYours: true));
    });

    test(
      'when a note you wrote before that goes in, '
      'then it\'s typed (S967).',
      () {
        final asked = run.ask(const YourNote(goesIn: true, ahead: true));

        expect(
          [
            for (final effect in (asked as Moved).effects)
              if (effect case TypeIn()) _named(effect),
          ],
          ['message'],
        );
      },
    );

    test(
      'when a note you wrote after that goes in, '
      'then it\'s refused, as it waits for what\'s held.',
      () {
        final asked = run.ask(const YourNote(goesIn: true));

        expect(asked, isA<Refused>());
      },
    );
  });

  group(
    'Given an agent on "t1" pausing at its turn\'s end, your message held for it,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')
          ..ask(const Pause())
          ..ask(const YourMessage(behindYours: true));
      });

      test(
        'when a note you wrote before that goes in, '
        'then it\'s typed, and its pause waits for its turn (S967).',
        () {
          final asked = run.ask(const YourNote(goesIn: true, ahead: true));

          expect(
            [
              for (final effect in (asked as Moved).effects)
                if (effect case TypeIn()) _named(effect),
              run.record.openPause?.step,
            ],
            ['message', PauseStep.turnEnd],
          );
        },
      );
    },
  );
}

/// What [effect] does with your words: held, or what it types.
String _named(AgentEffect effect) => switch (effect) {
  Hold() => 'hold',
  TypeIn(:final what) => what.name,
  _ => '$effect',
};
