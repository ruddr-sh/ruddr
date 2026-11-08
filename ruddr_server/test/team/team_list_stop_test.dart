import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// `ruddr agent ls` and `ruddr agent stop` (SPEC §20): the caller's team
/// and what each is doing, and a coordinator stopping its members.
void main() {
  withServerpod('Listing and stopping a team', (sessionBuilder, _) {
    /// [team] as `ls` prints its columns.
    List<(String, String?, AgentKind, String, String?)> rows(
      List<TeamMemberView> team,
    ) => [
      for (final member in team)
        (
          member.name,
          member.role,
          member.agentKind,
          member.state,
          member.message,
        ),
    ];

    group(
      'Given a coordinator with an implementer working on "Fixing the parser" and a reviewer that hasn\'t reported yet,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          implementer = await startIn(world, coordinator, 'implementer');
          await startIn(world, coordinator, 'reviewer');
          world.terminals.status(
            implementer.agent.id,
            'working',
            msg: 'Fixing the parser',
          );
          await until(
            () =>
                world.agents.agentOf(implementer.chatId)?.status?.message ==
                'Fixing the parser',
          );
        });

        test(
          'when the coordinator lists its team, '
          'then it gets both members, oldest first, with what each does.',
          () async {
            expect(rows(await world.team.list(coordinator.token)), [
              (
                'implementer',
                'implementer',
                AgentKind.claude,
                'working',
                'Fixing the parser',
              ),
              ('reviewer', 'reviewer', AgentKind.codex, 'starting', null),
            ]);
          },
        );

        test(
          'when the implementer lists its team, '
          'then it gets its coordinator and its sibling, not itself.',
          () async {
            expect(rows(await world.team.list(implementer.token)), [
              ('coordinator', null, AgentKind.claude, 'starting', null),
              ('reviewer', 'reviewer', AgentKind.codex, 'starting', null),
            ]);
          },
        );
      },
    );

    group('Given a coordinator with no members,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
      });

      test('when it lists its team, '
          'then the team is empty.', () async {
        expect(await world.team.list(coordinator.token), isEmpty);
      });
    });

    group(
      'Given a coordinator whose first implementer ended, and a second took its name,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate second;

        setUp(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          await endIn(world, await startIn(world, coordinator, 'implementer'));
          second = await startIn(world, coordinator, 'implementer');
        });

        test(
          'when it lists its team, '
          'then the implementer is the second one.',
          () async {
            final team = await world.team.list(coordinator.token);

            expect(
              [for (final member in team) (member.name, member.chatId)],
              [('implementer', second.chatId)],
            );
          },
        );
      },
    );

    group('Given a coordinator with an implementer,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late Teammate implementer;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        implementer = await startIn(world, coordinator, 'implementer');
      });

      group('when the coordinator stops it,', () {
        late bool stopped;

        setUp(() async {
          stopped = await world.team.stop(coordinator.token, 'implementer');
        });

        test('then hc ends and removes its terminal.', () {
          expect(
            [
              for (final (method, params) in world.core.calls)
                if ((method == 'terminal.kill' || method == 'terminal.rm') &&
                    params['terminal'] == implementer.agent.id)
                  method,
            ],
            ['terminal.kill', 'terminal.rm'],
          );
        });

        test('then the stop says it stopped it.', () {
          expect(stopped, isTrue);
        });

        test('then its chat stays.', () {
          expect(world.agents.chat(implementer.chatId), isNotNull);
        });
      });

      group('when the coordinator stops it twice,', () {
        late bool stoppedAgain;
        late int before;
        late int after;

        setUp(() async {
          await world.team.stop(coordinator.token, 'implementer');
          await until(
            () => world.agents.chat(implementer.chatId)?.endedAt != null,
          );
          int kills() => world.core.calls
              .where((call) => call.$1 == 'terminal.kill')
              .length;
          before = kills();
          stoppedAgain = await world.team.stop(
            coordinator.token,
            'implementer',
          );
          after = kills();
        });

        test(
          'then the second stop says it had ended, and ends nothing more.',
          () {
            expect(stoppedAgain, isFalse);
            expect(after, before);
          },
        );
      });

      test(
        'when the implementer stops its coordinator, '
        'then it is refused: only a coordinator stops members.',
        () async {
          final failure = await failureOf(
            () => world.team.stop(implementer.token, 'coordinator'),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'only your coordinator stops members',
            ),
          );
        },
      );

      test(
        'when the coordinator stops a name none of its members has, '
        'then it is refused as not found.',
        () async {
          final failure = await failureOf(
            () => world.team.stop(coordinator.token, 'reviewer'),
          );

          expect(
            failure,
            agentError(AgentErrorKind.notFound, 'no reviewer in your team'),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
