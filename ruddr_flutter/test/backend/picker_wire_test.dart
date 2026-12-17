import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/fake_api.dart';
import '../support/wire_fixtures.dart';

// What a chat's agent runs on, as the server's wire says it (S85, S98;
// picker.md): its row's role, what its session runs on and the pick that
// waits; the agents' lists and each one's own; the line where a pick took; a
// pick and a launch's model and effort.

/// Codex's lists from a server before L428, astra its one tab, naming no
/// ids.
const codexWithNoIds = AgentModels(
  agent: AgentKind.codex,
  models: ['astra'],
  efforts: ['high'],
);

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

  test("Given Retry fix's row, Opus · high picked and its commands going in, "
      'when the app maps it, '
      'then the chat has Opus · high to come, switching.', () {
    final chat = chatOf(
      retryFixRow().copyWith(
        runsOn: wire.RunsOn(model: 'Opus', effort: 'max'),
        pick: wire.RunsOn(model: 'Opus', effort: 'high'),
        pickStep: wire.PickPhase.switching,
      ),
    );

    expect(
      (chat.pick, chat.pickStep),
      (const RunsOn('Opus', 'high'), PickStep.switching),
    );
  });

  test(
    "Given Retry fix's row, Opus · high picked and the compaction it asked for running, "
    'when the app maps it, '
    'then the chat has Opus · high to come, compacting.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          runsOn: wire.RunsOn(model: 'Opus', effort: 'max'),
          pick: wire.RunsOn(model: 'Opus', effort: 'high'),
          pickStep: wire.PickPhase.compacting,
        ),
      );

      expect(
        (chat.pick, chat.pickStep),
        (const RunsOn('Opus', 'high'), PickStep.compacting),
      );
    },
  );

  test(
    "Given Retry fix's row from a server since L428, its session on gpt-6.1-astra at high by its id, and astra at high picked by gpt-6.2-astra's, waiting, "
    'when the app maps it, '
    'then the chat runs on gpt-6.1-astra, with astra waiting, each by its id.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          runsOn: wire.RunsOn(
            model: 'gpt-6.1-astra',
            effort: 'high',
            id: 'gpt-6.1-astra',
          ),
          pick: wire.RunsOn(
            model: 'astra',
            effort: 'high',
            id: 'gpt-6.2-astra',
          ),
        ),
      );

      expect(
        [chat.runsOn, chat.pick],
        const [
          RunsOn('gpt-6.1-astra', 'high', id: 'gpt-6.1-astra'),
          RunsOn('astra', 'high', id: 'gpt-6.2-astra'),
        ],
      );
    },
  );

  test(
    "Given Retry fix's row and Codex's lists from a server before L428, its session on astra at high, neither naming an id, "
    'when the app maps it, '
    'then the chat runs on astra at high, with no id, which its card marks by its name.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          runsOn: wire.RunsOn(model: 'astra', effort: 'high'),
        ),
      );

      expect(
        [chat.runsOn?.id, codexWithNoIds.nameOf(chat.runsOn!)],
        [null, 'astra'],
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

  test(
    "Given the server's lists, Claude listing Opus at low to max and Haiku 4.5 at none, "
    'when the app reads them, '
    "then Claude's listed models are Opus at low to max and Haiku 4.5 at none, in its order.",
    () async {
      final api = FakeApi()
        ..agentModels = [
          wire.AgentModels(
            agent: wire.AgentKind.claude,
            models: ['Opus'],
            efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
            listed: [
              wire.ListedAgentModel(
                name: 'Opus',
                efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
              ),
              wire.ListedAgentModel(name: 'Haiku 4.5', efforts: []),
            ],
          ),
        ];

      final lists = await ServerBackend(api).agentModels();

      expect(lists.single.listed, const [
        ListedModel('Opus', ['low', 'medium', 'high', 'xhigh', 'max']),
        ListedModel('Haiku 4.5', []),
      ]);
    },
  );

  test(
    "Given the server's Codex lists since L428, its tab astra by gpt-6.2-astra's id and gpt-5.5 beyond its tabs by its own, "
    'when the app reads them, '
    "then astra's id is gpt-6.2-astra, and gpt-5.5's gpt-5.5.",
    () async {
      final api = FakeApi()
        ..agentModels = [
          wire.AgentModels(
            agent: wire.AgentKind.codex,
            models: ['astra'],
            ids: ['gpt-6.2-astra'],
            efforts: ['high'],
            listed: [
              wire.ListedAgentModel(
                name: 'astra',
                efforts: ['high'],
                id: 'gpt-6.2-astra',
              ),
              wire.ListedAgentModel(
                name: 'gpt-5.5',
                efforts: ['high'],
                id: 'gpt-5.5',
              ),
            ],
          ),
        ];

      final lists = (await ServerBackend(api).agentModels()).single;

      expect(
        [lists.idOf('astra'), lists.idOf('gpt-5.5')],
        ['gpt-6.2-astra', 'gpt-5.5'],
      );
    },
  );

  test("Given the server's Codex lists from before L428, naming no ids, "
      'when the app reads them, '
      'then astra has no id.', () async {
    final api = FakeApi()
      ..agentModels = [
        wire.AgentModels(
          agent: wire.AgentKind.codex,
          models: ['astra'],
          efforts: ['high'],
          listed: [
            wire.ListedAgentModel(name: 'astra', efforts: ['high']),
          ],
        ),
      ];

    final lists = (await ServerBackend(api).agentModels()).single;

    expect(lists.idOf('astra'), isNull);
  });

  test(
    "Given the server's lists naming Claude's own Opus · high and Codex's own terra · high, "
    'when the app reads them, '
    "then Claude's own is Opus · high and Codex's terra · high.",
    () async {
      final api = FakeApi()
        ..agentModels = [
          wire.AgentModels(
            agent: wire.AgentKind.claude,
            models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
            efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
            own: wire.RunsOn(model: 'Opus', effort: 'high'),
          ),
          wire.AgentModels(
            agent: wire.AgentKind.codex,
            models: ['luna', 'terra', 'sol', 'astra'],
            efforts: ['low', 'medium', 'high', 'xhigh'],
            own: wire.RunsOn(model: 'terra', effort: 'high'),
          ),
        ];

      final lists = await ServerBackend(api).agentModels();

      expect(
        [for (final each in lists) each.own],
        const [RunsOn('Opus', 'high'), RunsOn('terra', 'high')],
      );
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

  test(
    "Given Retry fix's chat, "
    "when you pick astra · high for it, its tab showing gpt-6.2-astra's id, "
    'then the server is asked to have chat 1 run on gpt-6.2-astra at high.',
    () async {
      final api = FakeApi();

      await ServerBackend(api).pick(
        const ChatId(1),
        const RunsOn('astra', 'high', id: 'gpt-6.2-astra'),
      );

      expect(api.calls.last, ['pick', 1, 'gpt-6.2-astra', 'high']);
    },
  );

  test(
    "Given Retry fix's chat, "
    'when you pick Haiku 4.5, which takes no effort, for it, '
    'then the server is asked to have chat 1 run on Haiku 4.5 at none.',
    () async {
      final api = FakeApi();

      await ServerBackend(
        api,
      ).pick(const ChatId(1), const RunsOn('Haiku 4.5', ''));

      expect(api.calls.last, ['pick', 1, 'Haiku 4.5', '']);
    },
  );

  test('Given a new chat with Sonnet picked and no effort, '
      'when its agent starts, '
      'then the launch carries Sonnet as its model and no effort.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.claude,
      folder: '/scratch/kestrel',
      task: 'Hello.',
      seed: 'as56',
      model: 'Sonnet',
    );

    final request = api.launchRequests.single;
    expect((request.model, request.effort), ('Sonnet', null));
  });
}
