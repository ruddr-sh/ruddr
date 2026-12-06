import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/held_folders.dart';
import 'support/state_world.dart';

/// Clear all as a chat's state is read (S349): a read takes the chat's
/// rows in one step and reads their versions after, outside the writes,
/// so an item it took is read whole, and its folder goes once that read is
/// done.
void main() {
  withServerpod(
    'Clearing Done as the state is read',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose fix retry is done at "Merged to main", '
        'and a read of its state waiting at retry\'s folder,',
        () {
          late StateWorld world;
          late Teammate chat;
          late String retry;
          late HeldFolders held;
          late Future<({ChatState state, int told})> reading;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 6, 9),
            );
            chat = await world.coordinatorOf('sync');
            await world.state.item(
              chat.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              markdown: 'Capping the backoff',
            );
            await world.state.done(chat.token, 'retry', 'Merged to main');
            retry = world.folderOf(chat, 'retry');
            held = HeldFolders((path) => path == retry);
            reading = held.run(() => world.state.stateOf(chat.chatId));
            await held.reached;
          });

          group(
            'when Clear all is asked, '
            'and the read goes on once Clear all waits for it or has removed retry\'s folder,',
            () {
              late ChatState state;

              setUpAll(() async {
                final clearing = world.state.clearDone(chat.chatId);
                await until(
                  () =>
                      world.logLines.contains(
                        'chat ${chat.chatId}\'s retry: its folder goes once the '
                        'read of it under way is done',
                      ) ||
                      !Directory(retry).existsSync(),
                  what: 'Clear all to wait for the read or remove retry',
                );
                held.open();
                state = (await reading).state;
                await clearing;
              });

              test('then the read holds retry at "Merged to main".', () {
                expect(
                  [
                    for (final block in state.blocks)
                      [block.block, for (final line in block.lines) line.text],
                  ],
                  [
                    ['retry', 'Merged to main'],
                  ],
                );
              });

              test('then retry\'s folder is gone.', () {
                expect(Directory(retry).existsSync(), isFalse);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
