import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// An item's history (design page 8, An item open; S75): each of its
/// versions a line on it, the latest first, with its time and the step it
/// was at, from its folder after a restart as before it. A fact or a flag
/// out of the panel keeps it past Clear all, which removes what's done.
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
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Design',
              markdown: 'Designed: per-field merges, as you chose',
            );
            world.clock = DateTime(2026, 11, 11, 15, 10);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Build',
              markdown:
                  'Built: last-writer-wins per field, with the losing values '
                  'kept',
            );
            world.clock = DateTime(2026, 11, 11, 17, 48);
            await world.state.item(
              coordinator.token,
              'conflict',
              at: 'Review',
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
            'when the app watches its chat, '
            'then conflict\'s lines are its history, the latest first, each with its time and step.',
            () async {
              final view = await world.viewOf(coordinator, 'conflict');

              expect(
                [
                  for (final line in view.lines)
                    (line.version, line.text, line.at, line.step),
                ],
                [
                  (
                    4,
                    'Review asked for two fixes',
                    DateTime(2026, 11, 11, 18, 2).toUtc(),
                    'Review',
                  ),
                  (
                    3,
                    'Moved to review: the server half passed its checks',
                    DateTime(2026, 11, 11, 17, 48).toUtc(),
                    'Review',
                  ),
                  (
                    2,
                    'Built: last-writer-wins per field, with the losing values '
                        'kept',
                    DateTime(2026, 11, 11, 15, 10).toUtc(),
                    'Build',
                  ),
                  (
                    1,
                    'Designed: per-field merges, as you chose',
                    DateTime(2026, 11, 11, 13, 30).toUtc(),
                    'Design',
                  ),
                ],
              );
            },
          );

          group('when the server restarts and the app watches its chat,', () {
            late StateBlockView view;

            setUpAll(() async {
              await world.restart(at: DateTime(2026, 11, 11, 18, 40));
              view = await world.viewOf(coordinator, 'conflict');
            });

            test(
              'then its folder gives the same history, each line with its step.',
              () {
                expect(
                  [for (final line in view.lines) (line.version, line.step)],
                  [(4, 'Review'), (3, 'Review'), (2, 'Build'), (1, 'Design')],
                );
              },
            );

            test(
              'then the feature stands as it did: at Review of its steps.',
              () {
                expect(
                  [view.kind, view.steps, view.step, view.upNext],
                  [
                    StateItemKind.feature,
                    ['Design', 'Build', 'Review', 'Ship'],
                    'Review',
                    false,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose feature conflict is at Build, and whose v2, at Review, lost its row\'s write,',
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
            failing = true;
            writeFailure = await failureOf(
              () => world.state.item(
                coordinator.token,
                'conflict',
                at: 'Review',
                markdown: 'Moved to review',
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
              'then its row, at v1 at Build until then, catches up to v2: the feature, its steps, at Review.',
              () {
                expect(
                  [
                    for (final row in [...rowsBefore, ...rows])
                      [
                        row.block,
                        row.latestVersion,
                        row.kind,
                        row.steps,
                        row.step,
                        row.upNext,
                      ],
                  ],
                  [
                    [
                      'conflict',
                      1,
                      StateItemKind.feature,
                      ['Design', 'Build', 'Review', 'Ship'],
                      'Build',
                      false,
                    ],
                    [
                      'conflict',
                      2,
                      StateItemKind.feature,
                      ['Design', 'Build', 'Review', 'Ship'],
                      'Review',
                      false,
                    ],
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
              at: 'Review',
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
