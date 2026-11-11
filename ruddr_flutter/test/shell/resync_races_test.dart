import 'dart:async';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart';

class WaitingPages extends FakeApi {
  var hold = false;
  final pending = <Completer<wire.ChatPage>>[];

  @override
  Future<wire.ChatPage> page(int chatId, {String? before}) {
    if (!hold) return super.page(chatId, before: before);
    final page = Completer<wire.ChatPage>();
    pending.add(page);
    return page.future;
  }
}

wire.ChatItem message(int minute, {String? text}) => wire.ChatItem(
  id: 'm$minute',
  kind: wire.ChatItemKind.assistantText,
  text: text ?? 'Reply $minute',
  at: DateTime.utc(2026, 11, 6, 14, minute),
  truncated: false,
  running: false,
  queued: false,
);

Future<ProviderContainer> openThread(FakeApi api, ChatId chat) async {
  final backend = ServerBackend(api, wait: (_) => Duration.zero);
  final container = ProviderContainer.test(
    overrides: [backendProvider.overrideWithValue(backend)],
  );
  container.listen(threadProvider(chat), (_, _) {});
  await pumpEventQueue();
  await api.tell(chat.value, wire.ChatEvent(kind: wire.ChatEventKind.resync));
  return container;
}

void main() {
  test('Given a newest-page reread still pending, '
      'when a newer reply arrives before that page returns, '
      'then the reply stays after the page.', () async {
    const chat = ChatId(2);
    final page = wire.ChatPage(items: [message(1)]);
    final api = WaitingPages()..pages[(2, null)] = page;
    final container = await openThread(api, chat);
    api.hold = true;
    await api.drop();
    await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

    await api.tell(
      2,
      wire.ChatEvent(kind: wire.ChatEventKind.items, items: [message(2)]),
    );
    api.pending.single.complete(page);
    await pumpEventQueue();

    expect(container.read(threadProvider(chat)).items.map((item) => item.id), [
      'm1',
      'm2',
    ]);
  });

  test('Given a newest-page reread holding an older take of a reply, '
      'when the stream updates the reply before that page returns, '
      'then the latest take stays in the thread.', () async {
    const chat = ChatId(2);
    final page = wire.ChatPage(items: [message(1, text: 'Starting.')]);
    final api = WaitingPages()..pages[(2, null)] = page;
    final container = await openThread(api, chat);
    api.hold = true;
    await api.drop();
    await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

    await api.tell(
      2,
      wire.ChatEvent(
        kind: wire.ChatEventKind.items,
        items: [message(1, text: 'Finished.')],
      ),
    );
    api.pending.single.complete(page);
    await pumpEventQueue();

    expect(
      (container.read(threadProvider(chat)).items.single as AgentMessage).text,
      'Finished.',
    );
  });

  test('Given a live-only notice before more than a page of offline replies, '
      'when the stream resyncs onto a nonoverlapping newest page, '
      'then the live-only notice is retained.', () async {
    const chat = ChatId(2);
    final api = FakeApi()
      ..pages[(2, null)] = wire.ChatPage(items: [message(1)], before: 'older');
    final container = await openThread(api, chat);
    await api.tell(
      2,
      wire.ChatEvent(
        kind: wire.ChatEventKind.items,
        items: [
          wire.ChatItem(
            id: 'live:second:1',
            kind: wire.ChatItemKind.notice,
            text: LiveLines.secondStopped,
            at: DateTime.utc(2026, 11, 6, 14, 2),
            truncated: false,
            running: false,
            queued: false,
          ),
        ],
      ),
    );
    api.pages[(2, null)] = wire.ChatPage(
      items: [message(10), message(11)],
      before: 'gap',
    );

    await api.drop();
    await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));

    expect(
      container
          .read(threadProvider(chat))
          .items
          .whereType<Notice>()
          .map((item) => item.text),
      [LiveLines.secondStopped],
    );
  });

  group(
    'Given a live first-task refusal before more than a page of offline replies,',
    () {
      const chat = ChatId(2);
      late FakeApi api;
      late ProviderContainer container;

      setUpAll(() async {
        api = FakeApi()
          ..pages[(2, null)] = wire.ChatPage(
            items: [message(1)],
            before: 'older',
          );
        container = await openThread(api, chat);
        await api.tell(
          2,
          wire.ChatEvent(
            kind: wire.ChatEventKind.items,
            items: [
              wire.ChatItem(
                id: 'live:task:1',
                kind: wire.ChatItemKind.notice,
                text: "Your first message didn't go in: still starting",
                at: DateTime.utc(2026, 11, 6, 14, 2),
                truncated: false,
                running: false,
                queued: false,
              ),
            ],
          ),
        );
        api.pages[(2, null)] = wire.ChatPage(
          items: [message(10), message(11)],
          before: 'gap',
        );
      });

      group('when the stream resyncs onto a nonoverlapping newest page,', () {
        late Thread result;

        setUpAll(() async {
          await api.drop();
          await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
          result = container.read(threadProvider(chat));
        });

        test('then the first-task refusal remains in the thread.', () {
          expect(
            result.items.whereType<Notice>().single.text,
            "Your first message didn't go in: still starting",
          );
        });

        test(
          'then the refusal precedes the new page without keeping obsolete history.',
          () {
            expect(result.items.map((item) => item.id), [
              'live:task:1',
              'm10',
              'm11',
            ]);
          },
        );
      });
    },
  );

  group('Given an older page request pending during a stream reconnect,', () {
    const chat = ChatId(2);
    late WaitingPages api;
    late ProviderContainer container;
    late Future<void> older;

    setUpAll(() async {
      api = WaitingPages()
        ..pages[(2, null)] = wire.ChatPage(
          items: [message(4), message(5)],
          before: 'before-4',
        );
      container = await openThread(api, chat);
      api.hold = true;
      older = container.read(threadProvider(chat).notifier).loadOlder();
      await api.drop();
      await api.tell(2, wire.ChatEvent(kind: wire.ChatEventKind.resync));
    });

    group(
      'when the new page replaces a gap before that older request returns,',
      () {
        late List<String> shown;

        setUpAll(() async {
          api.pending[1].complete(
            wire.ChatPage(
              items: [message(10), message(11)],
              before: 'before-10',
            ),
          );
          await pumpEventQueue();
          api.pending[0].complete(
            wire.ChatPage(items: [message(2), message(3)], before: 'before-2'),
          );
          await older;
          api.hold = false;
          api.pages[(2, 'before-10')] = wire.ChatPage(
            items: [message(8), message(9)],
            before: 'before-8',
          );
          await container.read(threadProvider(chat).notifier).loadOlder();
          shown = [
            for (final item in container.read(threadProvider(chat)).items)
              item.id,
          ];
        });

        test('then scrolling can still load the missing messages.', () {
          expect(shown, containsAll(['m8', 'm9']));
        });
      },
    );
  });
}
