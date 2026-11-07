import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';

/// Search's chat.
const search = ChatId(2);

void main() {
  group('Given Search\'s stream,', () {
    late FakeApi api;
    late List<ThreadChange> changes;

    setUp(() async {
      api = FakeApi();
      final backend = ServerBackend(api, wait: (_) => Duration.zero);
      changes = [];
      final watching = backend
          .watchThread(search)
          .listen(changes.add, onError: (Object _) {});
      addTearDown(watching.cancel);
      await pumpEventQueue();
    });

    test('when the server ends it as having no such chat, '
        'then its last change says so.', () async {
      api.chats[search.value]!.single.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.notFound,
          message: 'no chat 2',
        ),
      );
      await pumpEventQueue();

      expect(changes.last.ended, 'The server has no such chat');
    });

    test('when the server ends it for a reason the window has no words for, '
        'then its last change says what the server said.', () async {
      api.chats[search.value]!.single.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'hc is not running',
        ),
      );
      await pumpEventQueue();

      expect(changes.last.ended, 'The server said: hc is not running');
    });
  });
}
