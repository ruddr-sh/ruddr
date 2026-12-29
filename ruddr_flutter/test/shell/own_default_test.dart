import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show agentModelsOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:ruddr_flutter/src/shell/roles_view.dart' show RoleRunsOn;

import '../phone/new_chat_name_test.dart' as phone show openNewChat;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/picker_fixtures.dart' show grokPickerDefault;
import '../support/templates.dart';
import 'agent_card_test.dart' show chooseAgent, rowsOf, tabOf;
import 'new_chat_runs_on_test.dart' show openNewChat, tapInCard;

// A new chat with no role, or on another agent than its role's, starts on
// its agent's own default, which the server names (S98; picker.md, *A new
// chat*, p2): its card's rows mark it; while the server knows no agent's
// own, they mark none.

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
  testWidgets(
    "Given a phone draft open on Claude's default Sonnet · xhigh, "
    'when the server drops out and returns with Opus · high as the new default, '
    'then the same open card moves its marks when the server comes back (picker/p2).',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest)
        ..models = serverLists(
          claude: wire.RunsOn(model: 'Sonnet', effort: 'xhigh'),
        );
      await phone.openNewChat(tester, backend);

      final chatList = Object();
      backend.reach.waits(
        chatList,
        after: Duration.zero,
        again: true,
        now: () {},
      );
      await deliver(tester);
      final away = backend.reach.value.lost;
      final before = [for (final row in rowsOf(tester)) row.chosen];
      backend.models = serverLists(
        claude: wire.RunsOn(model: 'Opus', effort: 'high'),
      );
      backend.reach.answered(chatList);
      await deliver(tester);

      expect(
        [
          away,
          before,
          [for (final row in rowsOf(tester)) row.chosen],
        ],
        [
          true,
          ['Sonnet', 'xhigh'],
          ['Opus', 'high'],
        ],
      );
    },
  );

  group(
    "Given a role and its team member on Claude's default Sonnet with no effort named,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            TemplatesPage.backend(
                kestrelRoles: [
                  Role(
                    name: 'helper-1',
                    agent: AgentKind.claude,
                    place: TemplatePlace.project,
                    path:
                        '${Projects.kestrel.folder}/.agents/roles/helper-1.md',
                  ),
                ],
                kestrelTeams: [
                  TeamTemplate(
                    name: 'pair',
                    coordinator: const TeamAgent(role: 'coordinator'),
                    members: const [
                      TeamAgent(name: 'builder', role: 'helper-1'),
                    ],
                    place: TemplatePlace.project,
                    path: '${Projects.kestrel.folder}/.agents/teams/pair.md',
                  ),
                ],
              )
              ..models = const [
                AgentModels(
                  agent: AgentKind.claude,
                  models: ['Sonnet', 'Opus'],
                  efforts: ['low', 'high'],
                  listed: [
                    ListedModel('Sonnet', ['low', 'high']),
                    ListedModel('Opus', ['low', 'high']),
                  ],
                  own: StartsOn(model: 'Sonnet'),
                ),
              ];
      });

      testWidgets('when you pick Opus in the role without picking an effort, '
          'then the role file names Opus alone (picker/p2).', (tester) async {
        await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
        await openRolesAndTeams(tester);
        await tester.tap(listRowSaying('helper-1'));
        await settle(tester);
        await tester.tap(find.byType(RoleRunsOn));
        await settle(tester);

        await tester.tap(tabOf('Opus'));
        await settle(tester);
        final role = backend.rolesSaved.single.$1.role;

        expect((role.model, role.effort), ('Opus', null));
      });

      testWidgets(
        'when you pick Opus for the builder without picking an effort, '
        'then the team file names Opus alone for the builder (picker/p2).',
        (tester) async {
          await showAgentsPage(tester, backend, chat: ChatState.designPages.id);
          await openRolesAndTeams(tester);
          await tester.tap(listRowSaying('Pair'));
          await settle(tester);
          await tester.tap(inTeamRow('builder', chipSaying('Claude · Sonnet')));
          await settle(tester);

          await tester.tap(tabOf('Opus'));
          await settle(tester);
          final builder = backend.teamsSaved.single.$1.members.single;

          expect((builder.model, builder.effort), ('Opus', null));
        },
      );
    },
  );

  group(
    "Given Claude never used and its list naming Sonnet as its default without an effort,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: [ChatState.search.copyWith(kind: AgentKind.codex)],
              )
              ..models = [
                agentModelsOf(
                  wire.AgentModels(
                    agent: wire.AgentKind.claude,
                    models: ['Sonnet', 'Opus'],
                    ids: ['claude-sonnet-5-6', 'claude-opus-5-6'],
                    efforts: ['low', 'high'],
                    listed: [
                      wire.ListedAgentModel(
                        name: 'Sonnet',
                        id: 'claude-sonnet-5-6',
                        efforts: ['low', 'high'],
                      ),
                    ],
                    ownModel: 'Sonnet',
                    ownModelId: 'claude-sonnet-5-6',
                  ),
                ),
              ];
      });

      testWidgets('when you open a new chat on the desktop, '
          'then its card marks Sonnet with no effort marked (picker/p2).', (
        tester,
      ) async {
        await openNewChat(tester, backend);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });

      testWidgets(
        'when you pick high in a new desktop chat and send its first message, '
        "then the start names high and uses Claude's default model.",
        (tester) async {
          await openNewChat(tester, backend);

          await tapInCard(tester, 'high');
          await sendFromComposer(tester, 'Count the free berths.');
          await deliver(tester);

          expect(backend.launchedOn, [(null, 'high')]);
        },
      );

      testWidgets('when you open a new chat on the phone, '
          'then its card marks Sonnet with no effort marked (picker/p2).', (
        tester,
      ) async {
        await phone.openNewChat(tester, backend);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', null],
        );
      });
    },
  );

  testWidgets(
    "Given a new chat on the phone and Codex's list naming terra at high and Grok's naming 4.7 256k with no effort, "
    'when you choose Codex and then Grok in its card, '
    "then the card marks each agent's own default as far as the server names it (picker/p2).",
    (tester) async {
      final backend =
          FakeBackend(chats: ChatState.atRest, described: FakeAgents.withGrok)
            ..models = [
              agentModelsOf(
                wire.AgentModels(
                  agent: wire.AgentKind.codex,
                  models: ['terra', 'sol'],
                  ids: ['gpt-6.3-terra', 'gpt-6.3-sol'],
                  efforts: ['low', 'high'],
                  own: wire.RunsOn(
                    model: 'terra',
                    effort: 'high',
                    id: 'gpt-6.3-terra',
                  ),
                  ownModel: 'terra',
                  ownModelId: 'gpt-6.3-terra',
                ),
              ),
              grokPickerDefault(
                model: '4.7 256k',
                id: 'grok-4.7[context=256k]',
              ),
            ];
      await phone.openNewChat(tester, backend);

      await chooseAgent(tester, 'Codex');
      final codex = [for (final row in rowsOf(tester)) row.chosen];
      await chooseAgent(tester, 'Grok');
      final grok = [for (final row in rowsOf(tester)) row.chosen];

      expect(
        [codex, grok],
        [
          ['terra', 'high'],
          ['4.7 256k', null],
        ],
      );
    },
  );

  testWidgets(
    'Given an older server whose lists name no default model or effort, '
    'when you open a new chat on the phone, '
    'then its card marks no model and no effort.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest)
        ..models = serverLists();

      await phone.openNewChat(tester, backend);

      expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
    },
  );

  group("Given a draft with no role and Claude's default at Sonnet · xhigh,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(chats: ChatState.atRest)
        ..models = serverLists(
          claude: wire.RunsOn(model: 'Sonnet', effort: 'xhigh'),
        );
    });

    testWidgets(
      'when a pick on another device sets Opus · high while the desktop draft is open, '
      'then the desktop card moves its marks from Sonnet · xhigh to Opus · high (picker/p2).',
      (tester) async {
        await openNewChat(tester, backend);
        final before = [for (final row in rowsOf(tester)) row.chosen];

        backend.models = serverLists(
          claude: wire.RunsOn(model: 'Opus', effort: 'high'),
        );
        backend.describe(backend.described);
        await deliver(tester);

        expect(
          [
            before,
            [for (final row in rowsOf(tester)) row.chosen],
          ],
          [
            ['Sonnet', 'xhigh'],
            ['Opus', 'high'],
          ],
        );
      },
    );

    testWidgets(
      'when a pick on another device sets Opus · high while the phone draft is open, '
      'then the phone card moves its marks from Sonnet · xhigh to Opus · high (picker/p2).',
      (tester) async {
        await phone.openNewChat(tester, backend);
        final before = [for (final row in rowsOf(tester)) row.chosen];

        backend.models = serverLists(
          claude: wire.RunsOn(model: 'Opus', effort: 'high'),
        );
        backend.describe(backend.described);
        await deliver(tester);

        expect(
          [
            before,
            [for (final row in rowsOf(tester)) row.chosen],
          ],
          [
            ['Sonnet', 'xhigh'],
            ['Opus', 'high'],
          ],
        );
      },
    );
  });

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

      testWidgets('when it opens, '
          "then its card marks Sonnet and xhigh, Claude's own.", (
        tester,
      ) async {
        await openNewChat(tester, backend);

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Sonnet', 'xhigh'],
        );
      });

      testWidgets('when you choose Codex in its card, '
          "then its card marks terra and high, Codex's own.", (tester) async {
        await openNewChat(tester, backend);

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

      testWidgets('when you choose Codex in its card, '
          "then its card marks sol and medium, Codex's own.", (tester) async {
        await openNewChat(tester, backend);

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

      testWidgets('when you choose Claude in its card, '
          "then its card marks Fable and low, Claude's own.", (tester) async {
        await openNewChat(tester, backend);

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

      testWidgets('when it opens, '
          'then its card marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

        expect([for (final row in rowsOf(tester)) row.chosen], [null, null]);
      });

      testWidgets('when you choose Codex in its card, '
          'then its card marks no model and no effort.', (tester) async {
        await openNewChat(tester, backend);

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

      testWidgets('when you open a new chat again, '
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

        expect(
          [for (final row in rowsOf(tester)) row.chosen],
          ['Opus', 'high'],
        );
      });
    },
  );
}
