import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A chat's message asked for by its id, as a reply you began on another device
// asks for the one it's on (A626).

/// Search's id on the server.
const search = 2;

void main() {
  test("Given Search's agent's message far back in its chat, "
      'when the app asks for it by its id, '
      'then it has its words and its time.', () async {
    final api = FakeApi()
      ..messages[(search, 'lamp')] = wire.ChatItem(
        id: 'lamp',
        kind: wire.ChatItemKind.assistantText,
        at: DateTime.utc(2026, 11, 6, 9),
        text: 'The lamp stays lit.',
        truncated: false,
        running: false,
        queued: false,
      );

    final message = await backendOver(
      api,
    ).message(const ChatId(search), 'lamp');

    expect(
      message,
      isA<AgentMessage>()
          .having((each) => each.id, 'id', 'lamp')
          .having((each) => each.text, 'text', 'The lamp stays lit.')
          .having(
            (each) => each.at.toUtc(),
            'at',
            DateTime.utc(2026, 11, 6, 9),
          ),
    );
  });

  test("Given a message Search doesn't have, "
      'when the app asks for it by its id, '
      "then it's refused in the server's words.", () async {
    final asked = backendOver(
      FakeApi(),
    ).message(const ChatId(search), 'none-such');

    await expectLater(
      asked,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'no message none-such in chat $search',
        ),
      ),
    );
  });
}
