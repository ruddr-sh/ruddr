import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/heard.dart';
import 'note_images_client_test.dart' show RecordingClient, backendOver;

// The chats the app holds, named to the server as its stream of them opens
// (A460; S643), on the wire. The server's own tests go on from there
// (ruddr_server/test/chats/chat_marks_test.dart).

void main() {
  test(
    "Given the server's generated client, its calls recorded, and chat 12 held, marked twelve, "
    "when the app opens the chats' stream, "
    'then chats.watchModels is called naming chat 12 by its mark.',
    () async {
      final client = RecordingClient(wire.ChatLinks(artifacts: [], links: []));

      Heard(
        backendOver(
          client,
        ).watchModels(holds: () => {const ChatId(12): 'twelve'}),
      );
      await pumpEventQueue();

      final [call] = client.streamed;
      expect((call.endpoint, call.method), ('chats', 'watchModels'));
      expect(
        [
          for (final chat in call.args['holds'] as List<wire.HeldChat>)
            (chat.chatId, chat.mark),
        ],
        [(12, 'twelve')],
      );
    },
  );

  test(
    "Given the server's generated client, its calls recorded, and the app opening on chat 12, "
    "when the app opens the chats' stream, "
    'then chats.watchModels is called naming chat 12 as the one it shows (S840).',
    () async {
      final client = RecordingClient(wire.ChatLinks(artifacts: [], links: []));

      Heard(backendOver(client).watchModels(opens: () => const ChatId(12)));
      await pumpEventQueue();

      final [call] = client.streamed;
      expect(
        (call.endpoint, call.method, call.args['shows']),
        ('chats', 'watchModels', 12),
      );
    },
  );
}
