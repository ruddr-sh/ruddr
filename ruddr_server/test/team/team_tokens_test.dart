import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/tokens.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// Each agent the app launches gets a token of its own for the agents'
/// CLI, in RUDDR_TOKEN (SPEC §8, §20), and the chat row keeps only its
/// hash.
void main() {
  withServerpod('The agents\' tokens', (sessionBuilder, _) {
    group('Given a server,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
      });

      group('when it launches two chats,', () {
        late List<String> tokens;
        late List<Chat?> rows;

        setUpAll(() async {
          final first = await world.launch();
          final second = await world.launch();
          tokens = [
            tokenOf(world.core, first.chatId),
            tokenOf(world.core, second.chatId),
          ];
          rows = [
            await Chat.db.findById(sessionBuilder.build(), first.chatId),
            await Chat.db.findById(sessionBuilder.build(), second.chatId),
          ];
        });

        test('then each agent gets a token of its own.', () {
          expect(tokens.toSet(), hasLength(2));
        });

        test(
          'then each row keeps its token\'s SHA-256, and not the token.',
          () {
            expect(
              [
                for (final (i, row) in rows.indexed)
                  (
                    row?.tokenHash,
                    jsonEncode(row?.toJson()).contains(tokens[i]),
                  ),
              ],
              [
                for (final token in tokens) (tokenHashOf(token), false),
              ],
            );
          },
        );

        test('then what the app reads of a chat holds no hash.', () {
          expect(
            [for (final row in rows) row?.toJsonForProtocol()['tokenHash']],
            [null, null],
          );
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
