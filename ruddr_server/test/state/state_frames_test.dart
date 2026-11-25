import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// A block's frames and its whole (S154, S193): a chat's model carries each
/// block as its first frame draws it, in its state and in each change, its
/// newest line, its news since you read it and a release fact's week, read
/// from its folder; the State panel opens it whole, every line the newest
/// first, before a restart and after it.
void main() {
  withServerpod(
    "A block's frames and its whole",
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose feature conflict has five versions, one an hour from 13:00, and you read it up to v2,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 13),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              markdown: 'Designed',
            );
            for (final (hour, line) in [
              (14, 'Built'),
              (15, 'In review'),
              (16, 'Fixes asked'),
              (17, 'Fixed'),
            ]) {
              world.clock = DateTime(2026, 11, 11, hour);
              await world.state.item(
                coordinator.token,
                'conflict',
                markdown: line,
              );
            }
            await world.state.read(coordinator.chatId, 'conflict', 2);
          });

          group('when its chat\'s model takes its state,', () {
            late StateBlockView frame;

            setUp(() async {
              final (:state, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );
              frame = state.blocks.singleWhere(
                (block) => block.block == 'conflict',
              );
            });

            test('then conflict\'s frame carries its newest line alone.', () {
              expect(
                [for (final line in frame.lines) (line.version, line.text)],
                [(5, 'Fixed')],
              );
            });

            test(
              'then its news carries v5, v4 and v3, the newest first, since v2 you read.',
              () {
                expect(
                  [
                    frame.news?.readVersion,
                    [
                      for (final line in frame.news?.lines ?? <StateLine>[])
                        (line.version, line.text, line.at),
                    ],
                  ],
                  [
                    2,
                    [
                      (5, 'Fixed', DateTime(2026, 11, 11, 17).toUtc()),
                      (4, 'Fixes asked', DateTime(2026, 11, 11, 16).toUtc()),
                      (3, 'In review', DateTime(2026, 11, 11, 15).toUtc()),
                    ],
                  ],
                );
              },
            );
          });

          group(
            'when its coordinator writes v6, "Merged", at 18:00 while its chat\'s model follows its changes,',
            () {
              late StateBlockView changed;

              setUp(() async {
                final told = <StateEvent>[];
                final changes = world.state.changes.listen((change) {
                  if (change.chatId == coordinator.chatId) {
                    told.add(change.event);
                  }
                });
                addTearDown(changes.cancel);
                world.clock = DateTime(2026, 11, 11, 18);
                await world.state.item(
                  coordinator.token,
                  'conflict',
                  markdown: 'Merged',
                );
                changed = StateWorld.lastViewOf(told, 'conflict')!;
              });

              test('then the change carries "Merged" alone, v6.', () {
                expect(
                  [for (final line in changed.lines) (line.version, line.text)],
                  [(6, 'Merged')],
                );
              });

              test(
                'then its news carries v6, v5, v4 and v3, the newest first, since v2 you read.',
                () {
                  expect(
                    [
                      changed.news?.readVersion,
                      [
                        for (final line in changed.news?.lines ?? <StateLine>[])
                          (line.version, line.text),
                      ],
                    ],
                    [
                      2,
                      [
                        (6, 'Merged'),
                        (5, 'Fixed'),
                        (4, 'Fixes asked'),
                        (3, 'In review'),
                      ],
                    ],
                  );
                },
              );
            },
          );

          group('when the State panel opens conflict,', () {
            late StateBlockView whole;

            setUp(() async {
              whole = await world.wholeOf(coordinator, 'conflict');
            });

            test(
              'then its whole history comes, the newest first, each with its time.',
              () {
                expect(
                  [
                    for (final line in whole.lines)
                      (line.version, line.text, line.at),
                  ],
                  [
                    (5, 'Fixed', DateTime(2026, 11, 11, 17).toUtc()),
                    (4, 'Fixes asked', DateTime(2026, 11, 11, 16).toUtc()),
                    (3, 'In review', DateTime(2026, 11, 11, 15).toUtc()),
                    (2, 'Built', DateTime(2026, 11, 11, 14).toUtc()),
                    (1, 'Designed', DateTime(2026, 11, 11, 13).toUtc()),
                  ],
                );
              },
            );
          });

          group(
            'when the server restarts at 18:00 and the State panel opens conflict,',
            () {
              late StateBlockView whole;

              setUp(() async {
                await world.restart(at: DateTime(2026, 11, 11, 18));
                whole = await world.wholeOf(coordinator, 'conflict');
              });

              test('then the same history comes, the newest first.', () {
                expect(
                  [for (final line in whole.lines) (line.version, line.text)],
                  [
                    (5, 'Fixed'),
                    (4, 'Fixes asked'),
                    (3, 'In review'),
                    (2, 'Built'),
                    (1, 'Designed'),
                  ],
                );
              });
            },
          );
        },
      );

      group(
        'Given a coordinator whose fact release, "Released", was 0.9.0 on 11-20 and 0.9.1 on 11-25,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 20, 10),
            );
            coordinator = await world.coordinatorOf('pub');
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.0 on pub.dev',
            );
            world.clock = DateTime(2026, 11, 25, 10);
            await world.state.fact(
              coordinator.token,
              'release',
              'Released',
              '0.9.1 on pub.dev',
            );
          });

          test(
            'when 0.9.2 is written on 11-29 while its chat\'s model follows its changes, '
            'then the change carries the week\'s releases, 0.9.2 then 0.9.1.',
            () async {
              final told = <StateEvent>[];
              final changes = world.state.changes.listen((change) {
                if (change.chatId == coordinator.chatId) told.add(change.event);
              });
              addTearDown(changes.cancel);
              world.clock = DateTime(2026, 11, 29, 10);
              await world.state.fact(
                coordinator.token,
                'release',
                'Released',
                '0.9.2 on pub.dev',
              );
              final changed = StateWorld.lastViewOf(told, 'release')!;

              expect(
                [for (final line in changed.lines) (line.version, line.text)],
                [(3, '0.9.2 on pub.dev'), (2, '0.9.1 on pub.dev')],
              );
            },
          );

          test(
            'when 0.9.2 is written on 11-29 and its chat\'s model takes its state on 11-30, '
            'then release\'s frame carries the week\'s releases, 0.9.2 then 0.9.1.',
            () async {
              world.clock = DateTime(2026, 11, 29, 10);
              await world.state.fact(
                coordinator.token,
                'release',
                'Released',
                '0.9.2 on pub.dev',
              );
              world.clock = DateTime(2026, 11, 30, 12);
              final (:state, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );
              final frame = state.blocks.singleWhere(
                (block) => block.block == 'release',
              );

              expect(
                [for (final line in frame.lines) (line.version, line.text)],
                [(3, '0.9.2 on pub.dev'), (2, '0.9.1 on pub.dev')],
              );
            },
          );

          test(
            'when 0.9.2 is written on 11-29 and its chat\'s model takes its state on 12-10, '
            'then release\'s frame carries its newest line alone, none in the week.',
            () async {
              world.clock = DateTime(2026, 11, 29, 10);
              await world.state.fact(
                coordinator.token,
                'release',
                'Released',
                '0.9.2 on pub.dev',
              );
              world.clock = DateTime(2026, 12, 10, 12);
              final (:state, told: _) = await world.state.stateOf(
                coordinator.chatId,
              );
              final frame = state.blocks.singleWhere(
                (block) => block.block == 'release',
              );

              expect(
                [for (final line in frame.lines) (line.version, line.text)],
                [(3, '0.9.2 on pub.dev')],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
