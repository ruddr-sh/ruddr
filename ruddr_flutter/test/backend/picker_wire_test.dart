import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';

// What a chat's agent runs on, as S85's wire says it (picker.md): its row's
// role, what its session runs on and the pick that waits; the agents'
// lists; the line where a pick took; a pick and a launch's model and
// effort.

void main() {
  test(
    "Given Retry fix's row, its coordinator's session on Opus · max and Opus · high picked, waiting, "
    'when the app maps it, '
    'then the chat is the coordinator, on Opus · max, with Opus · high waiting.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          role: 'coordinator',
          runsOn: wire.RunsOn(model: 'Opus', effort: 'max'),
          pick: wire.RunsOn(model: 'Opus', effort: 'high'),
        ),
      );

      expect(
        (chat.role, chat.runsOn, chat.pick),
        (
          'coordinator',
          const RunsOn('Opus', 'max'),
          const RunsOn('Opus', 'high'),
        ),
      );
    },
  );

  test("Given Retry fix's row from a server that says nothing of models, "
      'when the app maps it, '
      'then the chat has no role, runs on nothing known and has no pick.', () {
    final chat = chatOf(retryFixRow());

    expect((chat.role, chat.runsOn, chat.pick), (null, null, null));
  });

  test(
    "Given the server's line where Retry fix's agent came to run on Opus · high, at 15:10, "
    'when the app maps it, '
    "then the thread's line says Opus · high from 15:10.",
    () {
      final item = itemOf(
        itemOfKind(wire.ChatItemKind.runsOn).copyWith(
          id: 'pick:4',
          at: DateTime.utc(2026, 11, 6, 15, 10),
          runsOn: wire.RunsOn(model: 'Opus', effort: 'high'),
        ),
      );

      expect(
        switch (item) {
          RunsOnChange(:final id, :final at, :final runsOn) => (id, at, runsOn),
          _ => item,
        },
        (
          'pick:4',
          DateTime.utc(2026, 11, 6, 15, 10),
          const RunsOn('Opus', 'high'),
        ),
      );
    },
  );

  test(
    "Given the server's lists, Claude's Haiku to Fable at low to max and Codex's luna to astra at low to xhigh, "
    'when the app reads them, '
    "then each agent's models and efforts are the server's, in its order, naming no agent's own.",
    () async {
      final api = FakeApi()
        ..agentModels = [
          wire.AgentModels(
            agent: wire.AgentKind.claude,
            models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
          ),
          wire.AgentModels(
            agent: wire.AgentKind.codex,
            models: ['luna', 'terra', 'sol', 'astra'],
            efforts: ['low', 'medium', 'high', 'xhigh'],
          ),
        ];

      final lists = await ServerBackend(api).agentModels();

      expect(lists, const [
        AgentModels(
          agent: AgentKind.claude,
          models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
          efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
        ),
        AgentModels(
          agent: AgentKind.codex,
          models: ['luna', 'terra', 'sol', 'astra'],
          efforts: ['low', 'medium', 'high', 'xhigh'],
        ),
      ]);
    },
  );

  test("Given Retry fix's chat, "
      'when you pick Opus · high for it, '
      'then the server is asked to have chat 1 run on Opus at high.', () async {
    final api = FakeApi();

    await ServerBackend(
      api,
    ).pick(const ChatId(1), const RunsOn('Opus', 'high'));

    expect(api.calls.last, ['pick', 1, 'Opus', 'high']);
  });

  test('Given a new chat with Sonnet picked and no effort, '
      'when its agent starts, '
      'then the launch carries Sonnet as its model and no effort.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.claude,
      folder: '/scratch/herdr',
      task: 'Hello.',
      seed: 'as56',
      model: 'Sonnet',
    );

    final request = api.launchRequests.single;
    expect((request.model, request.effort), ('Sonnet', null));
  });

  test(
    "Given Claude's list, Haiku, Sonnet, Opus and Fable, "
    "when a role's file names opus, claude-opus-5-5 or gpt-6-astra, "
    'then the first two are Opus by its name and the third stays as it is.',
    () {
      const lists = AgentModels(
        agent: AgentKind.claude,
        models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
        efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
      );

      final names = [
        for (final model in ['opus', 'claude-opus-5-5', 'gpt-6-astra'])
          lists.nameOf(model),
      ];

      expect(names, ['Opus', 'Opus', 'gpt-6-astra']);
    },
  );
}
