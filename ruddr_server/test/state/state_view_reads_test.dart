import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/files_read.dart';
import 'support/state_world.dart';

/// A block's view reads a few of its versions, whatever their number
/// (S352): its newest line, and the version you read found among those
/// since by their records' times, never each one's read, so an item that
/// moved a thousand times since you marked it all read costs its chat's
/// model what one that moved twice does.
void main() {
  withServerpod(
    "A block's view's reads",
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose state was all marked read at 12:00, '
        'then whose feature short moved twice and whose feature long moved 1,000 times, a minute apart from 13:00,',
        () {
          // Both are new since the mark. A block that stood at the mark
          // searches its versions since for the one you read, by their
          // records' times: about log2 of their number, 11 reads at 1,000,
          // never a walk of each (S352, round 3).
          late StateWorld world;
          late Teammate coordinator;

          /// [block]'s folder, where its versions are.
          String folderOf(String block) =>
              '${world.directory}/state/${world.projectOf(coordinator)}/'
              '${coordinator.chatId}/$block';

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.seen(
              coordinator.chatId,
              DateTime(2026, 11, 11, 12).toUtc(),
            );
            var at = DateTime(2026, 11, 11, 13);
            for (final (block, moves) in [('short', 2), ('long', 1000)]) {
              for (var move = 1; move <= moves; move++) {
                world.clock = at = at.add(const Duration(minutes: 1));
                await world.state.item(
                  coordinator.token,
                  block,
                  kind: StateItemKind.feature,
                  title: 'The $block one',
                  markdown: 'Move $move',
                );
              }
            }
          });

          group('when its chat\'s model reads its state,', () {
            late FilesRead read;
            late Map<String, StateBlockView> views;

            setUpAll(() async {
              read = FilesRead();
              final (:state, told: _) = await read.run(
                () => world.state.stateOf(coordinator.chatId),
              );
              views = {for (final view in state.blocks) view.block: view};
            });

            test(
              'then long reads as many of its versions\' files as short.',
              () {
                expect(
                  read.inFolder(folderOf('long')),
                  read.inFolder(folderOf('short')),
                );
              },
            );

            test(
              'then long says it changed since v0 you read, at its newest line, "Move 1000".',
              () {
                final long = views['long']!;

                expect(
                  [
                    long.news?.readVersion,
                    [for (final line in long.lines) line.text],
                  ],
                  [
                    0,
                    ['Move 1000'],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose feature short said "Waiting on CI" twice and whose feature long said it 1,000 times, '
        'and each write after the first adds no line to its history (S331),',
        () {
          late StateWorld world;
          late Teammate coordinator;

          /// [block]'s folder, where its versions are.
          String folderOf(String block) =>
              '${world.directory}/state/${world.projectOf(coordinator)}/'
              '${coordinator.chatId}/$block';

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('sync');
            for (final (block, writes) in [('short', 2), ('long', 1000)]) {
              for (var write = 1; write <= writes; write++) {
                await world.state.item(
                  coordinator.token,
                  block,
                  kind: StateItemKind.feature,
                  title: 'The $block one',
                  markdown: 'Waiting on CI',
                );
              }
            }
          });

          group('when its chat\'s model reads its state,', () {
            late FilesRead read;
            late Map<String, StateBlockView> views;

            setUpAll(() async {
              read = FilesRead();
              final (:state, told: _) = await read.run(
                () => world.state.stateOf(coordinator.chatId),
              );
              views = {for (final view in state.blocks) view.block: view};
            });

            test(
              'then long reads as many of its versions\' files as short.',
              () {
                expect(
                  read.inFolder(folderOf('long')),
                  read.inFolder(folderOf('short')),
                );
              },
            );

            test('then long\'s newest line is its first, v1.', () {
              expect(
                [
                  for (final line in views['long']!.lines)
                    (line.version, line.text),
                ],
                [(1, 'Waiting on CI')],
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
