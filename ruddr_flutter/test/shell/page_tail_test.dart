import 'package:command_client/command_client.dart' as wire;
import 'package:command_flutter/src/model/thread.dart';
import 'package:command_flutter/src/shell/open_chat.dart';
import 'package:command_flutter/src/shell/thread_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'thread_races_test.dart' as races;

void main() {
  test('Given an older page on its way with a transient call still running, '
      'when the live tail removes that call before the page arrives, '
      'then the finished call stays out of the thread.', () async {
    final call = wire.ChatItem(
      id: 'call',
      kind: wire.ChatItemKind.toolCall,
      toolName: 'shell',
      toolCallId: 'call',
      toolSummary: 'cargo test',
      at: DateTime.utc(2026, 11, 6, 14, 7),
      truncated: false,
      running: true,
      queued: false,
    );
    final api = races.HeldPages()
      ..pages[(2, null)] = wire.ChatPage(
        items: [races.reply(10)],
        before: 'older',
      );
    final container = await races.openSearch(api);
    await races.bring(api, [call]);
    api.hold = true;
    final older = races.threadOf(container).loadOlder();

    await api.tell(
      2,
      wire.ChatEvent(kind: wire.ChatEventKind.items, removedIds: ['call']),
    );
    final afterTail = races.idsIn(container);
    await api.letIn(0, wire.ChatPage(items: [races.reply(3), call]));
    await older;

    expect(afterTail, ['m10']);
    expect(races.idsIn(container), ['m3', 'm10']);
  });

  test(
    'Given a newest page with tied timestamps and two stream updates to its first block, '
    'when that page arrives with the old take repeated, '
    'then it keeps one latest take in the page\'s first position.',
    () async {
      final first = races.reply(1, text: 'Started.');
      final second = races.reply(2).copyWith(at: first.at);
      final api = races.HeldPages()
        ..pages[(2, null)] = wire.ChatPage(items: [first, second]);
      final container = await races.openSearch(api);
      api.hold = true;
      await races.startOver(api);
      await races.bring(api, [first.copyWith(text: 'Testing.')]);
      await races.bring(api, [first.copyWith(text: 'Finished.')]);

      await api.letIn(0, wire.ChatPage(items: [first, second, first]));

      final items = container.read(threadProvider(races.search)).items;
      expect(
        [for (final item in items) (item.id, (item as AgentMessage).text)],
        [('m1', 'Finished.'), ('m2', 'Reply 2')],
      );
    },
  );

  group(
    'Given a closed thread whose stream ended while its older page was pending,',
    () {
      late races.HeldPages api;
      late ProviderContainer container;
      late Future<void> older;
      late List<Object> errors;

      setUpAll(() async {
        api = races.HeldPages()
          ..pages[(2, null)] = wire.ChatPage(
            items: [races.reply(10)],
            before: 'older',
          );
        container = await races.openSearch(api);
        container.read(openChatIdProvider.notifier).open(races.search);
        await pumpEventQueue();
        api.hold = true;
        older = races.threadOf(container).loadOlder();
        container.read(openChatIdProvider.notifier).close();
        errors = [];
        final report = FlutterError.onError;
        FlutterError.onError = (details) => errors.add(details.exception);
        addTearDown(() => FlutterError.onError = report);
        api.chats[2]!.last.addError(
          wire.AgentException(
            kind: wire.AgentErrorKind.notFound,
            message: 'no chat 2',
          ),
        );
        await pumpEventQueue();
      });

      group(
        'when the chat reopens and the old page answers after its new first page,',
        () {
          late List<String> shown;
          late String? ended;
          late List<Object> reported;

          setUpAll(() async {
            container.read(openChatIdProvider.notifier).open(races.search);
            await pumpEventQueue();
            await api.letIn(1, wire.ChatPage(items: [races.reply(20)]));
            await api.letIn(0, wire.ChatPage(items: [races.reply(3)]));
            await older;
            shown = races.idsIn(container);
            ended = container.read(threadProvider(races.search)).ended;
            reported = List.of(errors);
          });

          test('then only the reopened thread\'s items remain.', () {
            expect(shown, ['m20']);
          });

          test('then the ended notice is cleared.', () {
            expect(ended, isNull);
          });

          test('then the stream\'s refusal is the only reported error.', () {
            expect(reported, [isA<wire.AgentException>()]);
          });
        },
      );
    },
  );
}
