import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// A chat's role given after it's made, over the server (A119; S133's
// chats.setRole).

void main() {
  test('Given chat 3 over the server, '
      'when it is given reviewer, '
      'then the server is asked to give chat 3 reviewer.', () async {
    final api = FakeApi();

    await backendOver(api).setRole(const ChatId(3), 'reviewer');

    expect(api.calls, [
      ['setRole', 3, 'reviewer'],
    ]);
  });

  test('Given chat 3 over the server, '
      'when it is given no role, '
      'then the server is asked to give chat 3 none.', () async {
    final api = FakeApi();

    await backendOver(api).setRole(const ChatId(3), null);

    expect(api.calls, [
      ['setRole', 3, null],
    ]);
  });

  test('Given chat 3 over the server, its agent ended, '
      'when it is given reviewer, '
      "then the role is refused in the server's words.", () async {
    final api = FakeApi()
      ..roleRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.stopped,
        message:
            'chat 3 has ended: a role is for a chat that runs or is paused',
      );

    final refusal = backendOver(api).setRole(const ChatId(3), 'reviewer');

    await expectLater(
      refusal,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'Chat 3 has ended: a role is for a chat that runs or is paused.',
        ),
      ),
    );
  });
}
