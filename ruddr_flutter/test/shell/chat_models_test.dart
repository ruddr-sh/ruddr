import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_models.dart';

import '../backend/server_backend_test.dart' show backendOver;
import 'card_comes_wire_test.dart' show cardOf;
import '../support/decision_fixtures.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';

// The window's one store of the chats' models (S154, A131): each model a
// listing brings takes the place of the one held as it comes, with what
// changed in it since (A219), and once each chat it lists has its model,
// those it doesn't list leave; a chat listed or gone meanwhile joins it or
// leaves it, as the server tells them; and what a model lets go, its
// newest copy, its history holds.

/// Tells [events] on the models' stream the backend opened last, and lets
/// them in.
Future<void> tell(FakeApi api, List<wire.ChatModelEvent> events) async {
  for (final event in events) {
    api.modelStreams.last.add(event);
  }
  await pumpEventQueue();
}

/// The server's listing of [chats].
wire.ChatModelEvent listed(List<int> chats) =>
    wire.ChatModelEvent(kind: wire.ChatModelEventKind.listed, chatIds: chats);

/// Chat [chat]'s model whole, its turn empty.
wire.ChatModelEvent modelOf(int chat) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.model,
  chatId: chat,
  model: wireModelOf(chat, turn: wire.ChatTurn(items: [])),
);

/// Chat [chat] gone, as once the server couldn't build its model.
wire.ChatModelEvent gone(int chat) =>
    wire.ChatModelEvent(kind: wire.ChatModelEventKind.gone, chatId: chat);

/// The agent's reply [text] in chat [chat], as its tail brings it.
wire.ChatModelEvent replyIn(int chat, String text) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.items,
  chatId: chat,
  items: [
    wire.ChatItem(
      id: 'reply',
      kind: wire.ChatItemKind.assistantText,
      truncated: false,
      running: false,
      queued: false,
      text: text,
      at: DateTime.utc(2026, 11, 22, 9),
    ),
  ],
);

/// The agent's words in [chat]'s model in [container], in their order.
List<String> repliesIn(ProviderContainer container, int chat) => [
  for (final item
      in container.read(chatModelsProvider)[ChatId(chat)]!.turn.items)
    if (item is AgentMessage) item.text,
];

void main() {
  group("Given chats 1 and 2 listed, and chat 1's model come,", () {
    late FakeApi api;
    late ProviderContainer container;

    setUp(() async {
      api = FakeApi();
      container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
      );
      container.listen(chatModelsProvider, (_, _) {});
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
        modelOf(1),
      ]);
    });

    test("when a reply comes in chat 1 and then chat 2's model, "
        "then chat 1's model holds the reply.", () async {
      await tell(api, [replyIn(1, 'The new reply.'), modelOf(2)]);

      expect(repliesIn(container, 1), ['The new reply.']);
    });

    test('when the server tells chat 2 went, '
        "then the window holds chat 1's model alone.", () async {
      await tell(api, [gone(2)]);

      expect(container.read(chatModelsProvider).keys, [const ChatId(1)]);
    });

    test("when chat 3's model comes and then chat 2's, "
        'then the window holds the three models.', () async {
      await tell(api, [modelOf(3), modelOf(2)]);

      expect(
        [for (final chat in container.read(chatModelsProvider).keys) chat.value]
          ..sort(),
        [1, 2, 3],
      );
    });
  });

  group("Given chats 1 and 2 listed, and both their models come,", () {
    late FakeApi api;
    late ProviderContainer container;

    setUp(() async {
      api = FakeApi();
      container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
      );
      container.listen(chatModelsProvider, (_, _) {});
      await pumpEventQueue();
      await tell(api, [
        listed([1, 2]),
        modelOf(1),
        modelOf(2),
      ]);
    });

    /// Whether the server is caught up with each chat, by its model, in
    /// the chats' order.
    List<bool> caughtUp() => [
      for (final chat in [1, 2])
        container.read(chatModelsProvider)[ChatId(chat)]!.caughtUp,
    ];

    test("when the server says it isn't caught up with chat 1, "
        "then chat 1's model says so, and chat 2's that it is.", () async {
      await tell(api, [
        wire.ChatModelEvent(
          kind: wire.ChatModelEventKind.caughtUp,
          chatId: 1,
          caughtUp: false,
        ),
      ]);

      expect(caughtUp(), [false, true]);
    });

    test(
      "when chat 1's model comes again, saying the server isn't caught up with it, "
      "then chat 1's model says so, and chat 2's that it is.",
      () async {
        await tell(api, [
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.model,
            chatId: 1,
            model: wireModelOf(
              1,
              turn: wire.ChatTurn(items: []),
            ).copyWith(caughtUp: false),
          ),
        ]);

        expect(caughtUp(), [false, true]);
      },
    );

    test(
      "when the models' stream drops, the server away, "
      'then neither model says the server is caught up with its chat.',
      () async {
        api.modelsRefused = true;
        await api.modelStreams.last.close();
        await pumpEventQueue();

        expect(caughtUp(), [false, false]);
      },
    );
  });

  group(
    "Given Design pages and Brief listed again after a drop, Design pages' model come with P8 at its version 2, which its model before held at its version 1,",
    () {
      final next = YourMessage(
        id: 'next-turn',
        at: DateTime(2026, 11, 6, 14, 40),
        text: 'Next task.',
      );
      final pastP8 = ThreadPage(
        items: [next],
        before: '1',
        lead: const PageLead(yours: true, turnEnded: true),
      );
      late FakeBackend backend;
      late ProviderContainer container;
      late ChatModel brief;
      late int before;

      setUp(() async {
        backend = FakeBackend(
          chats: [DecisionsPage.designPages, DecisionsPage.brief],
          projects: Projects.all,
          threads: {
            DecisionsPage.designPages.id: [DecisionsPage.p8Card, next],
          },
          decisions: [DecisionsPage.p8],
          decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8View},
        );
        container = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backend)],
        );
        container.listen(chatModelsProvider, (_, _) {});
        await pumpEventQueue();
        final models = container.read(chatModelsProvider);
        final designPages = models[DecisionsPage.designPages.id]!;
        before = designPages.decisions[DecisionsPage.p8.id]!.view.version;
        brief = models[DecisionsPage.brief.id]!;
        backend
          ..tellModels(const ChatModelsDropped())
          ..tellModels(
            ChatsListed([DecisionsPage.designPages.id, DecisionsPage.brief.id]),
          )
          ..tellModels(
            ChatModelWhole(
              designPages.copyWith(
                decisions: {
                  DecisionsPage.p8.id: ChatDecision(
                    DecisionsPage.p8.copyWith(latestVersion: 2),
                    DecisionsPage.p8Patched,
                  ),
                },
              ),
            ),
          );
        await pumpEventQueue();
      });

      test("when its turn moves on past P8 and then Brief's model comes, "
          "then P8's card draws its version 2.", () async {
        backend
          ..tellModels(ChatTurnMoved(DecisionsPage.designPages.id, pastP8))
          ..tellModels(ChatModelWhole(brief));
        await pumpEventQueue();

        expect(
          (
            before: before,
            after: container
                .read(
                  chatDecisionProvider((
                    DecisionsPage.designPages.id,
                    DecisionsPage.p8.id,
                  )),
                )
                ?.view
                .version,
          ),
          (before: 1, after: 2),
        );
      });

      test("when Brief's model comes and then its turn moves on past P8, "
          "then P8's card draws its version 2.", () async {
        backend
          ..tellModels(ChatModelWhole(brief))
          ..tellModels(ChatTurnMoved(DecisionsPage.designPages.id, pastP8));
        await pumpEventQueue();

        expect(
          (
            before: before,
            after: container
                .read(
                  chatDecisionProvider((
                    DecisionsPage.designPages.id,
                    DecisionsPage.p8.id,
                  )),
                )
                ?.view
                .version,
          ),
          (before: 1, after: 2),
        );
      });
    },
  );

  group(
    "Given Retry fix's model come with its State, and after a drop its model come again naming its State and its records on their way,",
    () {
      late FakeApi api;
      late ProviderContainer container;

      setUp(() async {
        api = FakeApi()..pages[(1, null)] = wire.ChatPage(items: []);
        container = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        container.listen(chatModelsProvider, (_, _) {});
        await pumpEventQueue();
        await tell(api, [
          wire.ChatModelEvent(
            kind: wire.ChatModelEventKind.model,
            chatId: 1,
            model: wireModelOf(1, turn: wire.ChatTurn(items: [])).copyWith(
              state: wire.ChatState(
                blocks: [
                  wire.StateBlockView(
                    block: 'now',
                    changedAt: DateTime.utc(2026, 11, 6),
                    lines: [
                      wire.StateLine(
                        version: 1,
                        text: 'Reviewing the retry path',
                        at: DateTime.utc(2026, 11, 6),
                      ),
                    ],
                    members: [],
                    thread: [],
                  ),
                ],
                units: [],
              ),
            ),
          ),
        ]);
        api.modelFollows[1] = [
          wire.ChatModelPart.state,
          wire.ChatModelPart.records,
        ];
        await api.modelStreams.last.close();
        await pumpEventQueue();
      });

      test(
        "when its turn moves on to P9's card, naming its State and its records on their way, "
        'then its State it held stays, not on its way.',
        () async {
          await tell(api, [
            wire.ChatModelEvent(
              kind: wire.ChatModelEventKind.turn,
              chatId: 1,
              turn: wire.ChatTurn(items: [cardOf(9)]),
              follows: [wire.ChatModelPart.state, wire.ChatModelPart.records],
            ),
          ]);

          expect(
            container.read(partComingProvider((ChatId(1), ModelPart.state))),
            isFalse,
          );
        },
      );
    },
  );
}
