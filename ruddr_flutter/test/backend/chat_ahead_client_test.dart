import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import 'note_images_client_test.dart' show RecordingClient, backendOver;

// A chat read by itself (A455) takes its decisions and pages as their cards
// read them, as the chats' models' stream does: whole, those of a chat with
// hundreds would take longer on a slow network than every other chat. The
// server's own tests go on from there
// (ruddr_server/test/chats/model_cards_test.dart).

void main() {
  test("Given the server's generated client, its calls recorded, "
      'when the app reads chat 12 by itself, '
      'then chat.model is called for it, naming cards.', () async {
    final client = RecordingClient(
      wireModelOf(12, turn: wire.ChatTurn(items: [])),
    );

    await backendOver(client).model(const ChatId(12));

    final [call] = client.taken;
    expect((call.endpoint, call.method), ('chat', 'model'));
    expect((call.args['chatId'], call.args['cards']), (12, true));
  });
}
