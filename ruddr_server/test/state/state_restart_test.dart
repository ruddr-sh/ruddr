import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// S23's last line, as it's dropped.
const landed = 'S23 and A23 · landed as a7e19eb';

/// The state after a stop (state.md, Answers 2 and 4): at the start each
/// row catches up to its folder's last version, a folder without its row
/// gets one, a row without its folder goes, and a dropped block past its
/// morning goes, its row then its folder; what a removal left aside is
/// never read as a block.
void main() {
  withServerpod(
    'The state after a restart',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose s24 is at v1, and whose v2, retitled "S24 · Pause one agent, round 2", lost its row\'s write,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Object? writeFailure;
          var failing = false;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 20),
              stateSessions: <T>(action) async {
                if (failing && T == StateBlock) {
                  failing = false;
                  throw StateError('the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            world.clock = DateTime(2026, 11, 9, 16, 31);
            failing = true;
            writeFailure = await failureOf(
              () => world.state.set(
                coordinator.token,
                's24',
                title: 'S24 · Pause one agent, round 2',
                markdown: 'Round 2: fix four, accept three',
              ),
            );
          });

          group('when the server restarts,', () {
            late List<StateBlock> rows;
            late StateEvent snapshot;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 9, 16, 40));
              rows = await world.rowsOf(coordinator);
              snapshot = await world.state.watch(coordinator.chatId).first;
            });

            test('then the interrupted write reported its failure.', () {
              expect(
                writeFailure,
                isA<StateError>().having(
                  (error) => error.message,
                  'message',
                  'the server stopped',
                ),
              );
            });

            test(
              'then its row is at v2, with v2\'s title and time.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [row.block, row.latestVersion, row.title, row.changedAt],
                  ],
                  [
                    [
                      's24',
                      2,
                      'S24 · Pause one agent, round 2',
                      DateTime(2026, 11, 9, 16, 31).toUtc(),
                    ],
                  ],
                );
              },
            );

            test('then the app is shown v2\'s line.', () {
              expect(
                [
                  for (final line in snapshot.blocks!.single.lines) line.text,
                ],
                [
                  'Round 2: fix four, accept three',
                  'Through the gate, in review',
                ],
              );
            });
          });
        },
      );

      group(
        'Given a coordinator whose first write of s25, titled "S25 · Projects and notes", lost its row\'s write,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Object? writeFailure;
          var failing = false;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 16, 40),
              stateSessions: <T>(action) async {
                if (failing && T == StateBlock) {
                  failing = false;
                  throw StateError('the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            failing = true;
            writeFailure = await failureOf(
              () => world.state.set(
                coordinator.token,
                's25',
                title: 'S25 · Projects and notes',
                markdown: 'Approved · lands after S24',
              ),
            );
          });

          group('when the server restarts,', () {
            late List<StateBlock> rows;

            setUpAll(() async {
              await world.restart();
              rows = await world.rowsOf(coordinator);
            });

            test('then the interrupted write reported its failure.', () {
              expect(
                writeFailure,
                isA<StateError>().having(
                  (error) => error.message,
                  'message',
                  'the server stopped',
                ),
              );
            });

            test(
              'then s25 gets its row, at v1, titled as written, pointing at its folder.',
              () {
                expect(
                  [
                    for (final row in rows)
                      [
                        row.block,
                        row.latestVersion,
                        row.title,
                        row.droppedAt,
                        row.folder,
                      ],
                  ],
                  [
                    [
                      's25',
                      1,
                      'S25 · Projects and notes',
                      null,
                      'state/${world.projectOf(coordinator)}/'
                          '${coordinator.chatId}/s25',
                    ],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose s24 and a24 are set, and whose s24\'s folder is gone,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 16, 40),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            await world.state.set(
              coordinator.token,
              'a24',
              title: 'A24 · Pause, in the app',
              markdown: 'Approved · lands with S24',
            );
            await Directory(
              world.folderOf(coordinator, 's24'),
            ).delete(recursive: true);
          });

          group('when the server restarts,', () {
            late List<StateBlock> rows;

            setUpAll(() async {
              await world.restart();
              rows = await world.rowsOf(coordinator);
            });

            test('then s24\'s row goes, and a24\'s stays.', () {
              expect([for (final row in rows) row.block], ['a24']);
            });
          });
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

          group('when the server restarts at 06:00 on 10 November,', () {
            late List<StateBlock> rows;
            late bool folder;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 10, 6));
              rows = await world.rowsOf(coordinator);
              folder = Directory(
                world.folderOf(coordinator, 's23'),
              ).existsSync();
            });

            test('then its row is gone.', () {
              expect(rows, isEmpty);
            });

            test('then its folder is gone.', () {
              expect(folder, isFalse);
            });
          });
        },
      );

      group(
        'Given a coordinator whose s23 was dropped at 18:00 on 9 November, and the server restarted at 20:00, with the app watching,',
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
            await world.restart(at: DateTime(2026, 11, 9, 20));
            events = await world.watching(coordinator.chatId);
          });

          group(
            'when the state\'s timer fires with the clock at 06:00 on 10 November,',
            () {
              late List<StateBlock> rows;

              setUpAll(() async {
                world.ringAt(DateTime(2026, 11, 10, 6));
                await until(
                  () =>
                      events.any((event) => event.kind == StateEventKind.gone),
                );
                rows = await world.rowsOf(coordinator);
              });

              test('then s23 goes, its row with it.', () {
                expect(
                  [
                    [
                      for (final event in events.skip(1))
                        (event.kind, event.gone),
                    ],
                    rows,
                  ],
                  [
                    [(StateEventKind.gone, 's23')],
                    isEmpty,
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose s23, dropped at 18:00 on 9 November, lost its row to the morning, its folder still there,',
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
            await world.state.close();
            for (final row in await world.rowsOf(coordinator)) {
              await StateBlock.db.deleteRow(sessionBuilder.build(), row);
            }
          });

          group('when the server restarts at 06:10 on 10 November,', () {
            late List<StateBlock> rows;
            late bool folder;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 10, 6, 10));
              rows = await world.rowsOf(coordinator);
              folder = Directory(
                world.folderOf(coordinator, 's23'),
              ).existsSync();
            });

            test('then s23 gets no row.', () {
              expect(rows, isEmpty);
            });

            test('then its folder goes.', () {
              expect(folder, isFalse);
            });
          });
        },
      );

      group(
        'Given a coordinator whose s24 is set, and a removal of its s23 stopped with the folder set aside as .s23.gone,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late String aside;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 10, 6),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            final chat = Directory(world.folderOf(coordinator, 's24')).parent;
            aside = '${chat.path}/.s23.gone';
            await Directory(aside).create();
            await File('$aside/v1.json').writeAsString(
              '{"at": "2026-11-09T20:00:00.000Z", "title": "S23 and A23", '
              '"members": [], "dropped": false}',
            );
            await File('$aside/v1.md').writeAsString('Through the gate');
          });

          group('when the server restarts,', () {
            late List<StateBlock> rows;
            late bool kept;

            setUpAll(() async {
              await world.restart();
              rows = await world.rowsOf(coordinator);
              kept = Directory(aside).existsSync();
            });

            test('then the folder set aside is deleted.', () {
              expect(kept, isFalse);
            });

            test('then only s24 has a row.', () {
              expect([for (final row in rows) row.block], ['s24']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
