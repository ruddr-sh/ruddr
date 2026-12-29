import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/holding_app.dart';
import 'support/model_world.dart';

/// The chats an app is told as it connects go one at a time (S820): what
/// comes to the server meanwhile, as an ask or an agent's line, is taken
/// between two of them, never after them all.
void main() {
  withServerpod(
    'The chats told as an app connects',
    (sessionBuilder, _) {
      group(
        'Given an app that went away holding twenty chats,',
        () {
          late ModelWorld world;
          late List<int> chats;
          late HoldingApp app;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            chats = await chatsOf(world, 20);
            app = HoldingApp()..opens(world);
            await app.caughtUp();
            await app.leaves();
          });

          test(
            'when it comes back, and something else comes to the server as its first chat is told, '
            'then that\'s taken before its last chat is.',
            () async {
              final told = <int>{};
              int? toldAsTaken;
              final stream = world.models
                  .watch(
                    cards: true,
                    holds: [
                      for (final MapEntry(key: chatId, value: mark)
                          in app.markOf.entries)
                        HeldChat(chatId: chatId, mark: mark),
                    ],
                  )
                  .listen((event) {
                    if (event.kind != ChatModelEventKind.held) return;
                    if (told.isEmpty) {
                      Timer.run(() => toldAsTaken = told.length);
                    }
                    told.add(event.chatId!);
                  });
              addTearDown(stream.cancel);
              await until(
                () => told.length == chats.length,
                what: 'every chat to be told',
              );

              expect(toldAsTaken, lessThan(chats.length));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
