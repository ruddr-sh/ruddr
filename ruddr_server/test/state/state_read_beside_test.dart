import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/held_folders.dart';
import 'support/state_world.dart';

/// Reading an item of the state takes what it shows before its write (S600;
/// docs/probes/s597-slow-calls.md), so nothing else written waits for its
/// versions' files; and one that moved meanwhile is told as it stands then.
void main() {
  withServerpod(
    'Reading an item beside the state\'s writes',
    (sessionBuilder, _) {
      group(
        'Given a coordinator\'s feature picker at v2 as the server starts again, its versions slow to read, and an app told what changes in its chat,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> told;
          late HeldFolders held;

          /// Writes [markdown] as the feature [block]'s next version.
          Future<void> writes(String block, String markdown) =>
              world.state.item(
                coordinator.token,
                block,
                kind: StateItemKind.feature,
                title: 'The $block',
                markdown: markdown,
              );

          setUp(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 21, 9),
            );
            coordinator = await world.coordinatorOf('app');
            await writes('picker', 'Drawn');
            world.clock = DateTime(2026, 12, 21, 10);
            await writes('picker', 'Built');
            await world.restart();
            told = [];
            final changes = world.state.changes.listen((change) {
              if (change.chatId == coordinator.chatId) told.add(change.event);
            });
            addTearDown(changes.cancel);
            held = HeldFolders((path) => path.endsWith('/picker'));
            addTearDown(held.open);
          });

          test(
            'when you read picker at v2, and its agent writes the feature menu before picker\'s versions are read, '
            'then menu is told first, then picker, with no news.',
            () async {
              final reading = held.run(
                () => world.state.read(coordinator.chatId, 'picker', 2),
              );
              await untilDone(held.reached, 'picker\'s versions looked for');
              await untilDone(
                writes('menu', 'Drawn'),
                'menu written',
                within: const Duration(seconds: 30),
              );
              held.open();
              await reading;
              await until(() => told.length > 1, what: 'both told');

              expect(
                [
                  for (final event in told)
                    (event.block?.block, event.block?.news == null),
                ],
                [('menu', false), ('picker', true)],
              );
            },
          );

          test(
            'when you read picker at v2, and its agent writes its v3 before its versions are read, '
            'then picker is told last at v3, with news since the v2 you read.',
            () async {
              final reading = held.run(
                () => world.state.read(coordinator.chatId, 'picker', 2),
              );
              await untilDone(held.reached, 'picker\'s versions looked for');
              world.clock = DateTime(2026, 12, 21, 11);
              await untilDone(
                writes('picker', 'Shipped'),
                'picker\'s v3 written',
                within: const Duration(seconds: 30),
              );
              held.open();
              await reading;
              await until(() => told.length > 1, what: 'both told');

              final last = told.last.block;
              expect(
                (last?.block, last?.version, last?.news?.readVersion),
                ('picker', 3, 2),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
