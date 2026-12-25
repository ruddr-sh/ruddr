import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';

import '../support/fake_api.dart';
import '../support/fixtures.dart' show FailedState;
import '../support/messages_first.dart' show messagesFirst;
import '../support/wire_fixtures.dart';
import 'server_backend_test.dart' show backendOver, heard, snapshotOf;

// What of a chat's model, or of a page of its history, is still on its way,
// as the server tells it (S511; chat-open/p1 A; A351): a model names the
// parts that come after it on the stream, a page of history or a fill its
// records, and a `follows` change names those still to come each time they
// shrink, keyed by the page's cursor or the fill's key for those; a part
// this app doesn't know is left out, and the screen held stands while
// its own is on its way.

/// Retry fix's model as the server tells it as soon as its turn's items are
/// read, its turn empty, naming [follows] on their way, its screen
/// [screen].
wire.ChatModelEvent retryFixModel({
  List<wire.ChatModelPart>? follows,
  String? screen,
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.model,
  chatId: 1,
  model: wireModelOf(
    1,
    turn: wire.ChatTurn(items: []),
  ).copyWith(follows: follows, screenText: screen),
);

/// The server telling Retry fix's parts still on their way, [follows]: its
/// model's, or with [before] or [fillKey], a page of its history's or a
/// fill's.
wire.ChatModelEvent retryFixFollows(
  List<wire.ChatModelPart> follows, {
  String? before,
  String? fillKey,
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.follows,
  chatId: 1,
  follows: follows,
  before: before,
  fillKey: fillKey,
);

/// What [change], a [ChatFollows], tells: its chat, the parts, and the page
/// or fill they're of.
List<Object?> followsTold(ChatModelChange change) => switch (change) {
  ChatFollows(:final chat, :final follows, :final before, :final fillKey) => [
    chat,
    follows,
    before,
    fillKey,
  ],
  _ => [change],
};

void main() {
  group("Given the chats' models' stream open over Retry fix,", () {
    late FakeApi api;
    late List<ChatModelChange> changes;

    setUp(() async {
      api = FakeApi();
      changes = heard(backendOver(api).watchModels());
      await pumpEventQueue();
    });

    test(
      "when its model comes naming its records, map, state, threads, screen and history's expiry on their way, and a part this app doesn't know, "
      "then Retry fix's model holds those six on their way, the one it doesn't know left out.",
      () async {
        api.modelStreams.last.add(
          retryFixModel(
            follows: [
              wire.ChatModelPart.records,
              wire.ChatModelPart.map,
              wire.ChatModelPart.state,
              wire.ChatModelPart.threads,
              wire.ChatModelPart.screen,
              wire.ChatModelPart.historyExpiry,
              wire.ChatModelPart.unknown,
            ],
          ),
        );
        await pumpEventQueue();

        expect(changes.whereType<ChatModelWhole>().single.model.follows, {
          ModelPart.records,
          ModelPart.map,
          ModelPart.state,
          ModelPart.threads,
          ModelPart.screen,
          ModelPart.historyExpiry,
        });
      },
    );

    test('when the server tells its map alone still on its way, '
        "then the app hears Retry fix's map alone on its way.", () async {
      api.modelStreams.last.add(retryFixFollows([wire.ChatModelPart.map]));
      await pumpEventQueue();

      expect(followsTold(changes.single), [
        const ChatId(1),
        {ModelPart.map},
        null,
        null,
      ]);
    });

    test(
      'when the server tells the records of its page of history read at p2 all in, '
      'then the app hears nothing of that page on its way, by p2.',
      () async {
        api.modelStreams.last.add(retryFixFollows([], before: 'p2'));
        await pumpEventQueue();

        expect(followsTold(changes.single), [
          const ChatId(1),
          <ModelPart>{},
          'p2',
          null,
        ]);
      },
    );

    test(
      'when the server tells the records of its fill read for key k1 all in, '
      'then the app hears nothing of that fill on its way, by k1.',
      () async {
        api.modelStreams.last.add(retryFixFollows([], fillKey: 'k1'));
        await pumpEventQueue();

        expect(followsTold(changes.single), [
          const ChatId(1),
          <ModelPart>{},
          null,
          'k1',
        ]);
      },
    );
  });

  test(
    "Given Retry fix's page of history at p2 from the server, its records named to come after it on the stream, "
    'when the app reads that page, '
    'then the page holds its records on their way.',
    () async {
      final api = FakeApi()
        ..histories[(1, 'p2')] = wire.ChatHistory(
          items: [],
          decisions: [],
          pages: [],
          follows: [wire.ChatModelPart.records],
        );

      final history = await backendOver(api).history(const ChatId(1), 'p2');

      expect(history.follows, {ModelPart.records});
    },
  );

  test(
    "Given Retry fix's fill for key k1 from the server, its records named to come after it on the stream, "
    'when the app reads that fill, '
    'then the fill holds its records on their way.',
    () async {
      final api = FakeApi()
        ..fills[1] = wire.ChatHistory(
          items: [],
          decisions: [],
          pages: [],
          fillKey: 'k1',
          follows: [wire.ChatModelPart.records],
        );

      final fill = await backendOver(api).fill(const ChatId(1), 'k1');

      expect(fill.follows, {ModelPart.records});
    },
  );

  group(
    "Given Retry fix at Claude's own dialog, its model's screen shown in the dialog's Allow?,",
    () {
      late FakeApi api;
      late ServerBackend backend;
      late List<List<Chat>> lists;

      setUp(() async {
        api = FakeApi();
        backend = backendOver(api);
        lists = heard(backend.watchChats());
        await pumpEventQueue();
        await api.list(
          snapshotOf([
            retryFixRow(
              status: statusOf(
                wire.AgentState.blocked,
                blockKind: 'permission',
              ),
              approvals: [pushRequest(kind: wire.ApprovalKind.dialog)],
            ),
          ]),
        );
        heard(backend.watchModels());
        await pumpEventQueue();
        api.modelStreams.last.add(retryFixModel(screen: FailedState.screen));
        await pumpEventQueue();
      });

      test('when its model comes again naming its screen on its way, '
          "then the dialog's Allow? still shows its screen.", () async {
        api.modelStreams.last.add(
          retryFixModel(follows: [wire.ChatModelPart.screen]),
        );
        await pumpEventQueue();

        expect(lists.last.single.approvals.single.screen, FailedState.screen);
      });

      test(
        'when Retry fix is read by itself, sent with its messages first, its screen on its way, '
        "then the dialog's Allow? still shows its screen.",
        () async {
          api.wholeModels[1] = messagesFirst(
            wireModelOf(1, turn: wire.ChatTurn(items: [])),
            key: 'first',
          );

          await backend.model(const ChatId(1));
          await pumpEventQueue();

          expect(lists.last.single.approvals.single.screen, FailedState.screen);
        },
      );

      test(
        'when its model comes again with no screen, its screen not named on its way, '
        "then the dialog's Allow? shows none.",
        () async {
          api.modelStreams.last.add(retryFixModel());
          await pumpEventQueue();

          expect(lists.last.single.approvals.single.screen, isNull);
        },
      );
    },
  );
}
