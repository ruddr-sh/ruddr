import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';

import '../support/fake_api.dart';

/// Search's chat, and Home's.
const search = ChatId(2);
const home = ChatId(3);

void main() {
  group("Given the chats' models' stream, Search's and Home's told,", () {
    late FakeApi api;
    late List<ChatModelChange> changes;
    late List<Object> errors;

    setUp(() async {
      api = FakeApi()
        ..pages[(search.value, null)] = wire.ChatPage(items: [])
        ..pages[(home.value, null)] = wire.ChatPage(items: []);
      final backend = ServerBackend(api, wait: (_) => Duration.zero);
      changes = [];
      errors = [];
      final watching = backend.watchModels().listen(
        changes.add,
        onError: errors.add,
      );
      addTearDown(watching.cancel);
      await pumpEventQueue();
    });

    test('when the server has Search no more, '
        'then its last change says that Search is gone.', () async {
      await api.tellModels(
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.gone,
          chatId: search.value,
        ),
      );

      expect(
        changes.last,
        isA<ChatModelGone>().having((gone) => gone.chat, 'chat', search),
      );
    });

    test('when the server ends it for a reason of its own, '
        'then its error says what the server said.', () async {
      api.modelStreams.single.addError(
        wire.AgentException(
          kind: wire.AgentErrorKind.unavailable,
          message: 'hc is not running',
        ),
      );
      await pumpEventQueue();

      expect(errors, [
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          'hc is not running.',
        ),
      ]);
    });
  });
}
