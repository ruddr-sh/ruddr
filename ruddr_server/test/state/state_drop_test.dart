import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// S23's last line, as it's dropped.
const landed = 'S23 and A23 · landed as a7e19eb';

/// `ruddr state drop` (quiet.md, A dropped block stays a day and Done
/// today; state.md, Answers 3 and 4): a drop is the block's last version,
/// the block takes no write after it, and it goes at the first 06:00 local
/// after the drop, its row, then its folder, so its id starts anew.
void main() {
  withServerpod(
    'Dropping a block',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose block s23, "S23 and A23", names server-implementer at v1,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 14, 40),
            );
            coordinator = await world.coordinatorOf('app');
            implementer = await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              who: ['server-implementer'],
              markdown: 'Through the gate, in review',
            );
          });

          group(
            'when it drops s23 at 15:07 with "S23 and A23 · landed as a7e19eb",',
            () {
              late String line;
              late String stored;
              late Object? record;
              late List<StateBlock> rows;

              setUpAll(() async {
                world.clock = DateTime(2026, 11, 9, 15, 7);
                line = await world.state.drop(coordinator.token, 's23', landed);
                final folder = world.folderOf(coordinator, 's23');
                stored = await File('$folder/v2.md').readAsString();
                record = jsonDecode(
                  await File('$folder/v2.json').readAsString(),
                );
                rows = await world.rowsOf(coordinator);
              });

              test('then it prints "s23 · dropped".', () {
                expect(line, 's23 · dropped');
              });

              test('then its v2.md holds the last line.', () {
                expect(stored, landed);
              });

              test(
                'then v2.json records the drop, with the block\'s title and member.',
                () {
                  expect(record, {
                    'at': DateTime(
                      2026,
                      11,
                      9,
                      15,
                      7,
                    ).toUtc().toIso8601String(),
                    'title': 'S23 and A23',
                    'members': [
                      {
                        'name': 'server-implementer',
                        'chatId': implementer.chatId,
                      },
                    ],
                    'dropped': true,
                  });
                },
              );

              test(
                'then its row is at v2, changed and dropped at 15:07, its title and member kept.',
                () {
                  expect(
                    [
                      for (final row in rows)
                        [
                          row.latestVersion,
                          row.changedAt,
                          row.droppedAt,
                          row.title,
                          [for (final member in row.members) member.name],
                        ],
                    ],
                    [
                      [
                        2,
                        DateTime(2026, 11, 9, 15, 7).toUtc(),
                        DateTime(2026, 11, 9, 15, 7).toUtc(),
                        'S23 and A23',
                        ['server-implementer'],
                      ],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose block s23 was dropped and whose s24 is open,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 7),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            await world.state.drop(coordinator.token, 's23', landed);
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
          });

          test(
            'when it sets s23 again, '
            'then it is refused until s23 goes, and nothing is written.',
            () async {
              final error = await failureOf(
                () => world.state.set(
                  coordinator.token,
                  's23',
                  markdown: 'Reopened',
                ),
              );

              expect(
                [error, world.filesOf(coordinator, 's23')],
                [
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        's23 was dropped: it takes no write until it goes, at '
                            '06:00',
                      ),
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                ],
              );
            },
          );

          test(
            'when it drops s23 again, '
            'then it is refused until s23 goes, and nothing is written.',
            () async {
              final error = await failureOf(
                () => world.state.drop(coordinator.token, 's23', landed),
              );

              expect(
                [error, world.filesOf(coordinator, 's23')],
                [
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        's23 was dropped: it takes no write until it goes, at '
                            '06:00',
                      ),
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                ],
              );
            },
          );

          test(
            'when it drops now, '
            'then it is refused, since the headline is never dropped.',
            () async {
              final error = await failureOf(
                () => world.state.drop(coordinator.token, 'now', 'Done'),
              );

              expect(
                error,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                    .having(
                      (e) => e.message,
                      'message',
                      'now is the headline: it is never dropped',
                    ),
              );
            },
          );

          test(
            'when it drops s99, a block it never set, '
            'then it is refused as not found.',
            () async {
              final error = await failureOf(
                () => world.state.drop(coordinator.token, 's99', 'Done'),
              );

              expect(
                error,
                isA<AgentException>()
                    .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                    .having(
                      (e) => e.message,
                      'message',
                      "no block s99 in your chat's state",
                    ),
              );
            },
          );

          test(
            'when it drops s24 with a blank last line, '
            'then it is refused, and s24 stays open.',
            () async {
              final error = await failureOf(
                () => world.state.drop(coordinator.token, 's24', ' '),
              );

              expect(
                [
                  error,
                  [
                    for (final row in await world.rowsOf(coordinator))
                      if (row.block == 's24') row.droppedAt,
                  ],
                ],
                [
                  isA<AgentException>()
                      .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
                      .having(
                        (e) => e.message,
                        'message',
                        "a drop names the block's last line: state drop s24 "
                            "'<last line>'",
                      ),
                  [null],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23 was dropped at 18:00 on 9 November,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 18);
            await world.state.drop(coordinator.token, 's23', landed);
          });

          group(
            'when the clock reaches 05:59 on 10 November, and it shows its state,',
            () {
              late String shown;
              late List<String> files;

              setUpAll(() async {
                world.ringAt(DateTime(2026, 11, 10, 5, 59));
                shown = await world.state.show(coordinator.token);
                files = world.filesOf(coordinator, 's23');
              });

              test('then s23 is still under Done today.', () {
                expect(shown, 'done today: s23 · $landed');
              });

              test('then its folder still holds its versions.', () {
                expect(files, ['v1.json', 'v1.md', 'v2.json', 'v2.md']);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23 was dropped at 18:00 on 9 November, and the app watching its chat,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 18);
            await world.state.drop(coordinator.token, 's23', landed);
            events = await world.watching(coordinator.chatId);
          });

          group(
            'when the state\'s timer fires with the clock at 06:00 on 10 November,',
            () {
              late List<StateBlock> rows;
              late bool folder;

              setUpAll(() async {
                world.ringAt(DateTime(2026, 11, 10, 6));
                await until(
                  () =>
                      events.any((event) => event.kind == StateEventKind.gone),
                );
                await until(
                  () => world.filesOf(coordinator, 's23').isEmpty,
                );
                rows = await world.rowsOf(coordinator);
                folder = Directory(
                  world.folderOf(coordinator, 's23'),
                ).existsSync();
              });

              test('then the app is told s23 is gone.', () {
                expect(
                  [
                    for (final event in events.skip(1))
                      (event.kind, event.gone),
                  ],
                  [(StateEventKind.gone, 's23')],
                );
              });

              test('then its row is gone.', () {
                expect(rows, isEmpty);
              });

              test('then its folder is gone.', () {
                expect(folder, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23 was dropped at 18:00 on 9 November, and the state\'s row deletes held,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Completer<void> deleting;
          late Completer<void> release;
          var held = false;

          setUpAll(() async {
            deleting = Completer<void>();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17),
              stateSessions: <T>(action) async {
                if (held && T == StateBlock) {
                  held = false;
                  deleting.complete();
                  await release.future;
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 18);
            await world.state.drop(coordinator.token, 's23', landed);
            held = true;
          });

          group(
            'when the state\'s timer fires with the clock at 06:00 on 10 November,',
            () {
              late List<String> filesDuring;
              late List<StateBlock> rowsDuring;
              late List<StateBlock> rowsAfter;

              setUpAll(() async {
                world.ringAt(DateTime(2026, 11, 10, 6));
                await deleting.future;
                filesDuring = world.filesOf(coordinator, 's23');
                rowsDuring = await world.rowsOf(coordinator);
                release.complete();
                await until(() => world.filesOf(coordinator, 's23').isEmpty);
                rowsAfter = await world.rowsOf(coordinator);
              });

              test(
                'then its folder is still whole while its row\'s delete waits.',
                () {
                  expect(
                    [filesDuring, for (final row in rowsDuring) row.block],
                    [
                      ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                      's23',
                    ],
                  );
                },
              );

              test('then its row and its folder go.', () {
                expect(
                  [rowsAfter, world.filesOf(coordinator, 's23')],
                  [isEmpty, isEmpty],
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23 was dropped at 05:00 on 10 November, and the app watching its chat,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> events;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 10, 4, 30),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 10, 5);
            await world.state.drop(coordinator.token, 's23', landed);
            events = await world.watching(coordinator.chatId);
          });

          test(
            'when the state\'s timer fires with the clock at 06:00 that same morning, '
            'then s23 goes.',
            () async {
              world.ringAt(DateTime(2026, 11, 10, 6));
              await until(
                () => events.any((event) => event.kind == StateEventKind.gone),
              );

              expect(await world.rowsOf(coordinator), isEmpty);
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23, dropped at 18:00 on 9 November, went at 06:00 on 10 November,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 18);
            await world.state.drop(coordinator.token, 's23', landed);
            world.ringAt(DateTime(2026, 11, 10, 6));
            await until(() => world.filesOf(coordinator, 's23').isEmpty);
          });

          group(
            'when it sets s23 titled "S23 · Retry" from "Back in review",',
            () {
              late String line;
              late List<String> files;
              late List<StateBlock> rows;

              setUpAll(() async {
                world.clock = DateTime(2026, 11, 10, 9);
                line = await world.state.set(
                  coordinator.token,
                  's23',
                  title: 'S23 · Retry',
                  markdown: 'Back in review',
                );
                files = world.filesOf(coordinator, 's23');
                rows = await world.rowsOf(coordinator);
              });

              test('then it prints "s23 · v1".', () {
                expect(line, 's23 · v1');
              });

              test('then its folder holds that version alone.', () {
                expect(files, ['v1.json', 'v1.md']);
              });

              test(
                'then its new row is open, at v1, titled "S23 · Retry".',
                () {
                  expect(
                    [
                      for (final row in rows)
                        (
                          row.block,
                          row.latestVersion,
                          row.droppedAt,
                          row.title,
                        ),
                    ],
                    [('s23', 1, null, 'S23 · Retry')],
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
