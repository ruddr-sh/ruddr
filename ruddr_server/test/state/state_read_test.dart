import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Reading the state's items (design page 8, What changed is marked where
/// it stands; S75): `state.read(chatId, block, version)` reads one item up
/// to the version the app showed, as ✓ on its row, a rest on it or a click
/// on it does, and `state.seen(chatId, at)`, Mark all read, reads every
/// item up to the time of the newest version shown. Each is kept on the
/// server for every device, never moved back, and told to every device.
void main() {
  withServerpod(
    'Reading the state',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose feature conflict is at v3 and whose feature batch is at v1, neither read, and the app watching its chat on the desktop and on the phone,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> desktop;
          late List<StateEvent> phone;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13, 30),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
              markdown: 'Moved to review',
            );
            world.clock = DateTime(2026, 11, 11, 18, 12);
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Server half built',
            );
            world.clock = DateTime(2026, 11, 11, 18, 40);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
            desktop = await world.watching(coordinator.chatId);
            phone = await world.watching(coordinator.chatId);
          });

          group('when you read conflict at v3 on the desktop,', () {
            late StateEvent opened;

            setUpAll(() async {
              await endpoints.state.read(
                sessionBuilder,
                coordinator.chatId,
                'conflict',
                3,
              );
              await until(() => desktop.length > 1 && phone.length > 1);
              opened = await world.state.watch(coordinator.chatId).first;
            });

            test(
              'then both devices are told conflict alone, at v3, with no news.',
              () {
                expect(
                  [
                    for (final events in [desktop, phone])
                      [
                        for (final event in events.skip(1))
                          (
                            event.kind,
                            event.block?.block,
                            event.block?.version,
                            event.block?.news,
                          ),
                      ],
                  ],
                  [
                    [(StateEventKind.changed, 'conflict', 3, null)],
                    [(StateEventKind.changed, 'conflict', 3, null)],
                  ],
                );
              },
            );

            test(
              'then the phone opening the chat after finds conflict read and batch still new.',
              () {
                expect(
                  [
                    for (final view in opened.blocks!)
                      (view.block, view.news?.readVersion),
                  ],
                  [('conflict', null), ('batch', 0)],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose feature conflict is at v2, at Review, read at v2 on the phone, and then moved on with v3,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13, 30),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
              markdown: 'Moved to review',
            );
            await world.state.read(coordinator.chatId, 'conflict', 2);
            world.clock = DateTime(2026, 11, 11, 18, 40);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
          });

          test(
            'when the app watches its chat, '
            'then conflict is read at v2, at Review, with v3 since.',
            () async {
              final view = await world.viewOf(coordinator, 'conflict');

              expect(
                [
                  view.news?.readVersion,
                  view.news?.readStep,
                  [for (final line in view.news!.lines) line.version],
                ],
                [
                  2,
                  'Review',
                  [3],
                ],
              );
            },
          );

          group('when the server restarts and the app watches its chat,', () {
            late StateBlockView view;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 11, 19));
              view = await world.viewOf(coordinator, 'conflict');
            });

            test('then conflict is still read at v2, with v3 since.', () {
              expect(
                [
                  view.news?.readVersion,
                  [for (final line in view.news!.lines) line.version],
                ],
                [
                  2,
                  [3],
                ],
              );
            });
          });
        },
      );

      group(
        'Given a coordinator whose feature conflict is at v3, read at v3, and the app watching its chat,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13, 30),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Built: last-writer-wins per field',
            );
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
              markdown: 'Moved to review',
            );
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
            await world.state.read(coordinator.chatId, 'conflict', 3);
            events = await world.watching(coordinator.chatId);
          });

          group(
            'when a read from another device, sent before, reads conflict at v1,',
            () {
              late StateBlockView view;

              setUpAll(() async {
                await world.state.read(coordinator.chatId, 'conflict', 1);
                view = await world.viewOf(coordinator, 'conflict');
              });

              test('then conflict stays read at v3.', () {
                expect(view.news, isNull);
              });

              test('then the app is told nothing.', () {
                expect(
                  [for (final event in events) event.kind],
                  [StateEventKind.snapshot],
                );
              });
            },
          );

          test(
            'when you read conflict at v4, which it never had, '
            'then it is refused as not found.',
            () async {
              expect(
                await failureOf(
                  () => world.state.read(coordinator.chatId, 'conflict', 4),
                ),
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having((e) => e.message, 'message', 'conflict has no v4'),
              );
            },
          );

          test(
            'when you read conflict at v0, '
            'then it is refused as not found.',
            () async {
              expect(
                await failureOf(
                  () => world.state.read(coordinator.chatId, 'conflict', 0),
                ),
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having((e) => e.message, 'message', 'conflict has no v0'),
              );
            },
          );

          test(
            'when you read schema, an item it never wrote, '
            'then it is refused as not found.',
            () async {
              expect(
                await failureOf(
                  () => world.state.read(coordinator.chatId, 'schema', 1),
                ),
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having(
                      (e) => e.message,
                      'message',
                      "no item schema in chat ${coordinator.chatId}'s state",
                    ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature conflict was at v2 at 17:48 and whose feature batch was written at 18:12, neither read, whose conflict then moved on with v3 at 18:40, and the app watching its chat on the desktop and on the phone,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> desktop;
          late List<StateEvent> phone;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13, 30),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Built: last-writer-wins per field',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
              markdown: 'Moved to review',
            );
            world.clock = DateTime(2026, 11, 11, 18, 12);
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              markdown: 'Server half built',
            );
            world.clock = DateTime(2026, 11, 11, 18, 40);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'The reviewer is re-reviewing the two fixes',
            );
            desktop = await world.watching(coordinator.chatId);
            phone = await world.watching(coordinator.chatId);
          });

          group(
            'when you mark all read on the desktop up to 18:12, the newest you were shown before conflict\'s v3,',
            () {
              late StateEvent opened;

              setUpAll(() async {
                await endpoints.state.seen(
                  sessionBuilder,
                  coordinator.chatId,
                  DateTime(2026, 11, 11, 18, 12).toUtc(),
                );
                await until(() => desktop.length > 3 && phone.length > 3);
                opened = await world.state.watch(coordinator.chatId).first;
              });

              test(
                'then both devices are told the mark, then conflict read up to v2, then batch read.',
                () {
                  expect(
                    [
                      for (final events in [desktop, phone])
                        [
                          for (final event in events.skip(1))
                            (
                              event.kind,
                              event.seenAt,
                              event.block?.block,
                              event.block?.news?.readVersion,
                            ),
                        ],
                    ],
                    [
                      [
                        (
                          StateEventKind.seen,
                          DateTime(2026, 11, 11, 18, 12).toUtc(),
                          null,
                          null,
                        ),
                        (StateEventKind.changed, null, 'conflict', 2),
                        (StateEventKind.changed, null, 'batch', null),
                      ],
                      [
                        (
                          StateEventKind.seen,
                          DateTime(2026, 11, 11, 18, 12).toUtc(),
                          null,
                          null,
                        ),
                        (StateEventKind.changed, null, 'conflict', 2),
                        (StateEventKind.changed, null, 'batch', null),
                      ],
                    ],
                  );
                },
              );

              test(
                'then the phone opening the chat after finds conflict new since v2 at Review, with v3, and batch read.',
                () {
                  expect(
                    [
                      for (final view in opened.blocks!)
                        [
                          view.block,
                          view.news?.readVersion,
                          view.news?.readStep,
                          [
                            for (final line
                                in view.news?.lines ?? <StateLine>[])
                              line.version,
                          ],
                        ],
                    ],
                    [
                      [
                        'conflict',
                        2,
                        'Review',
                        [3],
                      ],
                      ['batch', null, null, <int>[]],
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
