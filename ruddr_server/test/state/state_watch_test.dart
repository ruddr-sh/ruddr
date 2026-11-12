import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// S24's first line, with its detail.
const throughTheGate =
    'Through the gate, in review\n'
    'The server-reviewer has it, with the pause tests.';

/// S24's next line.
const roundThree = 'Review round 3 · server-reviewer';

/// The app's half of the state (quiet.md, The state and Since you looked;
/// state.md, Answer 6): `state.watch(chatId)` streams a chat's blocks, then
/// each change, and `state.seen(chatId, at)` keeps the newest version time
/// the app showed you, never moved back.
void main() {
  withServerpod(
    'Watching the state',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator with its members server-implementer and server-reviewer, whose s24, naming both, is at v2 and whose headline came after it,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            coordinator = await world.coordinatorOf('app');
            implementer = await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.memberOf(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              who: ['server-implementer', 'server-reviewer'],
              markdown: throughTheGate,
            );
            world.clock = DateTime(2026, 11, 9, 17, 2);
            await world.state.set(
              coordinator.token,
              's24',
              markdown: roundThree,
            );
            world.clock = DateTime(2026, 11, 9, 17, 5);
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Landing round 2\nS25 next.',
            );
          });

          group('when the app watches its chat,', () {
            late StateEvent snapshot;

            setUpAll(() async {
              snapshot = await endpoints.state
                  .watch(sessionBuilder, coordinator.chatId)
                  .first;
            });

            test(
              'then the snapshot holds s24, then the headline, each with its title, members, lines newest first without their details, and when it changed, neither dropped.',
              () {
                expect(
                  [
                    snapshot.kind,
                    for (final block in snapshot.blocks!)
                      [
                        block.block,
                        block.title,
                        [
                          for (final member in block.members)
                            (member.name, member.chatId),
                        ],
                        [
                          for (final line in block.lines)
                            (line.version, line.text, line.at),
                        ],
                        block.changedAt,
                        block.droppedAt,
                      ],
                  ],
                  [
                    StateEventKind.snapshot,
                    [
                      's24',
                      'S24 · Pause one agent',
                      [
                        ('server-implementer', implementer.chatId),
                        ('server-reviewer', reviewer.chatId),
                      ],
                      [
                        (2, roundThree, DateTime(2026, 11, 9, 17, 2).toUtc()),
                        (
                          1,
                          'Through the gate, in review',
                          DateTime(2026, 11, 9, 15, 20).toUtc(),
                        ),
                      ],
                      DateTime(2026, 11, 9, 17, 2).toUtc(),
                      null,
                    ],
                    [
                      'now',
                      null,
                      <(String, int)>[],
                      [
                        (
                          1,
                          'Landing round 2',
                          DateTime(2026, 11, 9, 17, 5).toUtc(),
                        ),
                      ],
                      DateTime(2026, 11, 9, 17, 5).toUtc(),
                      null,
                    ],
                  ],
                );
              },
            );

            test('then it holds no seen mark.', () {
              expect(snapshot.seenAt, isNull);
            });
          });
        },
      );

      group(
        'Given the app watching a coordinator\'s chat and a second coordinator\'s,',
        () {
          late StateWorld world;
          late Teammate first;
          late List<StateEvent> events;
          late List<StateEvent> others;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 7),
            );
            first = await world.coordinatorOf('app');
            final second = await world.coordinatorOf('site');
            events = await world.watching(first.chatId);
            others = await world.watching(second.chatId);
          });

          group(
            'when the first sets s23 titled "S23 and A23", '
            'then drops it at 15:30,',
            () {
              setUpAll(() async {
                await world.state.set(
                  first.token,
                  's23',
                  title: 'S23 and A23',
                  markdown: 'Through the gate, in review',
                );
                world.clock = DateTime(2026, 11, 9, 15, 30);
                await world.state.drop(
                  first.token,
                  's23',
                  'S23 and A23 · landed as a7e19eb',
                );
                await until(() => events.length > 2);
              });

              test(
                'then the app is told s23 whole twice on the first chat: open at v1, then dropped at v2.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        [
                          event.kind,
                          event.block?.block,
                          event.block?.title,
                          [
                            for (final line in event.block!.lines) line.version,
                          ],
                          event.block?.droppedAt,
                        ],
                    ],
                    [
                      [
                        StateEventKind.changed,
                        's23',
                        'S23 and A23',
                        [1],
                        null,
                      ],
                      [
                        StateEventKind.changed,
                        's23',
                        'S23 and A23',
                        [2, 1],
                        DateTime(2026, 11, 9, 15, 30).toUtc(),
                      ],
                    ],
                  );
                },
              );

              test('then the second chat\'s watch is told nothing.', () {
                expect(
                  [for (final event in others) event.kind],
                  [StateEventKind.snapshot],
                );
              });
            },
          );
        },
      );

      group(
        'Given the app watching a coordinator\'s chat whose s24 is at v2,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            RuddrServices.state = world.state;
            addTearDown(() => RuddrServices.state = null);
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            world.clock = DateTime(2026, 11, 9, 17, 2);
            await world.state.set(
              coordinator.token,
              's24',
              markdown: roundThree,
            );
            events = await world.watching(coordinator.chatId);
          });

          group('when the app marks it seen at v2\'s time,', () {
            late StateEvent watchedAfter;

            setUpAll(() async {
              await endpoints.state.seen(
                sessionBuilder,
                coordinator.chatId,
                events.first.blocks!.single.lines.first.at,
              );
              await until(() => events.length > 2);
              watchedAfter = await world.state.watch(coordinator.chatId).first;
            });

            test(
              'then the app is told the mark, at v2\'s time, then s24 read, with no news.',
              () {
                expect(
                  [
                    for (final event in events.skip(1))
                      (
                        event.kind,
                        event.seenAt,
                        event.block?.block,
                        event.block?.news,
                      ),
                  ],
                  [
                    (
                      StateEventKind.seen,
                      DateTime(2026, 11, 9, 17, 2).toUtc(),
                      null,
                      null,
                    ),
                    (StateEventKind.changed, null, 's24', null),
                  ],
                );
              },
            );

            test('then a new watch\'s snapshot holds the mark.', () {
              expect(watchedAfter.seenAt, DateTime(2026, 11, 9, 17, 2).toUtc());
            });
          });
        },
      );

      group(
        'Given the app watching a coordinator\'s chat whose s24 is at v2, marked seen at v2\'s time,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            world.clock = DateTime(2026, 11, 9, 17, 2);
            await world.state.set(
              coordinator.token,
              's24',
              markdown: roundThree,
            );
            events = await world.watching(coordinator.chatId);
            await world.state.seen(
              coordinator.chatId,
              DateTime(2026, 11, 9, 17, 2).toUtc(),
            );
            await until(() => events.length > 2);
          });

          group(
            'when a call from another device, sent before, marks it seen at v1\'s time,',
            () {
              late StateEvent watchedAfter;

              setUpAll(() async {
                await world.state.seen(
                  coordinator.chatId,
                  DateTime(2026, 11, 9, 15, 20).toUtc(),
                );
                watchedAfter = await world.state
                    .watch(coordinator.chatId)
                    .first;
              });

              test('then the mark stays at v2\'s time.', () {
                expect(
                  watchedAfter.seenAt,
                  DateTime(2026, 11, 9, 17, 2).toUtc(),
                );
              });

              test(
                'then the app is told of no mark but the first, with s24 read by it.',
                () {
                  expect(
                    [
                      for (final event in events.skip(1))
                        (event.kind, event.seenAt, event.block?.block),
                    ],
                    [
                      (
                        StateEventKind.seen,
                        DateTime(2026, 11, 9, 17, 2).toUtc(),
                        null,
                      ),
                      (StateEventKind.changed, null, 's24'),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s s24 written at a time with microseconds, and its chat marked seen at that version\'s time as the stream gave it,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17, 2, 5, 123, 456),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: throughTheGate,
            );
            final shown = await world.state.watch(coordinator.chatId).first;
            await world.state.seen(
              coordinator.chatId,
              shown.blocks!.single.lines.single.at,
            );
          });

          group('when the server restarts and the app watches the chat,', () {
            late StateEvent snapshot;

            setUpAll(() async {
              await world.restart();
              snapshot = await world.state.watch(coordinator.chatId).first;
            });

            test(
              'then the mark is the time of the line it was given, so s24 counts as seen.',
              () {
                expect(
                  snapshot.seenAt,
                  snapshot.blocks!.single.lines.single.at,
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
