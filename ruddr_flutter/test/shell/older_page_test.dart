import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/server_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';

/// Search's chat.
const search = ChatId(2);

/// The agent's reply [minute] minutes after 14:00 on 6 November, saying
/// [text].
wire.ChatItem reply(int minute, String text) => wire.ChatItem(
  id: 'm$minute',
  kind: wire.ChatItemKind.assistantText,
  text: text,
  at: DateTime.utc(2026, 11, 6, 14, minute),
  truncated: false,
  running: false,
  queued: false,
);

void main() {
  group(
    'Given Search open on its newest page, with a reply the stream changed since, which only the page before holds,',
    () {
      late ProviderContainer container;

      setUpAll(() async {
        final api = FakeApi()
          ..pages[(2, null)] = wire.ChatPage(
            items: [reply(10, 'Done.')],
            before: 'older',
          )
          ..pages[(2, 'older')] = wire.ChatPage(
            items: [reply(7, 'Starting.'), reply(8, 'Testing.')],
          );
        container = ProviderContainer.test(
          overrides: [
            backendProvider.overrideWithValue(
              ServerBackend(api, wait: (_) => Duration.zero),
            ),
          ],
        );
        container.listen(threadProvider(search), (_, _) {});
        await pumpEventQueue();
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.items,
            items: [reply(7, 'Finished.')],
          ),
        );
      });

      group('when you scroll up to the page before,', () {
        late List<ThreadItem> items;

        setUpAll(() async {
          await container.read(threadProvider(search).notifier).loadOlder();
          items = container.read(threadProvider(search)).items;
        });

        test('then the reply stands where that page has it.', () {
          expect([for (final item in items) item.id], ['m7', 'm8', 'm10']);
        });

        test('then the reply is as the stream last brought it.', () {
          expect((items.first as AgentMessage).text, 'Finished.');
        });
      });
    },
  );
}
