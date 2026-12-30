import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import 'note_images_client_test.dart' show RecordingClient, backendOver;

// A chat read by itself (A455) takes its decisions and pages as their cards
// read them, as the chats' models' stream does: whole, those of a chat with
// hundreds would take longer on a slow network than every other chat. It
// asks for its messages first (A518), which a server from before S728
// doesn't know, and reads it whole. The server's own tests go on from there
// (ruddr_server/test/chats/model_cards_test.dart, messages_first_test.dart).

void main() {
  test(
    "Given the server's generated client, its calls recorded, "
    'when the app reads chat 12 by itself, '
    'then chat.model is called for it, naming cards and its messages first.',
    () async {
      final client = RecordingClient(
        wireModelOf(12, turn: wire.ChatTurn(items: [])),
      );

      await backendOver(client).model(const ChatId(12));

      final [call] = client.taken;
      expect((call.endpoint, call.method), ('chat', 'model'));
      expect(
        (
          chat: call.args['chatId'],
          cards: call.args['cards'],
          messagesFirst: call.args['messagesFirst'],
        ),
        (chat: 12, cards: true, messagesFirst: true),
      );
    },
  );

  test("Given the server's generated client, its calls recorded, "
      'when the app reads chat 12 by itself, '
      "then it asks for its team's recent units alone (S924).", () async {
    final client = RecordingClient(
      wireModelOf(12, turn: wire.ChatTurn(items: [])),
    );

    await backendOver(client).model(const ChatId(12));

    expect(client.taken.single.args['recentUnits'], isTrue);
  });
}
