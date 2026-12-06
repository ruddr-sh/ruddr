import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The question to settle the batch size on, its first option recommended.
const batchSize =
    '# 500 or 1000 per batch?\n'
    '## A. 500 {rec}\n'
    'Smaller retries.\n'
    '## B. 1000\n'
    'Fewer round trips.';

/// An item that waits on a decision (design page 8, An item that waits on
/// you; S75): `ruddr state item --waits <topic>/p<n>` names it, and the
/// item shows it while it waits, in Needs you or under Not blocking, and
/// none once it's settled, told to the app with no write.
void main() {
  withServerpod(
    'An item that waits on a decision',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose decision sync/p1, "500 or 1000 per batch?", waits on you,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 12),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            decisionId = world.decisions!
                .decisionIn(world.projectOf(coordinator), 'sync/p1')!
                .id!;
          });

          group(
            'when it puts batch in progress as the feature "Batch uploads", waiting on sync/p1,',
            () {
              late String line;
              late StateBlockView view;

              setUpAll(() async {
                line = await world.state.item(
                  coordinator.token,
                  'batch',
                  kind: StateItemKind.feature,
                  title: 'Batch uploads',
                  waits: 'sync/p1',
                  markdown: 'Server half built',
                );
                view = await world.viewOf(coordinator, 'batch');
              });

              test('then it prints "batch · v1".', () {
                expect(line, 'batch · v1');
              });

              test(
                'then the app reads batch waiting on sync/p1, by its row, with its question.',
                () {
                  expect(
                    [
                      view.waits?.decision,
                      view.waits?.decisionId,
                      view.waits?.question,
                    ],
                    ['sync/p1', decisionId, '500 or 1000 per batch?'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose decision sync/p1 goes on with A meanwhile, under Not blocking,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 12),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: false,
              goesOnWith: 'A',
              markdown: batchSize,
            );
          });

          test(
            'when it puts batch in progress waiting on sync/p1, '
            'then the app reads batch waiting on it.',
            () async {
              await world.state.item(
                coordinator.token,
                'batch',
                kind: StateItemKind.fix,
                title: 'Batch uploads',
                waits: 'sync/p1',
                markdown: 'Going on with 500 meanwhile',
              );
              final view = await world.viewOf(coordinator, 'batch');

              expect(view.waits?.decision, 'sync/p1');
            },
          );
        },
      );

      group(
        'Given a coordinator whose batch, at v1, waits on sync/p1, and the app watching its chat,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 12),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
            events = await world.watching(coordinator.chatId);
          });

          group('when the coordinator settles sync/p1 on A,', () {
            late StateBlockView told;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 11, 18, 30);
              await world.decisions!.settle(coordinator.token, 'sync/p1', [
                'A',
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.kind == StateEventKind.changed &&
                      event.block?.block == 'batch',
                ),
              );
              told = events
                  .lastWhere((event) => event.kind == StateEventKind.changed)
                  .block!;
            });

            test(
              'then the app is told batch changed, waiting on nothing.',
              () {
                expect([told.block, told.waits], ['batch', null]);
              },
            );

            test(
              'then batch is as it was, at v1 from 18:12: nothing was written.',
              () {
                expect(
                  [
                    for (final line in told.lines) line.version,
                    told.changedAt,
                    world.filesOf(coordinator, 'batch'),
                  ],
                  [
                    1,
                    DateTime(2026, 11, 11, 18, 12).toUtc(),
                    ['v1.json', 'v1.md'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose batch, "Batch uploads", waits on sync/p1, which waits on you,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 13, 18),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
          });

          group(
            'when the server restarts, the state starting before the decisions, and the app watches its chat again in between, and once more after,',
            () {
              late StateBlockView? watched;
              late StateBlockView? fresh;

              setUpAll(() async {
                late List<StateEvent> events;
                await world.restart(
                  beforeDecisions: () async {
                    events = await world.watching(coordinator.chatId);
                  },
                );
                // Each holds the wait once it's told (S349): a read never
                // waits for it.
                final again = await world.watching(coordinator.chatId);
                await until(
                  () => [events, again].every(
                    (told) =>
                        StateWorld.lastViewOf(told, 'batch')?.waits != null,
                  ),
                ).catchError((Object _) {});
                watched = StateWorld.lastViewOf(events, 'batch');
                fresh = StateWorld.lastViewOf(again, 'batch');
              });

              test(
                'then the app\'s watch from before the decisions shows batch waiting on sync/p1, as a new watch does.',
                () {
                  expect(
                    [watched?.waits?.decision, fresh?.waits?.decision],
                    ['sync/p1', 'sync/p1'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose batch waits on sync/p1, which waits on you,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 12),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
          });

          test(
            'when a later write on batch names no decision, '
            'then batch still waits on sync/p1.',
            () async {
              await world.state.item(
                coordinator.token,
                'batch',
                markdown: 'Client half started meanwhile',
              );
              final view = await world.viewOf(coordinator, 'batch');

              expect(view.waits?.decision, 'sync/p1');
            },
          );
        },
      );

      group(
        'Given a coordinator in the project "sync" with no decisions, and one in the project "site" whose decision sync/p1 waits on you,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 12),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            final site = await world.coordinatorOf('site');
            await world.decisions!.open(
              site.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
          });

          test(
            'when the first puts batch in progress waiting on sync/p1, '
            'then it is refused: its project has no such decision.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.fix,
                    title: 'Batch uploads',
                    waits: 'sync/p1',
                    markdown: 'Server half built',
                  ),
                ),
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.notFound,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      'no decision sync/p1 in your project',
                    ),
              );
            },
          );

          test(
            'when the first puts batch in progress waiting on "p1", '
            'then it is refused: that is no decision\'s id.',
            () async {
              expect(
                await failureOf(
                  () => world.state.item(
                    coordinator.token,
                    'batch',
                    kind: StateItemKind.fix,
                    title: 'Batch uploads',
                    waits: 'p1',
                    markdown: 'Server half built',
                  ),
                ),
                isA<AgentException>()
                    .having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.invalid,
                    )
                    .having(
                      (error) => error.message,
                      'message',
                      '"p1" is no decision\'s id: one is <topic>/<code>, as '
                          'sync/p3',
                    ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
