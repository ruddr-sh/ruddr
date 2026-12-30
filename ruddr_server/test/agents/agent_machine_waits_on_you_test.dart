import 'package:ruddr_server/src/agents/agent_machine.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import 'support/agent_run.dart';

/// What you send an agent that waits on you, on an Allow? or on a question of
/// its own (S755; SPEC §9.6), and what others send it (S916): it's held,
/// nothing typed over what the agent asks, and goes in once you answered,
/// yours first, whatever your answer did.
void main() {
  /// What [run] was asked to type into its agent, in order.
  List<Typing> typedIn(AgentRun run) => [
    for (final effect in run.effects)
      if (effect case TypeIn(:final what)) what,
  ];

  group('Given an agent on "t1" whose Allow? waits,', () {
    late AgentRun run;

    setUp(() => run = AgentRun.blockedOn('t1'));

    test(
      'when you send it a message, '
      'then it\'s held, and nothing is typed.',
      () {
        run.ask(const YourMessage());

        expect(
          [run.effects.last, run.record.held, typedIn(run)],
          [const Hold(), 1, isEmpty],
        );
      },
    );

    test(
      'when you send it a message, and allow what it asks, '
      'then your message goes in, its turn going on.',
      () {
        run.askAll([
          const YourMessage(),
          const Reported('t1', AgentState.working),
        ]);

        expect(
          run.effects.last,
          TypeIn('t1', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      },
    );

    test(
      'when you send it a message, and deny what it asks, which ends its turn, '
      'then your message goes in once, as it rests.',
      () {
        run.askAll([
          const YourMessage(),
          const Reported('t1', AgentState.idle),
          const TurnEnded('t1'),
        ]);

        expect(typedIn(run), [Typing.held]);
      },
    );

    test(
      'when you send it a message, and it asks for the next thing as you allow the first, '
      'then nothing is typed still.',
      () {
        run.askAll([
          const YourMessage(),
          const Reported('t1', AgentState.working, asks: true),
          const Reported('t1', AgentState.blocked, asks: true),
        ]);

        expect([typedIn(run), run.record.held], [isEmpty, 1]);
      },
    );

    test(
      'when another agent sends it a message, '
      'then it\'s held, and nothing is typed (S916).',
      () {
        run.ask(const TheirMessage());

        expect(
          [run.effects.last, run.record.held, typedIn(run)],
          [const Hold(), 1, isEmpty],
        );
      },
    );

    test(
      'when another agent sends it a message, and you allow what it asks, '
      'then the message goes in, its turn going on (S916).',
      () {
        run.askAll([
          const TheirMessage(),
          const Reported('t1', AgentState.working),
        ]);

        expect(
          run.effects.last,
          TypeIn('t1', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      },
    );

    test(
      'when another agent sends it a message, you send it one, and you allow what it asks, '
      'then both are held still, yours marked to go in first (S916).',
      () {
        run.askAll([
          const TheirMessage(),
          const YourMessage(),
          const Reported('t1', AgentState.working),
        ]);

        expect(
          [run.record.held, run.record.yoursFirst],
          [2, true],
        );
      },
    );

    test(
      'when another agent sends it a message, you allow what it asks, and the message is in, '
      'then what comes next goes in as it comes (S916).',
      () {
        run
          ..askAll([
            const TheirMessage(),
            const Reported('t1', AgentState.working),
          ])
          ..ask(HeldGone(run.lastBatch));

        expect(
          [run.record.held, run.record.yoursFirst],
          [0, false],
        );
      },
    );

    test(
      'when you send it a message, and pause it, and then allow what it asks, '
      'then your message goes in, and its pause waits for its turn.',
      () {
        run.askAll([
          const YourMessage(),
          const Pause(),
          const Reported('t1', AgentState.working),
        ]);

        expect(
          [typedIn(run), (run.record.stand as Pausing).step],
          [
            [Typing.held],
            PauseStep.turnEnd,
          ],
        );
      },
    );

    test(
      'when you pause it, and send it a message as its pause waits for your answer, '
      'then it\'s held for that answer, and nothing is typed.',
      () {
        run.askAll([const Pause(), const YourMessage()]);

        expect(
          [run.effects.last, run.record.heldYours, typedIn(run)],
          [const Hold(), 1, isEmpty],
        );
      },
    );

    test(
      'when you send it a message, and start it fresh, '
      'then your message goes into its new terminal, once it\'s ready.',
      () {
        run.askAll([
          const YourMessage(),
          const StartFresh(),
          const ProcessEnded('t1'),
        ]);
        run.askAll([
          Launched(run.attempt, 't2'),
          const SessionKnown('t2'),
          const Reported('t2', AgentState.idle),
        ]);

        expect(
          run.effects.last,
          TypeIn('t2', Typing.held, ask: run.lastAsk, batch: run.lastBatch),
        );
      },
    );

    test(
      'when you send it a message, and the server starts again as it still asks, '
      'then nothing is typed.',
      () {
        run
          ..ask(const YourMessage())
          ..restart([
            HcTerminal(
              't1',
              createdAt: run.now,
              status: AgentState.blocked,
              asks: true,
            ),
          ]);

        expect([typedIn(run), run.record.held], [isEmpty, 1]);
      },
    );

    test(
      'when you send it a message, and answer it in its terminal while the server is away, '
      'then your message goes in as the server starts again.',
      () {
        run
          ..ask(const YourMessage())
          ..restart([
            HcTerminal('t1', createdAt: run.now, status: AgentState.working),
          ]);

        expect(typedIn(run), [Typing.held]);
      },
    );
  });

  group(
    'Given an agent on "t1" at work, your message held for it going in, which hc refuses as the agent asks for a permission,',
    () {
      late AgentRun run;

      setUp(() {
        run = AgentRun.workingOn('t1')..ask(const Held());
      });

      test(
        'when the refusal comes before hc\'s word that it asks, '
        'then it isn\'t typed again meanwhile.',
        () {
          run.askAll([
            NotTyped('t1', ask: run.lastAsk, blocked: true),
            const Reported('t1', AgentState.blocked, asks: true),
          ]);

          expect(typedIn(run), [Typing.held]);
        },
      );

      test(
        'when the refusal comes before hc\'s word that it asks, and you allow it, '
        'then it goes in again, its turn going on.',
        () {
          run.askAll([
            NotTyped('t1', ask: run.lastAsk, blocked: true),
            const Reported('t1', AgentState.blocked, asks: true),
            const Reported('t1', AgentState.working),
          ]);

          expect(typedIn(run), [Typing.held, Typing.held]);
        },
      );

      test(
        'when you allowed it by the time the refusal comes, '
        'then it goes in again at once.',
        () {
          final asked = run.lastAsk;
          run.askAll([
            const Reported('t1', AgentState.blocked, asks: true),
            const Reported('t1', AgentState.working),
            NotTyped('t1', ask: asked, blocked: true),
          ]);

          expect(typedIn(run), [Typing.held, Typing.held]);
        },
      );

      test(
        'when the server starts again between the refusal and your answer, '
        'then it goes in again once you allow it.',
        () {
          run
            ..askAll([
              NotTyped('t1', ask: run.lastAsk, blocked: true),
              const Reported('t1', AgentState.blocked, asks: true),
            ])
            ..restart([
              HcTerminal(
                't1',
                createdAt: run.now,
                status: AgentState.blocked,
                asks: true,
              ),
            ])
            ..ask(const Reported('t1', AgentState.working));

          expect(typedIn(run), [Typing.held, Typing.held]);
        },
      );
    },
  );
}
