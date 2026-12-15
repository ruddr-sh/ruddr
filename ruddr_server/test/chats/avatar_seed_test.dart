import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import '../support/sessions.dart';

/// A chat's avatar seed (SPEC §6, §12.2, §12.3): the app's, or one the
/// server draws, kept on the chat row and given on the rail's row.
void main() {
  withServerpod('A chat\'s avatar seed', (sessionBuilder, endpoints) {
    /// [stream]'s events as they come, cancelled after the test or group.
    List<ChatListEvent> collect(Stream<ChatListEvent> stream) {
      final events = <ChatListEvent>[];
      final subscription = stream.listen(events.add);
      addTearDown(subscription.cancel);
      return events;
    }

    /// The row of [chatId] as the events last told it.
    ChatListRow? rowIn(List<ChatListEvent> events, int chatId) {
      ChatListRow? row;
      for (final event in events) {
        for (final candidate in [...?event.rows, ?event.row]) {
          if (candidate.chatId == chatId) row = candidate;
        }
      }
      return row;
    }

    Future<Chat> chatRow(int chatId) async =>
        (await Chat.db.findById(sessionBuilder.build(), chatId))!;

    group('Given a watched list,', () {
      late ChatWorld world;
      late List<ChatListEvent> events;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        events = collect(world.list.watchList());
        await until(() => events.isNotEmpty);
      });

      group('when Claude is launched with the seed a7k2,', () {
        late Chat chat;
        late ChatListRow row;

        setUp(() async {
          final agent = await world.launch(avatarSeed: 'a7k2');
          await until(() => rowIn(events, agent.chatId) != null);
          chat = await chatRow(agent.chatId);
          row = rowIn(events, agent.chatId)!;
        });

        test('then its chat row keeps a7k2.', () {
          expect(chat.avatarSeed, 'a7k2');
        });

        test('then its row in the list gives a7k2.', () {
          expect(row.avatarSeed, 'a7k2');
          expect(row.toJson()['avatarSeed'], 'a7k2');
          expect(ChatListRow.fromJson(row.toJson()).avatarSeed, 'a7k2');
        });
      });

      group('when Claude is launched without a seed,', () {
        late Chat chat;
        late ChatListRow row;

        setUp(() async {
          final agent = await world.launch();
          await until(() => rowIn(events, agent.chatId) != null);
          chat = await chatRow(agent.chatId);
          row = rowIn(events, agent.chatId)!;
        });

        test(
          'then its chat row keeps one the server drew, as the app draws one.',
          () {
            expect(chat.avatarSeed, matches(RegExp(r'^a[0-9a-z]{3}$')));
          },
        );

        test('then its row in the list gives that seed.', () {
          expect(row.avatarSeed, chat.avatarSeed);
          expect(row.toJson()['avatarSeed'], chat.avatarSeed);
        });
      });

      test(
        'when Codex is launched with an empty seed, '
        'then its chat and wire rows keep one the server drew.',
        () async {
          final agent = await world.launch(
            kind: AgentKind.codex,
            avatarSeed: '',
          );
          final chat = await chatRow(agent.chatId);
          await until(() => rowIn(events, agent.chatId) != null);
          final row = rowIn(events, agent.chatId)!;

          expect(chat.avatarSeed, matches(RegExp(r'^a[0-9a-z]{3}$')));
          expect(row.avatarSeed, chat.avatarSeed);
          expect(row.toJson()['avatarSeed'], chat.avatarSeed);
        },
      );
    });

    group(
      'Given a chat from before seeds were kept, whose row the migration gave its id\'s seed,',
      () {
        late Chat chat;
        late ChatWorld world;

        setUpAll(() async {
          final session = sessionBuilder.build();
          chat = await Chat.db.insertRow(
            session,
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/demo',
                createdAt: DateTime.utc(2026, 11, 7, 6),
              ),
              AgentColumns(
                hcAddress: 't90',
                endedAt: DateTime.utc(2026, 11, 7, 7),
              ),
            ),
          );
          chat = await Chat.db.updateRow(
            session,
            chat.copyWith(avatarSeed: 'chat ${chat.id}'),
          );
          world = await ChatWorld.start(sessionBuilder);
        });

        group('when the list is watched,', () {
          late List<ChatListEvent> events;

          setUpAll(() async {
            events = collect(world.list.watchList());
            await until(() => rowIn(events, chat.id!) != null);
          });

          test(
            'then its row gives that seed, the one the app drew it with.',
            () {
              expect(rowIn(events, chat.id!)!.avatarSeed, 'chat ${chat.id}');
            },
          );
        });
      },
    );

    group(
      'Given an ended chat launched with a seed containing spaces, quotes and Unicode,',
      () {
        late int chatId;
        late ChatWorld first;
        const seed = "owner's 🌱 seed";

        setUpAll(() async {
          first = await ChatWorld.start(sessionBuilder);
          final agent = await first.launch(avatarSeed: seed);
          chatId = agent.chatId;
          await first.agents.stop(agent.id);
          await first.close();
        });

        group(
          'when the server restarts and a device subscribes to its list,',
          () {
            late Chat stored;
            late ChatListRow row;
            late ChatListRow decoded;

            setUpAll(() async {
              final restarted = await ChatWorld.start(sessionBuilder);
              final events = collect(restarted.list.watchList());
              await until(() => rowIn(events, chatId) != null);
              stored = await chatRow(chatId);
              row = rowIn(events, chatId)!;
              final encoded = jsonEncode(events.first.toJson());
              final snapshot = ChatListEvent.fromJson(
                jsonDecode(encoded) as Map<String, dynamic>,
              );
              decoded = snapshot.rows!.singleWhere(
                (candidate) => candidate.chatId == chatId,
              );
            });

            test('then the saved seed stays exactly as requested.', () {
              expect(stored.agentState.endedAt, isNotNull);
              expect(stored.avatarSeed, seed);
            });

            test(
              'then the ended row and the serialized snapshot carry the same seed.',
              () {
                expect(row.avatarSeed, seed);
                expect(decoded.avatarSeed, seed);
              },
            );
          },
        );
      },
    );

    group('Given a server serving its endpoints,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        RuddrServices.agents = world.agents;
        addTearDown(() => RuddrServices.agents = null);
      });

      test(
        'when the app launches Claude through agents.launch with the seed q3zx, '
        'then the chat row keeps q3zx.',
        () async {
          final folder = await scratchFolder();
          final agent = await endpoints.agents.launch(
            asOwner(sessionBuilder),
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: folder.path,
              avatarSeed: 'q3zx',
            ),
          );
          final chat = await chatRow(agent.chatId);

          expect(chat.avatarSeed, 'q3zx');
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
