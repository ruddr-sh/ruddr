import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// An item's history (design page 8, An item open; S75): each of its
/// versions a line on it, the latest first, with its time, from its folder
/// after a restart as before it. A fact or a flag out of the panel keeps it
/// past Clear all, which removes what's done.
void main() {
  withServerpod(
    "An item's history",
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose feature conflict was designed at 13:30, built at 15:10, moved to review at 17:48, and asked for two fixes there at 18:02,',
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
              markdown: 'Designed: per-field merges, as you chose',
            );
            world.clock = DateTime(2026, 11, 11, 15, 10);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown:
                  'Built: last-writer-wins per field, with the losing values '
                  'kept',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'Moved to review: the server half passed its checks',
            );
            world.clock = DateTime(2026, 11, 11, 18, 2);
            await world.state.item(
              coordinator.token,
              'conflict',
              markdown: 'Review asked for two fixes',
            );
          });

          test(
            'when the State panel opens conflict, '
            'then conflict\'s lines are its history, the latest first, each with its time.',
            () async {
              final view = await world.wholeOf(coordinator, 'conflict');

              expect(
                [
                  for (final line in view.lines)
                    (line.version, line.text, line.at),
                ],
                [
                  (
                    4,
                    'Review asked for two fixes',
                    DateTime(2026, 11, 11, 18, 2).toUtc(),
                  ),
                  (
                    3,
                    'Moved to review: the server half passed its checks',
                    DateTime(2026, 11, 11, 17, 48).toUtc(),
                  ),
                  (
                    2,
                    'Built: last-writer-wins per field, with the losing values '
                        'kept',
                    DateTime(2026, 11, 11, 15, 10).toUtc(),
                  ),
                  (
                    1,
                    'Designed: per-field merges, as you chose',
                    DateTime(2026, 11, 11, 13, 30).toUtc(),
                  ),
                ],
              );
            },
          );

          group(
            'when the server restarts and the State panel opens conflict,',
            () {
              late StateBlockView view;

              setUpAll(() async {
                await world.restart(at: DateTime(2026, 11, 11, 18, 40));
                view = await world.wholeOf(coordinator, 'conflict');
              });

              test('then its folder gives the same history.', () {
                expect(
                  [for (final line in view.lines) (line.version, line.text)],
                  [
                    (4, 'Review asked for two fixes'),
                    (3, 'Moved to review: the server half passed its checks'),
                    (
                      2,
                      'Built: last-writer-wins per field, with the losing values '
                          'kept',
                    ),
                    (1, 'Designed: per-field merges, as you chose'),
                  ],
                );
              });

              test('then the feature stands as it did: in progress.', () {
                expect(
                  [view.kind, view.upNext, view.droppedAt],
                  [StateItemKind.feature, false, null],
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature conflict is up next, and whose v2, putting it in progress, lost its row\'s write,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Object? writeFailure;
          late List<StateBlock> rowsBefore;
          var failing = false;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 15, 10),
              stateSessions: <T>(action) async {
                if (failing && T == StateBlock) {
                  failing = false;
                  throw StateError('the server stopped');
                }
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.next(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              line: 'After the schema',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            failing = true;
            writeFailure = await failureOf(
              () => world.state.item(
                coordinator.token,
                'conflict',
                markdown: 'Designing per-field merges',
              ),
            );
            rowsBefore = await world.rowsOf(coordinator);
          });

          group('when the server restarts,', () {
            late List<StateBlock> rows;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 11, 18));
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
              'then its row, at v1 up next until then, catches up to v2: the feature in progress.',
              () {
                expect(
                  [
                    for (final row in [...rowsBefore, ...rows])
                      [row.block, row.latestVersion, row.kind, row.upNext],
                  ],
                  [
                    ['conflict', 1, StateItemKind.feature, true],
                    ['conflict', 2, StateItemKind.feature, false],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator that took its fact release and its flag ci out of the panel, and finished its fix crash, all at 19:00 on 11 November,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.2 on pub.dev',
            );
            await world.state.flag(
              coordinator.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            await world.state.item(
              coordinator.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              markdown: 'Next for the reviewer: a guard',
            );
            world.clock = DateTime(2026, 11, 11, 19);
            await world.state.drop(coordinator.token, 'release', null);
            await world.state.drop(coordinator.token, 'ci', null);
            await world.state.done(
              coordinator.token,
              'crash',
              'Merged to main',
            );
          });

          test(
            'when you clear Done at 07:00 on 12 November, '
            'then only crash goes: release and ci keep their rows and their histories.',
            () async {
              world.clock = DateTime(2026, 11, 12, 7);
              await world.state.clearDone(coordinator.chatId);

              expect(
                [
                  [
                    for (final row in await world.rowsOf(coordinator))
                      row.block,
                  ],
                  world.filesOf(coordinator, 'release'),
                  world.filesOf(coordinator, 'ci'),
                  world.filesOf(coordinator, 'crash'),
                ],
                [
                  ['release', 'ci'],
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                  isEmpty,
                ],
              );
            },
          );

          test(
            'when the server restarts at 07:00 on 12 November, '
            'then all three keep their rows and their histories, crash still done.',
            () async {
              await world.restart(at: DateTime(2026, 11, 12, 7));

              expect(
                [
                  [
                    for (final row in await world.rowsOf(coordinator))
                      (row.block, row.droppedAt),
                  ],
                  world.filesOf(coordinator, 'release'),
                  world.filesOf(coordinator, 'ci'),
                  world.filesOf(coordinator, 'crash'),
                ],
                [
                  [
                    ('release', DateTime(2026, 11, 11, 19).toUtc()),
                    ('ci', DateTime(2026, 11, 11, 19).toUtc()),
                    ('crash', DateTime(2026, 11, 11, 19).toUtc()),
                  ],
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                  ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature grok was written at 16:34, 16:37 and 17:53, each time with the owner\'s same words, "Hold the Cursor work.",',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late StateBlockView view;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 3, 16, 34),
            );
            coordinator = await world.coordinatorOf('grok');
            await world.state.item(
              coordinator.token,
              'grok',
              kind: StateItemKind.feature,
              title: 'Grok replaces Cursor',
              markdown: 'Hold the Cursor work.',
            );
            for (final at in [
              DateTime(2026, 12, 3, 16, 37),
              DateTime(2026, 12, 3, 17, 53),
            ]) {
              world.clock = at;
              await world.state.item(
                coordinator.token,
                'grok',
                markdown: 'Hold the Cursor work.',
              );
            }
          });

          group('when the State panel opens grok,', () {
            setUpAll(() async {
              view = await world.wholeOf(coordinator, 'grok');
            });

            test(
              'then grok\'s history has one line, the owner\'s words at 16:34.',
              () {
                expect(
                  [
                    for (final line in view.lines)
                      (line.version, line.text, line.at),
                  ],
                  [
                    (
                      1,
                      'Hold the Cursor work.',
                      DateTime(2026, 12, 3, 16, 34).toUtc(),
                    ),
                  ],
                );
              },
            );

            test('then grok keeps its three versions, at v3.', () {
              expect(
                [view.version, world.filesOf(coordinator, 'grok')],
                [
                  3,
                  [
                    'v1.json',
                    'v1.md',
                    'v2.json',
                    'v2.md',
                    'v3.json',
                    'v3.md',
                  ],
                ],
              );
            });
          });
        },
      );

      group(
        'Given a coordinator whose feature conflict said "Built", then "In review", then "Built" again,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 3, 16),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Built',
            );
            for (final words in ['In review', 'Built']) {
              await world.state.item(
                coordinator.token,
                'conflict',
                markdown: words,
              );
            }
          });

          test(
            'when the State panel opens conflict, '
            'then each of the three is a line of its history, the newest first.',
            () async {
              final view = await world.wholeOf(coordinator, 'conflict');

              expect(
                [for (final line in view.lines) (line.version, line.text)],
                [(3, 'Built'), (2, 'In review'), (1, 'Built')],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature grok says the owner\'s words, "Hold the Cursor work.", read by you up to them,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 3, 16, 34),
            );
            coordinator = await world.coordinatorOf('grok');
            await world.memberOf(coordinator, 'reviewer', name: 'reviewer');
            await world.state.item(
              coordinator.token,
              'grok',
              kind: StateItemKind.feature,
              title: 'Grok replaces Cursor',
              markdown: 'Hold the Cursor work.',
            );
            await world.state.read(coordinator.chatId, 'grok', 1);
          });

          group(
            'when its agent writes the same words again, putting the reviewer on it,',
            () {
              late StateBlockView view;

              setUpAll(() async {
                await world.state.item(
                  coordinator.token,
                  'grok',
                  who: ['reviewer'],
                  markdown: 'Hold the Cursor work.',
                );
                view = await world.viewOf(coordinator, 'grok');
              });

              test('then grok has the reviewer on it, at v2.', () {
                expect(
                  [
                    [for (final member in view.members) member.name],
                    view.version,
                  ],
                  [
                    ['reviewer'],
                    2,
                  ],
                );
              });

              test('then grok carries no news since you read it.', () {
                expect(view.news, isNull);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose flag ci, "Builds take an hour", was read, then taken out of the panel,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.flag(
              coordinator.token,
              'ci',
              'CI is slow',
              'Builds take an hour',
            );
            await world.state.read(coordinator.chatId, 'ci', 1);
            await world.state.drop(coordinator.token, 'ci', null);
          });

          test(
            'when it flags ci again with the same words, '
            'then ci shows as new since v1 you read.',
            () async {
              await world.state.flag(
                coordinator.token,
                'ci',
                'CI is slow',
                'Builds take an hour',
              );

              final view = await world.viewOf(coordinator, 'ci');
              expect(view.news?.readVersion, 1);
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature retry was done with "Retries hold", and read so,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'retry',
              kind: StateItemKind.feature,
              title: 'Retries',
              markdown: 'Retrying on a timeout',
            );
            await world.state.done(coordinator.token, 'retry', 'Retries hold');
            await world.state.read(coordinator.chatId, 'retry', 2);
          });

          test(
            'when its agent writes "Retries hold" again, putting it back in progress, '
            'then retry shows as new since v2 you read.',
            () async {
              await world.state.item(
                coordinator.token,
                'retry',
                markdown: 'Retries hold',
              );

              final view = await world.viewOf(coordinator, 'retry');
              expect(view.news?.readVersion, 2);
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature sync said "All checks passed", read so,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'sync',
              kind: StateItemKind.feature,
              title: 'Batch sync',
              markdown: 'All checks passed',
            );
            await world.state.read(coordinator.chatId, 'sync', 1);
          });

          group('when its agent marks it done with the same words,', () {
            late StateBlockView view;

            setUpAll(() async {
              world.clock = DateTime(2026, 12, 7, 12, 1);
              await world.state.done(
                coordinator.token,
                'sync',
                'All checks passed',
              );
              view = await world.wholeOf(coordinator, 'sync');
            });

            test('then sync\'s history holds the words once, v1.', () {
              expect(
                [for (final line in view.lines) (line.version, line.text)],
                [(1, 'All checks passed')],
              );
            });

            test('then sync shows as finished since v1 you read.', () {
              expect(
                [view.news?.readVersion, view.news?.finished],
                [1, true],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
