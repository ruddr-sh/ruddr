import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart';

import '../backend/server_backend_test.dart' show backendOver, snapshotOf;
import '../support/fake_api.dart';
import '../support/messages_first.dart';
import '../support/wire_fixtures.dart';
import 'chat_models_test.dart' show listed, tell;

// A chat you open before its model has come (A455): as Ruddr starts on a
// slow network the chats' models come one after another, so the one you open
// is read by itself, ahead of the others, and the stream's own takes its
// place once the server says that it holds what the read did (A518),
// whichever of the two was built first. A chat that has come is read by
// nothing.

/// The agent's reply [text], at 9:[minute].
wire.ChatItem reply(String text, {required int minute}) => wire.ChatItem(
  id: text,
  kind: wire.ChatItemKind.assistantText,
  truncated: false,
  running: false,
  queued: false,
  text: text,
  at: DateTime.utc(2026, 11, 22, 9, minute),
);

/// Your message [text], at 9:[minute], waiting in the agent's queue when
/// [queued], known there as [id].
wire.ChatItem yours(
  String text, {
  required String id,
  required int minute,
  bool queued = false,
}) => wire.ChatItem(
  id: id,
  kind: wire.ChatItemKind.userText,
  truncated: false,
  running: false,
  queued: queued,
  text: text,
  at: DateTime.utc(2026, 11, 22, 9, minute),
);

/// Chat [chat]'s model whole, its turn [items], its box holding [draft] at
/// its [version].
wire.ChatModel modelWith(
  int chat,
  List<wire.ChatItem> items, {
  String? before,
  String draft = '',
  int version = 0,
}) =>
    wireModelOf(
      chat,
      turn: wire.ChatTurn(items: items, before: before),
    ).copyWith(
      draft: wire.ChatDraft(
        text: draft,
        at: DateTime.utc(2026, 11, 22, 9),
        version: version,
      ),
    );

/// [model], as the chats' models' stream brings it.
wire.ChatModelEvent broughtBy(wire.ChatModel model) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.model,
  chatId: model.chatId,
  model: model,
);

/// [items] new in chat [chat], as the stream tells them, those of [gone]
/// leaving.
wire.ChatModelEvent newIn(
  int chat,
  List<wire.ChatItem> items, {
  List<String> gone = const [],
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.items,
  chatId: chat,
  items: items,
  removedIds: gone,
);

/// A window over [api], [open] open in it from its start, or none.
ProviderContainer windowOver(FakeApi api, {ChatId? open}) {
  final window = ProviderContainer.test(
    overrides: [
      backendProvider.overrideWithValue(backendOver(api)),
      startChatProvider.overrideWithValue(open),
    ],
  );
  window.listen(chatModelsProvider, (_, _) {});
  return window;
}

/// Opens chat [chat] in [window], as its row, a notification or a link
/// does, its thread showing, and lets what comes at once come.
Future<void> open(ProviderContainer window, int chat) async {
  window
    ..read(openChatIdProvider.notifier).open(ChatId(chat))
    ..listen(threadProvider(ChatId(chat)), (_, _) {});
  await pumpEventQueue();
}

/// The chats whose models were read by themselves, in order.
List<Object?> readsOf(FakeApi api) => [
  for (final call in api.calls)
    if (call.first == 'model') call[1],
];

/// What chat [chat]'s thread in [window] says, yours and its agent's, in
/// its order.
List<String> saidIn(ProviderContainer window, int chat) => [
  for (final item in window.read(threadProvider(ChatId(chat))).items)
    if (item case AgentMessage(:final text) || YourMessage(:final text)) text,
];

/// What chat [chat]'s box in [window] is known by, and what it holds.
Object? boxKeyOf(ProviderContainer window, int chat) =>
    window.read(draftSyncProvider).keyOf(ChatId(chat));
String? boxOf(ProviderContainer window, int chat) =>
    window.read(composerDraftsProvider)[boxKeyOf(window, chat)];

void main() {
  group(
    "Given chats 1, 3 and 2 listed in that order, chat 1's model come and the others' still in line,",
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[1] = modelWith(1, [reply('In chat 1.', minute: 1)])
          ..wholeModels[2] = modelWith(2, [reply('In chat 2.', minute: 1)]);
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 3, 2]),
          broughtBy(modelWith(1, [reply('In chat 1.', minute: 1)])),
        ]);
      });

      group('when you open chat 2,', () {
        setUp(() => open(window, 2));

        test("then chat 2's model alone is read by itself.", () {
          expect(readsOf(api), [2]);
        });

        test('then its thread shows its reply.', () {
          expect(saidIn(window, 2), ['In chat 2.']);
        });
      });

      test('when you open chat 2, chat 1 and chat 2 again, '
          "then chat 2's model was read once.", () async {
        await open(window, 2);
        await open(window, 1);
        await open(window, 2);

        expect(readsOf(api), [2]);
      });

      test('when you open chat 3, whose model the stream brings next, '
          "then no chat's model is read by itself.", () async {
        await open(window, 3);

        expect(readsOf(api), isEmpty);
      });

      test('when you open chat 1, '
          "then no chat's model is read by itself.", () async {
        await open(window, 1);

        expect(readsOf(api), isEmpty);
      });

      test("when chat 2's model comes and you open chat 2, "
          "then no chat's model is read by itself.", () async {
        await tell(api, [
          broughtBy(modelWith(2, [reply('In chat 2.', minute: 1)])),
        ]);
        await open(window, 2);

        expect(readsOf(api), isEmpty);
      });
    },
  );

  test(
    "Given chats 1 and 2 listed with both their models come, chat 3 listed since, its model the stream's next, "
    'when you open chat 3, '
    "then no chat's model is read by itself.",
    () async {
      final api = FakeApi();
      final window = windowOver(api);
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
        broughtBy(modelWith(1, [])),
        broughtBy(modelWith(2, [])),
      ]);

      await open(window, 3);

      expect(readsOf(api), isEmpty);
    },
  );

  test('Given Ruddr closed, with chat 2 to come back to, '
      'when it starts and the server lists chats 1 and 2, '
      "then chat 2's thread shows its reply, read by itself.", () async {
    final api = FakeApi()
      ..wholeModels[2] = modelWith(2, [reply('In chat 2.', minute: 1)]);

    final window = windowOver(api, open: const ChatId(2))
      ..listen(threadProvider(const ChatId(2)), (_, _) {});
    await pumpEventQueue();
    await tell(api, [
      listed([1, 2]),
    ]);

    expect(saidIn(window, 2), ['In chat 2.']);
  });

  group(
    'Given chat 2 open before its model came, read by itself, its read on its way,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = modelWith(2, [reply('Reading.', minute: 1)])
          ..modelReadsHeld[2] = Completer();
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);
        await open(window, 2);
      });

      test(
        'when the stream brings its model, a reply more in it, and then the read answers, '
        'then the chat stands as the stream brought it.',
        () async {
          await tell(api, [
            broughtBy(
              modelWith(2, [
                reply('Reading.', minute: 1),
                reply('Done.', minute: 2),
              ]),
            ),
          ]);
          final brought = window.read(chatModelsProvider)[const ChatId(2)];
          api.modelReadsHeld[2]!.complete();
          await pumpEventQueue();

          expect(
            window.read(chatModelsProvider)[const ChatId(2)],
            same(brought),
          );
        },
      );

      test('when you open chat 1 and then chat 2 again, '
          "then chat 2's model was read once.", () async {
        await open(window, 1);
        await open(window, 2);

        expect(
          [
            for (final chat in readsOf(api))
              if (chat == 2) chat,
          ],
          [2],
        );
      });
    },
  );

  group(
    'Given chat 2 open before its model came, and sent its messages first: your question gone in between the replies Reading. and Halfway., a message of yours queued under them, its draft at version 5,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi()
          ..wholeModels[2] = messagesFirst(
            modelWith(
              2,
              [
                reply('Reading.', minute: 1),
                yours('Is it done?', id: 'line-2', minute: 2),
                reply('Halfway.', minute: 3),
                yours('Ship it.', id: 'queued-4', minute: 4, queued: true),
              ],
              before: '40',
              draft: 'And the docs',
              version: 5,
            ),
            key: 'first',
          )
          ..histories[(2, '40')] = wire.ChatHistory(
            items: [reply('Started.', minute: 0)],
            decisions: [],
            pages: [],
            follows: [wire.ChatModelPart.records],
          );
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);
        await open(window, 2);
      });

      /// What the stream had for the chat before your question went in: it
      /// waited in the queue, the draft at version 3.
      final builtBefore = broughtBy(
        modelWith(
          2,
          [
            reply('Reading.', minute: 1),
            yours('Is it done?', id: 'queued-2', minute: 2, queued: true),
          ],
          before: '40',
          draft: 'And',
          version: 3,
        ),
      );

      test(
        'when the stream brings its model with the reply Done. after Halfway., '
        'then the thread shows each once, by their time, yours that waits at its foot (A514).',
        () async {
          await tell(api, [
            broughtBy(
              modelWith(2, [
                reply('Reading.', minute: 1),
                yours('Is it done?', id: 'line-2', minute: 2),
                reply('Halfway.', minute: 3),
                reply('Done.', minute: 5),
                yours('Ship it.', id: 'queued-4', minute: 4, queued: true),
              ], before: '40'),
            ),
            caughtUpWith(2, key: 'first'),
          ]);

          expect(saidIn(window, 2), [
            'Reading.',
            'Is it done?',
            'Halfway.',
            'Done.',
            'Ship it.',
          ]);
        },
      );

      test(
        "when the stream brings its model, built before your question went in, and hasn't said that it caught up, "
        'then the thread shows what it showed, each once.',
        () async {
          await tell(api, [builtBefore]);

          expect(saidIn(window, 2), [
            'Reading.',
            'Is it done?',
            'Halfway.',
            'Ship it.',
          ]);
        },
      );

      test(
        'when the stream brings its model, built before your question went in, then what came since, and the reply Done., '
        'then the thread shows each once, by their time, yours that waits at its foot (A514).',
        () async {
          await tell(api, [
            builtBefore,
            newIn(
              2,
              [yours('Is it done?', id: 'line-2', minute: 2)],
              gone: ['queued-2'],
            ),
            newIn(2, [reply('Halfway.', minute: 3)]),
            newIn(2, [
              yours('Ship it.', id: 'queued-4', minute: 4, queued: true),
            ]),
            newIn(2, [reply('Done.', minute: 5)]),
            caughtUpWith(2, key: 'first'),
          ]);

          expect(saidIn(window, 2), [
            'Reading.',
            'Is it done?',
            'Halfway.',
            'Done.',
            'Ship it.',
          ]);
        },
      );

      test('when the stream brings its model with the draft at version 3, '
          'then its box holds the draft at version 5.', () async {
        await tell(api, [builtBefore]);

        expect(boxOf(window, 2), 'And the docs');
      });

      test('when you type over the draft and the stream brings its model, '
          'then its box holds what you typed.', () async {
        window
            .read(composerDraftsProvider.notifier)
            .write(boxKeyOf(window, 2), 'Never mind');
        window.read(draftSyncProvider).typed(boxKeyOf(window, 2));
        await tell(api, [builtBefore]);

        expect(boxOf(window, 2), 'Never mind');
      });

      test(
        'when you scroll up to the page above, its records on their way, and the stream brings its model, '
        'then that page was read once.',
        () async {
          await window
              .read(threadProvider(const ChatId(2)).notifier)
              .loadOlder();
          await tell(api, [builtBefore, caughtUpWith(2, key: 'first')]);

          expect(
            [
              for (final call in api.calls)
                if (call.first == 'history') call,
            ],
            [
              ['history', 2, '40', true],
            ],
          );
        },
      );

      test('when nothing of it has come on the stream, '
          "then the window isn't caught up with it.", () {
        expect(
          window.read(chatModelProvider(const ChatId(2)))!.caughtUp,
          isFalse,
        );
      });

      test('when the stream brings its model and says that it caught up, '
          'then the window is caught up with it.', () async {
        await tell(api, [builtBefore, caughtUpWith(2, key: 'first')]);

        expect(
          window.read(chatModelProvider(const ChatId(2)))!.caughtUp,
          isTrue,
        );
      });
    },
  );

  group(
    'Given chat 2 open before its model came, its read by itself failed,',
    () {
      late FakeApi api;
      late ProviderContainer window;

      setUp(() async {
        api = FakeApi();
        window = windowOver(api);
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);
        await open(window, 2);
      });

      test('when its thread draws, '
          'then it says of no failure.', () {
        expect(window.read(threadProvider(const ChatId(2))).failed, isNull);
      });

      test('when the stream brings its model, '
          'then the thread shows its reply.', () async {
        await tell(api, [
          broughtBy(modelWith(2, [reply('In chat 2.', minute: 1)])),
        ]);

        expect(saidIn(window, 2), ['In chat 2.']);
      });

      test('when the stream drops and the server lists the chats again, '
          "then chat 2's model is read by itself again.", () async {
        api.modelsHeld = Completer();
        await api.modelStreams.last.close();
        await pumpEventQueue();
        await tell(api, [
          listed([1, 2]),
        ]);

        expect(readsOf(api), [2, 2]);
      });
    },
  );

  test('Given chat 2 open from a link before the list came, '
      'when the list says chat 2 is archived, '
      "then chat 2's thread shows its reply, read by itself.", () async {
    final api = FakeApi()
      ..wholeModels[2] = modelWith(2, [reply('In chat 2.', minute: 1)]);
    final window = windowOver(api);
    await pumpEventQueue();
    await open(window, 2);

    api.lists.last.add(
      snapshotOf([
        retryFixRow().copyWith(
          chatId: 2,
          archivedAt: DateTime.utc(2026, 11, 22),
        ),
      ]),
    );
    await pumpEventQueue();

    expect(saidIn(window, 2), ['In chat 2.']);
  });
}
