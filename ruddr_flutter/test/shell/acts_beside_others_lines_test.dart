import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/acts.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/chat_models.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show answering;
import 'package:ruddr_flutter/src/shell/thread_acts.dart';

import '../backend/server_backend_test.dart' show backendOver;
import '../support/decision_fixtures.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart' show Projects;
import 'chat_models_test.dart' show listed, modelOf, replyIn, tell;

// What you do on a thread or a decision is held to what the server told of it,
// however many lines the other chats' agents wrote meanwhile (A425; A653).

final _at = DateTime.utc(2026, 12, 28, 9);

/// Chat 1's one thread as the server tells it, open, or resolved by you.
wire.ChatModelEvent threadOf1({required bool resolved}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.threads,
  chatId: 1,
  threads: [
    wire.ChatThread(
      chatId: 1,
      number: 1,
      topic: 'Where does the quay end',
      byAgent: false,
      openedAt: _at,
      replies: 0,
      lastAt: _at,
      lastByAgent: false,
      resolvedAt: resolved ? _at : null,
    ),
  ],
);

/// Resolves chat 1's thread, and has the server answer.
Future<void> resolveIt(ProviderContainer container) async {
  final thread = container
      .read(chatModelsProvider)[const ChatId(1)]!
      .threads
      .single;
  await container.read(actsProvider.notifier).act([
    resolving(thread.id, at: _at, sendId: 'resolve'),
  ], () async {});
  await pumpEventQueue();
}

void main() {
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

  test("Given chat 1's thread resolved on another device, "
      "and a line of chat 2's agent since, "
      'when you resolve it too, '
      'then nothing of it is on its way once the server answers.', () async {
    await tell(api, [threadOf1(resolved: true), replyIn(2, 'Quay 2 is free.')]);

    await resolveIt(container);

    expect(container.read(actsProvider), isEmpty);
  });

  test("Given chat 1's open thread, which you resolved as the server answered, "
      "and a line of chat 2's agent since, "
      'when the server tells the thread resolved, '
      'then nothing of it is on its way.', () async {
    await tell(api, [threadOf1(resolved: false)]);
    await resolveIt(container);
    await tell(api, [replyIn(2, 'Quay 2 is free.')]);

    await tell(api, [threadOf1(resolved: true)]);

    expect(container.read(actsProvider), isEmpty);
  });

  test("Given chat 1's open thread, "
      'when you resolve it, the server answers, '
      "and chat 2's agent writes a line, "
      'then it stays on its way until the server tells it resolved.', () async {
    await tell(api, [threadOf1(resolved: false)]);

    await resolveIt(container);
    await tell(api, [replyIn(2, 'Quay 2 is free.')]);

    expect(container.read(actsProvider), hasLength(1));
  });

  test(
    "Given P8 waiting on you on Design pages' card, which you answered with A as the server took it, "
    "and a line of Brief's agent since, "
    "when Design pages' model tells the answer, "
    'then nothing of it is on its way any more.',
    () async {
      const a = TitledOption('A', 'Docked, with Pop out');
      final backend = FakeBackend(
        chats: [DecisionsPage.designPages, DecisionsPage.brief],
        projects: Projects.all,
        threads: {
          DecisionsPage.designPages.id: [DecisionsPage.p8Card],
        },
        decisions: [DecisionsPage.p8],
        decisionViews: {DecisionsPage.p8.id: DecisionsPage.p8View},
      );
      final window = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      window.listen(chatModelsProvider, (_, _) {});
      await pumpEventQueue();
      await window.read(actsProvider.notifier).act([
        answering(
          DecisionsPage.p8.id,
          const [a],
          withNotes: false,
          on: chatDecisionActs,
        ),
      ], () async {});
      backend.write(DecisionsPage.brief.id, [
        AgentMessage(id: 'brief-line', at: _at, text: 'The brief is in.'),
      ]);
      await pumpEventQueue();
      final before = window.read(actsProvider).length;

      final designPages = window.read(
        chatModelsProvider,
      )[DecisionsPage.designPages.id]!;
      backend.tellModels(
        ChatModelWhole(
          designPages.copyWith(
            decisions: {
              DecisionsPage.p8.id: ChatDecision(
                DecisionsPage.p8.copyWith(
                  waitsOn: () => WaitsOn.agent,
                  answered: () => const [a],
                ),
                DecisionsPage.p8View,
              ),
            },
          ),
        ),
      );
      await pumpEventQueue();

      expect(
        (before: before, after: window.read(actsProvider).length),
        (before: 1, after: 0),
      );
    },
  );
}
