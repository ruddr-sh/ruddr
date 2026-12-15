import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import '../support/sessions.dart';

/// A chat's row says when you last saw it (S82; A67b: the app calls
/// `chats.seen` as a chat shows and as it stops showing, so news that comes
/// while you're in it leaves no dot): the server's clock then, from any
/// device, on every device, kept across restarts.
void main() {
  withServerpod('When you saw a chat', (builder, endpoints) {
    /// The services of [world] behind the endpoints, for this group.
    void serve(ChatWorld world) {
      RuddrServices.agents = world.agents;
      RuddrServices.chatList = world.list;
      addTearDown(() {
        RuddrServices.agents = null;
        RuddrServices.chatList = null;
      });
    }

    /// What a device watching the rail gets, as it comes, its snapshot
    /// waited for. Followed until the group ends.
    Future<List<ChatListEvent>> watching() async {
      final events = <ChatListEvent>[];
      final subscription = endpoints.chats
          .watchList(asOwner(builder))
          .listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    /// Chat [chatId]'s row as [events] last told it, in a snapshot or a
    /// change.
    ChatListRow rowIn(List<ChatListEvent> events, int chatId) => [
      for (final event in events) ...[...?event.rows, ?event.row],
    ].lastWhere((row) => row.chatId == chatId);

    group('Given a live chat never seen,', () {
      late int chatId;

      setUpAll(() async {
        final world = await ChatWorld.start(builder);
        serve(world);
        chatId = (await world.launch()).chatId;
      });

      test(
        'when a device watches the rail, '
        'then its row has no seenAt.',
        () async {
          final events = await watching();

          expect(rowIn(events, chatId).seenAt, isNull);
        },
      );
    });

    group('Given a live chat never seen, at 09:00,', () {
      late int chatId;

      setUpAll(() async {
        final world = await ChatWorld.start(
          builder,
          now: () => DateTime.utc(2026, 11, 12, 9),
        );
        serve(world);
        chatId = (await world.launch()).chatId;
      });

      group(
        'when the desktop and the phone watch the rail, and the desktop marks it seen through chats.seen,',
        () {
          late List<ChatListEvent> desktop;
          late List<ChatListEvent> phone;
          late Chat? stored;

          setUpAll(() async {
            desktop = await watching();
            phone = await watching();
            await endpoints.chats.seen(asOwner(builder), chatId);
            await until(
              () => [desktop, phone].every(
                (events) => rowIn(events, chatId).seenAt != null,
              ),
            );
            stored = await Chat.db.findById(builder.build(), chatId);
          });

          test(
            'then the desktop and the phone are told it was seen at 09:00.',
            () {
              expect(
                [rowIn(desktop, chatId).seenAt, rowIn(phone, chatId).seenAt],
                [DateTime.utc(2026, 11, 12, 9), DateTime.utc(2026, 11, 12, 9)],
              );
            },
          );

          test('then the chat row keeps 09:00.', () {
            expect(stored?.seenAt, DateTime.utc(2026, 11, 12, 9));
          });
        },
      );
    });

    group(
      'Given a live chat the desktop saw at 09:00, the desktop watching the rail,',
      () {
        var clock = DateTime.utc(2026, 11, 12, 9);
        late int chatId;
        late List<ChatListEvent> desktop;

        setUpAll(() async {
          final world = await ChatWorld.start(builder, now: () => clock);
          serve(world);
          chatId = (await world.launch()).chatId;
          await endpoints.chats.seen(asOwner(builder), chatId);
          desktop = await watching();
        });

        group(
          'when the phone marks it seen at 09:05, as it stops showing it,',
          () {
            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await endpoints.chats.seen(asOwner(builder), chatId);
              await until(
                () =>
                    rowIn(desktop, chatId).seenAt ==
                    DateTime.utc(2026, 11, 12, 9, 5),
              );
            });

            test('then the desktop is told it was seen at 09:05.', () {
              expect(
                rowIn(desktop, chatId).seenAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            });
          },
        );
      },
    );

    group('Given a chat you saw at 09:00,', () {
      late int chatId;

      setUpAll(() async {
        final before = await ChatWorld.start(
          builder,
          now: () => DateTime.utc(2026, 11, 12, 9),
        );
        chatId = (await before.launch()).chatId;
        await before.agents.seen(chatId);
        await before.close();
      });

      test(
        'when the server starts again, '
        'then its row says it was seen at 09:00.',
        () async {
          final world = await ChatWorld.start(builder);
          await until(() => world.list.rowOf(chatId) != null);

          expect(
            world.list.rowOf(chatId)!.seenAt,
            DateTime.utc(2026, 11, 12, 9),
          );
        },
      );
    });

    group('Given the server,', () {
      setUpAll(() async {
        serve(await ChatWorld.start(builder));
      });

      test(
        'when a chat it has none of is marked seen, '
        'then it is refused as not found.',
        () async {
          Object? failure;
          try {
            await endpoints.chats.seen(asOwner(builder), 987654321);
          } on Object catch (error) {
            failure = error;
          }

          expect(
            failure,
            isA<AgentException>()
                .having((e) => e.kind, 'kind', AgentErrorKind.notFound)
                .having((e) => e.message, 'message', 'no chat 987654321'),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
