import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// A team's agent writes its headline alone (S367; state-r3/p1 A;
/// state.md, What the agent writes): Ruddr writes a team's items from its
/// units, so a coordinator with a member, or a member, writes no item,
/// block or drop, and is told in one line what to do instead.
void main() {
  withServerpod(
    'A team\'s agent writes its headline alone',
    (sessionBuilder, endpoints) {
      final refused = agentError(
        AgentErrorKind.invalid,
        "Ruddr writes a team's items from its units: write your headline "
        "alone, state set now <<'MD'",
      );

      group(
        'Given a coordinator with a member, server-implementer, '
        'and its headline "Round 3 under way",',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('app');
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Round 3 under way',
            );
          });

          group('when its agent writes the feature sync with state item,', () {
            late Object? failure;

            setUpAll(() async {
              failure = await failureOf(
                () => world.state.item(
                  coordinator.token,
                  'sync',
                  kind: StateItemKind.feature,
                  title: 'Batch sync',
                  markdown: 'Checks pass',
                ),
              );
            });

            test(
              'then the call is refused, saying what to do instead (state-r3/p1 A).',
              () {
                expect(failure, refused);
              },
            );

            test('then its state holds no sync (state-r3/p1 A).', () async {
              expect(
                [
                  for (final row in await world.rowsOf(coordinator)) row.block,
                ],
                ['now'],
              );
            });
          });

          test(
            'when its agent sets the block s24 with state set, '
            'then the call is refused, saying what to do instead (state-r3/p1 A).',
            () async {
              final failure = await failureOf(
                () => world.state.set(
                  coordinator.token,
                  's24',
                  title: 'S24',
                  markdown: 'Through the gate',
                ),
              );

              expect(failure, refused);
            },
          );

          test(
            'when its agent puts sync up next with state next, '
            'then the call is refused, saying what to do instead (state-r3/p1 A).',
            () async {
              final failure = await failureOf(
                () => world.state.next(
                  coordinator.token,
                  'sync',
                  kind: StateItemKind.feature,
                  title: 'Batch sync',
                  line: 'After the queue',
                ),
              );

              expect(failure, refused);
            },
          );

          test(
            'when its agent moves sync to done with state done, '
            'then the call is refused, saying what to do instead (state-r3/p1 A).',
            () async {
              final failure = await failureOf(
                () =>
                    world.state.done(coordinator.token, 'sync', 'Checks pass'),
              );

              expect(failure, refused);
            },
          );

          test(
            'when its agent drops sync with state drop, '
            'then the call is refused, saying what to do instead (state-r3/p1 A).',
            () async {
              final failure = await failureOf(
                () => world.state.drop(coordinator.token, 'sync', 'Gone'),
              );

              expect(failure, refused);
            },
          );

          group('when its agent sets its headline to "Round 3 landed",', () {
            late String line;

            setUpAll(() async {
              line = await world.state.set(
                coordinator.token,
                'now',
                markdown: 'Round 3 landed',
              );
            });

            test(
              'then it says the headline\'s new version, v2 (state-r3/p1 A).',
              () {
                expect(line, 'now · v2');
              },
            );

            test(
              'then the chat\'s headline is "Round 3 landed" (state-r3/p1 A).',
              () {
                expect(
                  world.state.headlineOf(coordinator.chatId)?.text,
                  'Round 3 landed',
                );
              },
            );
          });
        },
      );

      group('Given a coordinator\'s member, server-implementer,', () {
        late StateWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 7, 12),
          );
          final coordinator = await world.coordinatorOf('app');
          member = await world.memberOf(
            coordinator,
            'implementer',
            name: 'server-implementer',
          );
        });

        test(
          'when its agent writes the feature sync with state item, '
          'then the call is refused, saying what to do instead (state-r3/p1 A).',
          () async {
            final failure = await failureOf(
              () => world.state.item(
                member.token,
                'sync',
                kind: StateItemKind.feature,
                title: 'Batch sync',
                markdown: 'Checks pass',
              ),
            );

            expect(failure, refused);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
