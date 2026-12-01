import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show agentModelsOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'agent_card_test.dart' show rowsOf;
import 'agent_card_test.dart' show chooseAgent;
import 'compaction_test.dart' show restOn;
import 'new_chat_runs_on_test.dart' show openNewChat, tipOf;

// A new chat with no role, or on another agent than its role's, starts on
// its agent's own default, which the server names (S98; picker.md, *A new
// chat*, p2): resting on its avatar names it and its card's rows mark it;
// while the server knows no agent's own, the avatar names the agent alone.

/// The server's lists, as `agents.models()` gives them and the app reads
/// them: Claude's Haiku to Fable at low to max, Codex's luna to astra at low
/// to xhigh, each with its own default, [claude]'s and [codex]'s, null for
/// one the server doesn't know.
List<AgentModels> serverLists({wire.RunsOn? claude, wire.RunsOn? codex}) => [
  agentModelsOf(
    wire.AgentModels(
      agent: wire.AgentKind.claude,
      models: ['Haiku', 'Sonnet', 'Opus', 'Fable'],
      efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
      own: claude,
    ),
  ),
  agentModelsOf(
    wire.AgentModels(
      agent: wire.AgentKind.codex,
      models: ['luna', 'terra', 'sol', 'astra'],
      efforts: ['low', 'medium', 'high', 'xhigh'],
      own: codex,
    ),
  ),
];

void main() {
  group(
    "Given a new chat in no role, and the server's lists naming Claude's own Sonnet · xhigh and Codex's own terra · high, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: const [
                  Role(name: 'reviewer', agent: AgentKind.codex),
                ],
              )
              ..models = serverLists(
                claude: wire.RunsOn(model: 'Sonnet', effort: 'xhigh'),
                codex: wire.RunsOn(model: 'terra', effort: 'high'),
              ),
      );

      testWidgets('when it opens and the pointer rests on its avatar, '
          "then its tip says Claude · Sonnet · xhigh, Claude's own.", (
        tester,
      ) async {
        await openNewChat(tester, backend);

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'Claude · Sonnet · xhigh');
      });

      testWidgets('when you open its card, '
          "then its card marks Sonnet and xhigh, Claude's own.", (
        tester,
      ) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', 'xhigh'],
        );
      });

      testWidgets(
        'when you choose Codex in its card and the pointer rests on its avatar, '
        "then its tip says Codex · terra · high, Codex's own.",
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await chooseAgent(tester, 'Codex');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Codex · terra · high');
        },
      );

      testWidgets('when you choose Codex in its card, '
          "then its card marks terra and high, Codex's own.", (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await chooseAgent(tester, 'Codex');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['terra', 'high'],
        );
      });
    },
  );

  group(
    "Given a new chat as the coordinator, whose file names Claude at Opus · max, and the server's lists naming Codex's own sol · medium, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: const [
                  Role(
                    name: Role.coordinator,
                    agent: AgentKind.claude,
                    model: 'Opus',
                    effort: 'max',
                  ),
                ],
              )
              ..models = serverLists(
                codex: wire.RunsOn(model: 'sol', effort: 'medium'),
              ),
      );

      testWidgets(
        'when you choose Codex in its card and the pointer rests on its avatar, '
        "then its tip says Codex · sol · medium, Codex's own.",
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await chooseAgent(tester, 'Codex');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Codex · sol · medium');
        },
      );

      testWidgets('when you choose Codex in its card, '
          "then its card marks sol and medium, Codex's own.", (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await chooseAgent(tester, 'Codex');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['sol', 'medium'],
        );
      });
    },
  );

  group(
    "Given a new chat as the coordinator, whose file names Codex at astra · xhigh, and the server's lists naming Claude's own Fable · low, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: const [
                  Role(
                    name: Role.coordinator,
                    agent: AgentKind.codex,
                    model: 'astra',
                    effort: 'xhigh',
                  ),
                ],
              )
              ..models = serverLists(
                claude: wire.RunsOn(model: 'Fable', effort: 'low'),
              ),
      );

      testWidgets(
        'when you choose Claude in its card and the pointer rests on its avatar, '
        "then its tip says Claude · Fable · low, Claude's own.",
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await chooseAgent(tester, 'Claude');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Claude · Fable · low');
        },
      );

      testWidgets('when you choose Claude in its card, '
          "then its card marks Fable and low, Claude's own.", (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await chooseAgent(tester, 'Claude');

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Fable', 'low'],
        );
      });
    },
  );

  group(
    "Given a new chat in no role, and the server's lists naming no agent's own, as a server that knows neither, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.atRest,
          roleFiles: const [Role(name: 'reviewer', agent: AgentKind.codex)],
        )..models = serverLists(),
      );

      testWidgets('when it opens and the pointer rests on its avatar, '
          'then its tip says Claude.', (tester) async {
        await openNewChat(tester, backend);

        await restOn(tester, newChatDoor);

        expect(tipOf(tester), 'Claude');
      });

      testWidgets('when you open its card, '
          'then its card marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

        await openRunsOn(tester);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });

      testWidgets(
        'when you choose Codex in its card and the pointer rests on its avatar, '
        'then its tip says Codex.',
        (tester) async {
          await openNewChat(tester, backend);
          await openRunsOn(tester);

          await chooseAgent(tester, 'Codex');

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Codex');
        },
      );

      testWidgets('when you choose Codex in its card, '
          'then its card marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);
        await openRunsOn(tester);

        await chooseAgent(tester, 'Codex');

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });
    },
  );

  group(
    "Given a new chat in no role, opened and left for Search while the server's lists named Claude's own Sonnet · xhigh, and Claude's own default moved to Opus · high since, as a pick in another chat moves it, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend =
            FakeBackend(
                chats: ChatState.atRest,
                roleFiles: const [
                  Role(name: 'reviewer', agent: AgentKind.codex),
                ],
              )
              ..models = serverLists(
                claude: wire.RunsOn(model: 'Sonnet', effort: 'xhigh'),
                codex: wire.RunsOn(model: 'terra', effort: 'high'),
              ),
      );

      testWidgets(
        'when you open a new chat again and the pointer rests on its avatar, '
        "then its tip says Claude · Opus · high, Claude's own now.",
        (tester) async {
          await openNewChat(tester, backend);
          await showChat(tester, ChatState.search.id);
          backend.models = serverLists(
            claude: wire.RunsOn(model: 'Opus', effort: 'high'),
            codex: wire.RunsOn(model: 'terra', effort: 'high'),
          );

          await tapPlus(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          await restOn(tester, newChatDoor);

          expect(tipOf(tester), 'Claude · Opus · high');
        },
      );

      testWidgets('when you open a new chat again and its card, '
          "then its card marks Opus and high, Claude's own now.", (
        tester,
      ) async {
        await openNewChat(tester, backend);
        await showChat(tester, ChatState.search.id);
        backend.models = serverLists(
          claude: wire.RunsOn(model: 'Opus', effort: 'high'),
          codex: wire.RunsOn(model: 'terra', effort: 'high'),
        );

        await tapPlus(tester);
        await tester.pump(motionLimit);
        await tester.pump();
        await openRunsOn(tester);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Opus', 'high'],
        );
      });
    },
  );
}
