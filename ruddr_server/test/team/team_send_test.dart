import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// Messages within a team through the agents' CLI (SPEC §20): typed into
/// the receiver's terminal as from the sender's, so hc wraps them as from
/// there (§9.4). Names resolve in the caller's team.
void main() {
  withServerpod('Sending in a team', (sessionBuilder, _) {
    group(
      'Given a coordinator with an implementer and a reviewer, each ready with its task typed in,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late Teammate reviewer;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          implementer = await startIn(world, coordinator, 'implementer');
          reviewer = await startIn(world, coordinator, 'reviewer');
          await readyIn(world, implementer);
          await readyIn(world, reviewer);
        });

        test(
          'when the coordinator sends the implementer "Run the tests", '
          'then hc types it into the implementer\'s terminal as from the coordinator\'s.',
          () async {
            await world.team.send(
              coordinator.token,
              'implementer',
              'Run the tests',
            );

            expect(sends(world.core).last, (
              implementer.agent.id,
              'Run the tests',
              coordinator.agent.id,
            ));
          },
        );

        test(
          'when the implementer sends "Done" to coordinator, '
          'then hc types it into the coordinator\'s terminal as from the implementer\'s.',
          () async {
            await world.team.send(implementer.token, 'coordinator', 'Done');

            expect(sends(world.core).last, (
              coordinator.agent.id,
              'Done',
              implementer.agent.id,
            ));
          },
        );

        test(
          'when the implementer sends "Ready for review" to reviewer, '
          'then hc types it into its sibling\'s terminal as from the implementer\'s.',
          () async {
            await world.team.send(
              implementer.token,
              'reviewer',
              'Ready for review',
            );

            expect(sends(world.core).last, (
              reviewer.agent.id,
              'Ready for review',
              implementer.agent.id,
            ));
          },
        );

        test(
          'when the coordinator sends to a name none in its team has, '
          'then it is refused as not found.',
          () async {
            final failure = await failureOf(
              () => world.team.send(coordinator.token, 'designer', 'Hi'),
            );

            expect(
              failure,
              agentError(AgentErrorKind.notFound, 'no designer in your team'),
            );
          },
        );

        test(
          'when the coordinator sends to coordinator, '
          'then it is refused: it has none, it is one.',
          () async {
            final failure = await failureOf(
              () => world.team.send(coordinator.token, 'coordinator', 'Hi'),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.notFound,
                'you have no coordinator: you are one',
              ),
            );
          },
        );

        test(
          'when the implementer sends to its own name, '
          'then it is refused.',
          () async {
            final failure = await failureOf(
              () => world.team.send(implementer.token, 'implementer', 'Hi'),
            );

            expect(
              failure,
              agentError(AgentErrorKind.invalid, 'implementer is you'),
            );
          },
        );

        test(
          'when the coordinator sends nothing, '
          'then it is refused, naming how to pipe a message in, and nothing is typed.',
          () async {
            final before = sends(world.core).length;
            final failure = await failureOf(
              () => world.team.send(coordinator.token, 'implementer', ' \n'),
            );

            expect(
              failure,
              agentError(
                AgentErrorKind.invalid,
                "give the message: agent send implementer <<'MD'",
              ),
            );
            expect(sends(world.core).length, before);
          },
        );
      },
    );

    group('Given a coordinator whose implementer has ended,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        await endIn(world, await startIn(world, coordinator, 'implementer'));
      });

      test(
        'when the coordinator sends it a message, '
        'then it is not sent: the implementer has ended.',
        () async {
          final failure = await failureOf(
            () => world.team.send(coordinator.token, 'implementer', 'Hi'),
          );

          expect(
            failure,
            agentError(AgentErrorKind.stopped, 'implementer has ended'),
          );
        },
      );
    });

    group(
      'Given a coordinator whose implementer, ready with its task typed in, asks you a question,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          implementer = await startIn(world, coordinator, 'implementer');
          await readyIn(world, implementer);
          world.terminals.status(
            implementer.agent.id,
            'blocked',
            kind: 'question',
          );
          await world.agents.until(
            implementer.chatId,
            (record) => record.waitsOnYou,
            timeout: hangAfter,
          );
        });

        test(
          'when the coordinator sends it "Hi", '
          'then it waits for your answer, and nothing is typed.',
          () async {
            final before = sends(world.core).length;

            final chatId = await world.team.send(
              coordinator.token,
              'implementer',
              'Hi',
            );

            expect(
              [
                chatId,
                world.agents.theirsWaitFor(chatId),
                sends(world.core).length,
              ],
              [implementer.chatId, 'the owner\'s answer', before],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
