import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_client/server_lacks.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_find.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// The Find among your chats on the wire (A630 over S836's chats.findSaid):
// each chat where the words were said, its last word, and a server that
// can't look.

/// What the server found in the chat [chat] at nine, by the item [id].
wire.ChatSaid saidIn(
  int chat, {
  String id = 'message-1',
  wire.ChatFoundKind kind = wire.ChatFoundKind.agent,
  wire.ChatFoundKind said = wire.ChatFoundKind.agent,
}) => wire.ChatSaid(
  chatId: chat,
  newest: wire.ChatFoundItem(
    itemId: id,
    kind: kind,
    at: DateTime.utc(2026, 12, 3, 9),
    text: 'The tide turns at nine.',
    marks: [wire.ChatFoundMark(start: 4, end: 8)],
  ),
  at: DateTime.utc(2026, 12, 4, 9),
  said: said,
  count: 3,
);

void main() {
  group("Given a Find of 'the tide' among your chats,", () {
    late FakeApi api;
    late List<MessagesFound> told;
    late List<Object> errors;
    late bool over;

    setUp(() async {
      api = FakeApi();
      told = [];
      errors = [];
      over = false;
      final listening = backendOver(api)
          .findInMessages('the tide')
          .listen(told.add, onError: errors.add, onDone: () => over = true);
      addTearDown(listening.cancel);
      await pumpEventQueue();
    });

    test('when it starts, '
        'then the server is asked for them as you typed them.', () {
      expect(api.calls, [
        ['findInMessages', 'the tide'],
      ]);
    });

    test(
      "when the server finds three in one of Search's threads, yours the newest, "
      "then the app has the thread's line, your message's own time and side, and how many.",
      () async {
        api.messagesFinds.single.add(
          wire.ChatsFound(
            chats: [
              saidIn(
                2,
                id: 'thread:7',
                kind: wire.ChatFoundKind.thread,
                said: wire.ChatFoundKind.yours,
              ),
            ],
            done: false,
          ),
        );
        await pumpEventQueue();

        expect(told.last.chats, [
          MessagesIn(
            chat: const ChatId(2),
            newest: FoundItem(
              itemId: 'thread:7',
              kind: FoundKind.thread,
              at: DateTime.utc(2026, 12, 3, 9),
              text: 'The tide turns at nine.',
            ),
            at: DateTime.utc(2026, 12, 4, 9),
            by: FoundKind.yours,
            count: 3,
          ),
        ]);
        expect(told.last.done, isFalse);
      },
    );

    test(
      'when the server finds a chat whose newest is of a kind the app has no word for, and another, '
      'then the app has the other alone.',
      () async {
        api.messagesFinds.single.add(
          wire.ChatsFound(
            chats: [
              saidIn(2, kind: wire.ChatFoundKind.unknown),
              saidIn(5),
            ],
            done: false,
          ),
        );
        await pumpEventQueue();

        expect(
          [for (final said in told.last.chats) said.chat],
          [const ChatId(5)],
        );
      },
    );

    test('when the server says its last word, '
        'then the app has it, and the Find ends.', () async {
      api.messagesFinds.single.add(wire.ChatsFound(chats: [], done: true));
      await api.messagesFinds.single.close();
      await pumpEventQueue();

      expect((told.last.done, over), (true, true));
    });

    test('when the server is from before it could look in messages, '
        'then the app has a last word with none, and no error.', () async {
      api.messagesFinds.single.addError(const ServerLacks('chats.findSaid'));
      await api.messagesFinds.single.close();
      await pumpEventQueue();

      expect(
        (told.single.chats.length, told.single.done, errors.length),
        (0, true, 0),
      );
    });

    test('when the server refuses it, '
        "then the app has the server's words of why.", () async {
      api.messagesFinds.single.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'Its disk is full',
        ),
      );
      await pumpEventQueue();

      expect(
        errors.single,
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Its disk is full.',
        ),
      );
    });
  });
}
