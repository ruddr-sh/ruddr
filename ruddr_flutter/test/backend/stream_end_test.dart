import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';

/// Search's chat.
const search = ChatId(2);

/// Follows Search's stream over [api] until the server ends it with
/// [refusal], and returns the changes it brought.
Future<List<ThreadChange>> endedWith(
  FakeApi api,
  wire.AgentException refusal,
) async {
  final backend = ServerBackend(api, wait: (_) => Duration.zero);
  final changes = <ThreadChange>[];
  final watching = backend
      .watchThread(search)
      .listen(changes.add, onError: (Object _) {});
  addTearDown(watching.cancel);
  await pumpEventQueue();
  api.chats[2]!.single.addError(refusal);
  await pumpEventQueue();
  return changes;
}

void main() {
  test('Given Search\'s stream, '
      'when the server ends it as having no such chat, '
      'then its last change says so.', () async {
    final changes = await endedWith(
      FakeApi(),
      wire.AgentException(
        kind: wire.AgentErrorKind.notFound,
        message: 'no chat 2',
      ),
    );

    expect(changes.last.ended, 'The server has no such chat');
  });

  test('Given Search\'s stream, '
      'when the server ends it for a reason the window has no words for, '
      'then its last change says what the server said.', () async {
    final changes = await endedWith(
      FakeApi(),
      wire.AgentException(
        kind: wire.AgentErrorKind.unavailable,
        message: 'hc is not running',
      ),
    );

    expect(changes.last.ended, 'The server said: hc is not running');
  });
}
