import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart';
import 'package:ruddr_flutter/src/model/agents.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart'
    show machineProvider;
import 'package:ruddr_flutter/src/shell/new_team.dart';

import '../support/fake_api.dart';
import '../support/goals.dart' show codexKeepingGoals, codexKeepingGoalsOn;
import '../support/wire_fixtures.dart';
import 'bring_in_wire_test.dart' show designPagesOnTheWire;
import 'machine_test.dart' show reading;
import 'server_backend_test.dart' show backendOver, heard, snapshotOf;

// Each agent as the server's registry describes it (S180, L238; A147): the
// app reads its name, its program, its mark and what it can do from its
// descriptor, never from a switch on its kind, and the generic fields the
// wire grew for any agent.

/// Claude's mark as a test gives it: a square.
const _square =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
    '<path d="M4 4h16v16H4Z"/></svg>';

void main() {
  group(
    "Given a server that says Claude isn't on its PC, and Codex and Grok are, Codex signed out,",
    () {
      late FakeApi api;

      setUp(() {
        wire.AgentDescriptor described(
          wire.AgentKind kind,
          String name, {
          required bool here,
          required bool? signedIn,
        }) => wire.AgentDescriptor(
          kind: kind,
          name: name,
          program: name,
          mark: _square,
          can: [],
          compactsWhenIdle: false,
          here: here,
          signedIn: signedIn,
        );
        api = FakeApi()
          ..agentDescriptors = [
            described(
              wire.AgentKind.claude,
              'Claude',
              here: false,
              signedIn: null,
            ),
            described(
              wire.AgentKind.codex,
              'Codex',
              here: true,
              signedIn: false,
            ),
            described(wire.AgentKind.grok, 'Grok', here: true, signedIn: true),
          ];
      });

      test('when the app reads its agents, '
          'then Codex and Grok are those on the PC (A652).', () async {
        final agents = await backendOver(api).agents();

        expect(
          agents.here.map((agent) => agent.name).join(', '),
          'Codex, Grok',
        );
      });

      test(
        'when the app reads its agents, '
        'then what nobody chose runs on Grok, the first signed in (A652).',
        () async {
          final agents = await backendOver(api).agents();

          expect(agents.first, const AgentKind('grok'));
        },
      );
    },
  );

  test("Given a server from before A652, which doesn't say what's on its PC, "
      'when the app reads its agents, '
      'then each is taken to be there.', () async {
    final api = FakeApi()
      ..agentDescriptors = [
        wire.AgentDescriptor(
          kind: wire.AgentKind.codex,
          name: 'Codex',
          program: 'Codex',
          mark: _square,
          can: [],
          compactsWhenIdle: false,
        ),
      ];

    final agents = await backendOver(api).agents();

    expect(agents.here.map((agent) => agent.name).join(', '), 'Codex');
  });

  group(
    "Given an app that read a server's registry describing Grok with no subscriptions, its machine watched,",
    () {
      late FakeApi api;
      late ProviderContainer container;
      final grokThen = wire.AgentDescriptor(
        kind: wire.AgentKind.grok,
        name: 'Grok',
        program: 'Grok Build',
        mark: _square,
        can: [wire.AgentCan.allowHook, wire.AgentCan.lists],
        compactsWhenIdle: false,
      );

      setUp(() async {
        api = FakeApi()..agentDescriptors = [grokThen];
        container = ProviderContainer.test(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        final opened = api.machineOpened;
        container.listen(machineProvider, (_, _) {});
        await opened;
        await container.read(agentsProvider.future);
      });

      test(
        'when the server restarts into one describing Grok\'s login subscriptions, and its machine comes back, '
        'then the app reads Grok as taking login subscriptions (S383).',
        () async {
          api.agentDescriptors = [
            grokThen.copyWith(
              can: [
                wire.AgentCan.allowHook,
                wire.AgentCan.lists,
                wire.AgentCan.loginSubscriptions,
              ],
            ),
          ];
          final reopened = api.machineOpened;
          await api.machines.single.close();
          await reopened;
          await api.tellMachine(reading(wire.Machine()));

          final agents = await container.read(agentsProvider.future);
          expect(agents.of(const AgentKind('grok')).can, {
            AgentCan.allowHook,
            AgentCan.lists,
            AgentCan.loginSubscriptions,
          });
        },
      );
    },
  );

  test(
    "Given the server's word that an agent's switch saves a pick as your default, and that its launch does, "
    'when the app reads each, '
    'then it reads them as what the agent can do (L446).',
    () {
      expect(
        [
          agentCanOf(wire.AgentCan.switchSavesDefault),
          agentCanOf(wire.AgentCan.launchSavesDefault),
        ],
        [AgentCan.switchSavesDefault, AgentCan.launchSavesDefault],
      );
    },
  );

  test(
    "Given the server's word that an agent's sign-in asks how you sign in before its link, "
    'when the app reads it, '
    'then it reads it as what the agent can do (A449).',
    () {
      expect(agentCanOf(wire.AgentCan.signInMenu), AgentCan.signInMenu);
    },
  );

  test(
    "Given the server's registry, Claude with its Allow? hook and a warm cache, compacting when idle, then Codex with resets, "
    'when the app reads it, '
    'then each agent reads its name, its program, its mark, what it can do and its idle rule, in its order.',
    () {
      final agents = agentsOf([
        wire.AgentDescriptor(
          kind: wire.AgentKind.claude,
          name: 'Claude',
          program: 'Claude Code',
          mark: _square,
          can: [wire.AgentCan.allowHook, wire.AgentCan.warmCache],
          compactsWhenIdle: true,
        ),
        wire.AgentDescriptor(
          kind: wire.AgentKind.codex,
          name: 'Codex',
          program: 'Codex',
          mark: _square,
          can: [wire.AgentCan.resets],
          compactsWhenIdle: false,
        ),
      ]);

      expect(agents.all, [
        const AgentDescriptor(
          kind: AgentKind.claude,
          name: 'Claude',
          program: 'Claude Code',
          mark: _square,
          can: {AgentCan.allowHook, AgentCan.warmCache},
          compactsWhenIdle: true,
        ),
        const AgentDescriptor(
          kind: AgentKind.codex,
          name: 'Codex',
          program: 'Codex',
          mark: _square,
          can: {AgentCan.resets},
        ),
      ]);
    },
  );

  test(
    "Given Claude's descriptor saying it can do what the app doesn't know yet, beside its Allow? hook, "
    'when the app reads it, '
    'then Claude can do its Allow? hook alone.',
    () {
      final agents = agentsOf([
        wire.AgentDescriptor(
          kind: wire.AgentKind.claude,
          name: 'Claude',
          program: 'Claude Code',
          mark: _square,
          can: [wire.AgentCan.unknown, wire.AgentCan.allowHook],
          compactsWhenIdle: true,
        ),
      ]);

      expect(agents.of(AgentKind.claude).can, {AgentCan.allowHook});
    },
  );

  test(
    'Given a row on S80, which its agent reviews, with the headline "Two units left" from before its last words, '
    'when the app maps it, '
    'then its chat names the unit it reviews, and its headline beside its last words.',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(
          unit: wire.ChatUnit(
            name: 'S80',
            title: 'The picker follows the pointer',
            reviews: true,
          ),
          headline: 'Two units left',
          headlineAt: DateTime.utc(2026, 11, 6, 9),
          latestMessage: 'S79 is in.',
          latestMessageAt: DateTime.utc(2026, 11, 6, 10),
        ),
      );

      expect(
        (chat.unit, chat.headline, chat.latest),
        (
          const ChatUnit(
            'S80',
            'The picker follows the pointer',
            reviews: true,
          ),
          'Two units left',
          'S79 is in.',
        ),
      );
    },
  );

  test(
    "Given Retry fix's row blocked on a permission with no Allow?, and its screen, its agent Claude described with no Allow? hook, "
    'when the app maps it, '
    'then its agent stopped at its own dialog, which its screen shows.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
        ),
        screen: 'Allow command? [y/n]',
        agents: const Agents([
          AgentDescriptor(
            kind: AgentKind.claude,
            name: 'Claude',
            program: 'Claude Code',
            mark: _square,
          ),
        ]),
      );

      expect(
        (chat.state, chat.stop, chat.attention),
        (AgentState.stopped, AgentStop.ownDialog, 'Allow command? [y/n]'),
      );
    },
  );

  test(
    "Given Retry fix's row blocked on a permission with no Allow? yet, its agent Claude described with its Allow? hook, "
    'when the app maps it, '
    'then its agent rests, waiting for the Allow?.',
    () {
      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
        ),
        screen: 'Allow command? [y/n]',
        agents: FakeAgents.all,
      );

      expect((chat.state, chat.stop), (AgentState.idle, null));
    },
  );

  test(
    "Given Retry fix's row on Codex blocked on a permission, and its screen, Codex described with its permission hook and resets, as the server describes it (S385), "
    'when the app maps it, '
    'then its agent stopped at its own dialog, which its screen shows.',
    () {
      final agents = agentsOf([
        wire.AgentDescriptor(
          kind: wire.AgentKind.codex,
          name: 'Codex',
          program: 'Codex',
          mark: _square,
          can: [wire.AgentCan.permissionHook, wire.AgentCan.resets],
          compactsWhenIdle: false,
        ),
      ]);

      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
        ).copyWith(agentKind: wire.AgentKind.codex),
        screen: 'Allow command? [y/n]',
        agents: agents,
      );

      expect(
        (chat.stop, chat.attention),
        (AgentStop.ownDialog, 'Allow command? [y/n]'),
      );
    },
  );

  test(
    "Given a Codex session the server places in its agent's own app, as `where` names it for any agent, "
    'when the app maps it, '
    "then it is in its agent's own app, which Codex's name names: Codex Desktop.",
    () {
      final agent = foundAgentOf(
        designPagesOnTheWire().copyWith(
          kind: wire.AgentKind.codex,
          place: wire.FoundPlace.codexDesktop,
          where: wire.FoundPlace.desktop,
        ),
      );

      expect(
        (agent.place, agent.place?.labelFor('Codex')),
        (FoundPlace.desktop, 'Codex Desktop'),
      );
    },
  );

  test(
    "Given kestrel's disk on the wire, Claude's sessions 6 GB and Codex's 2 GB as each agent's, "
    'when the app maps it, '
    'then its sessions take 8 GB.',
    () {
      const gb = 1 << 30;

      final disk = diskReadingOf(
        wire.DiskReading(
          at: DateTime.utc(2026, 11, 27, 15),
          projects: [
            wire.ProjectDisk(
              projectId: 3,
              worktrees: [],
              checkoutCount: 0,
              scratchpadFolders: 0,
              agentSessions: [
                wire.AgentSessions(agent: wire.AgentKind.claude, bytes: 6 * gb),
                wire.AgentSessions(agent: wire.AgentKind.codex, bytes: 2 * gb),
              ],
            ),
          ],
        ),
      );

      expect(disk.projects.single.sessions, 8 * gb);
    },
  );

  test(
    "Given the server's registry, Claude, then two agents of kinds this app can't read, Future A with its Allow? hook and Future B with none, "
    "when the app reads a chat of Future B's blocked on a permission, "
    'then it reads as an agent the registry doesn\'t describe, stopped at its own dialog.',
    () {
      final agents = agentsOf([
        wire.AgentDescriptor(
          kind: wire.AgentKind.claude,
          name: 'Claude',
          program: 'Claude Code',
          mark: _square,
          can: [wire.AgentCan.allowHook],
          compactsWhenIdle: true,
        ),
        wire.AgentDescriptor.fromJson({
          'kind': 'future-a',
          'name': 'Future A',
          'program': 'Future A Agent',
          'mark': '',
          'can': ['allowHook'],
          'compactsWhenIdle': true,
        }),
        wire.AgentDescriptor.fromJson({
          'kind': 'future-b',
          'name': 'Future B',
          'program': 'Future B Agent',
          'mark': '',
          'can': <String>[],
          'compactsWhenIdle': false,
        }),
      ]);

      final chat = chatOf(
        retryFixRow(
          status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
        ).copyWith(agentKind: wire.AgentKind.fromJson('future-b')),
        agents: agents,
      );

      expect(
        (agents.of(chat.kind).name, chat.stop),
        (AgentDescriptor.unknown(chat.kind).name, AgentStop.ownDialog),
      );
    },
  );

  test(
    "Given Retry fix's row launched under the id w1-7, "
    'when the app maps it, '
    'then its chat carries w1-7, by which the window that launched it knows it (S629).',
    () {
      final chat = chatOf(
        retryFixRow().copyWith(sendId: 'w1-7'),
        agents: FakeAgents.all,
      );

      expect(chat.sendId, 'w1-7');
    },
  );

  test(
    "Given an app that read the server's registry, whose Codex keeps no goal, "
    'when the server tells its agents anew, Codex keeping one, '
    "then the app's Codex keeps one, the registry read once.",
    () async {
      final api = FakeApi();
      final app = ProviderContainer(
        overrides: [backendProvider.overrideWithValue(backendOver(api))],
      );
      addTearDown(app.dispose);
      app.listen(agentsProvider, (_, _) {});
      heard(app.read(backendProvider).watchChats());
      await app.read(agentsProvider.future);
      await pumpEventQueue();

      api.lists.last.add(
        wire.ChatListEvent(
          kind: wire.ChatListEventKind.agents,
          agents: [
            for (final agent in codexKeepingGoals.all) wireDescriptorOf(agent),
          ],
        ),
      );
      await pumpEventQueue();

      expect(
        (
          app.read(agentProvider(AgentKind.codex)).can.contains(AgentCan.goals),
          api.descriptorReads,
        ),
        (true, 1),
      );
    },
  );

  test("Given the server's registry, whose Codex sets a goal on Second alone, "
      'when the app reads it, '
      'then its Codex keeps a goal on Second, and none on Main.', () {
    final codex = agentsOf([
      for (final agent in codexKeepingGoalsOn(const {'Second'}).all)
        wireDescriptorOf(agent),
    ]).of(AgentKind.codex);

    expect(
      [
        for (final account in ['Main', 'Second'])
          codex.canOn(account).contains(AgentCan.goals),
      ],
      [false, true],
    );
  });

  group(
    "Given the server's registry, Claude first, which hasn't answered yet, and a new chat opened in /home/you/kestrel,",
    () {
      late FakeApi api;
      late Completer<void> answer;
      late ProviderContainer app;
      late NewChatNotifier newChat;

      setUp(() {
        answer = Completer<void>();
        api = FakeApi()..descriptorsHeld = answer.future;
        app = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(app.dispose);
        app.listen(agentsProvider, (_, _) {});
        newChat = app.read(newChatProvider.notifier)
          ..open()
          ..moveToFolder('/home/you/kestrel');
      });

      test('when the registry answers and its first message is sent, '
          'then its agent starts on Claude.', () async {
        final key = app.read(newChatProvider)!.key;
        answer.complete();
        await app.read(agentsProvider.future);

        await newChat.send(key, 'Draw the Projects view.');

        expect(api.launchRequests.single.kind, wire.AgentKind.claude);
      });

      test('when its first message is sent and then the registry answers, '
          'then its agent starts on Claude.', () async {
        final key = app.read(newChatProvider)!.key;

        final sent = newChat.send(key, 'Draw the Projects view.');
        answer.complete();
        await sent;

        expect(api.launchRequests.single.kind, wire.AgentKind.claude);
      });

      test(
        'when it is put on Codex, and then the registry answers and its first message is sent, '
        'then its agent starts on Codex.',
        () async {
          final key = app.read(newChatProvider)!.key;

          newChat.runOn(AgentKind.codex);
          answer.complete();
          await app.read(agentsProvider.future);
          await newChat.send(key, 'Draw the Projects view.');

          expect(api.launchRequests.single.kind, wire.AgentKind.codex);
        },
      );
    },
  );

  group(
    "Given the server's registry, Codex first, which hasn't answered yet, and New team opened on Empty in Sandbox, a project with no roles or templates, as a new chat's Role opens it,",
    () {
      late FakeApi api;
      late Completer<void> answer;
      late ProviderContainer app;
      late NewTeamNotifier newTeam;

      setUp(() async {
        answer = Completer<void>();
        api = FakeApi()
          ..descriptorsHeld = answer.future
          ..agentDescriptors = [
            wireDescriptorOf(FakeAgents.codex),
            wireDescriptorOf(FakeAgents.claude),
          ]
          ..projectViews = [
            wire.ProjectView(
              id: 40,
              name: 'Sandbox',
              folder: '/home/you/sandbox',
              palette: wire.ProjectPalette.teal,
              notes: 0,
            ),
          ];
        app = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(app.dispose);
        app.listen(agentsProvider, (_, _) {});
        app.listen(projectsProvider, (_, _) {});
        final sandbox = (await app.read(projectsProvider.future)).single;
        final read = Completer<void>();
        app.listen(newTeamProvider, (_, team) {
          if (team?.templates != null && !read.isCompleted) read.complete();
        });
        newTeam = app.read(newTeamProvider.notifier)
          ..openOn(null, project: sandbox, folder: sandbox.folder);
        await read.future;
      });

      test('when the registry answers and the team is started, '
          'then its coordinator starts on Codex.', () async {
        answer.complete();
        await app.read(agentsProvider.future);
        unawaited(newTeam.start());
        await pumpEventQueue();

        expect(_startedTeam(api).coordinator.agent, wire.AgentKind.codex);
      });

      test('when the team is started and then the registry answers, '
          'then its coordinator starts on Codex.', () async {
        unawaited(newTeam.start());
        answer.complete();
        await pumpEventQueue();

        expect(_startedTeam(api).coordinator.agent, wire.AgentKind.codex);
      });

      test(
        'when its coordinator is put on Claude, and then the registry answers and the team is started, '
        'then its coordinator starts on Claude.',
        () async {
          final coordinator = app.read(newTeamProvider)!.rows.first.key;

          newTeam.runOn(coordinator, AgentKind.claude);
          answer.complete();
          await app.read(agentsProvider.future);
          unawaited(newTeam.start());
          await pumpEventQueue();

          expect(_startedTeam(api).coordinator.agent, wire.AgentKind.claude);
        },
      );
    },
  );

  group(
    "Given the server's registry, which hasn't answered yet, and New team opened on Sandbox's saved team Build team, whose coordinator runs on Codex, as a new chat's Role opens it,",
    () {
      late FakeApi api;
      late Completer<void> answer;
      late ProviderContainer app;
      late NewTeamNotifier newTeam;

      setUp(() async {
        answer = Completer<void>();
        api = FakeApi()
          ..descriptorsHeld = answer.future
          ..projectViews = [
            wire.ProjectView(
              id: 40,
              name: 'Sandbox',
              folder: '/home/you/sandbox',
              palette: wire.ProjectPalette.teal,
              notes: 0,
            ),
          ]
          ..teamTemplates = [
            wire.TeamTemplate(
              name: 'Build team',
              coordinator: wire.TeamTemplateAgent(agent: wire.AgentKind.codex),
              members: [],
              about: '',
              place: wire.TemplatePlace.project,
            ),
          ];
        app = ProviderContainer(
          overrides: [backendProvider.overrideWithValue(backendOver(api))],
        );
        addTearDown(app.dispose);
        app.listen(agentsProvider, (_, _) {});
        app.listen(projectsProvider, (_, _) {});
        final sandbox = (await app.read(projectsProvider.future)).single;
        final build =
            (await app.read(backendProvider).teams(project: sandbox.id)).single;
        final read = Completer<void>();
        app.listen(newTeamProvider, (_, team) {
          if (team?.templates != null && !read.isCompleted) read.complete();
        });
        newTeam = app.read(newTeamProvider.notifier)
          ..openOn(build, project: sandbox, folder: sandbox.folder);
        await read.future;
      });

      test('when the team is started, '
          'then no team starts while the registry hasn\'t answered.', () async {
        unawaited(newTeam.start());
        await pumpEventQueue();

        expect(api.calls.where((call) => call.first == 'startTeam'), isEmpty);
      });

      test('when the team is started and then the registry answers, '
          'then its coordinator starts on Codex.', () async {
        unawaited(newTeam.start());
        await pumpEventQueue();
        answer.complete();
        await pumpEventQueue();

        expect(_startedTeam(api).coordinator.agent, wire.AgentKind.codex);
      });
    },
  );

  group(
    "Given the server describing Claude with its Allow? hook, whose registry hasn't answered yet,",
    () {
      late FakeApi api;
      late Completer<void> answer;
      late List<List<Chat>> lists;

      setUp(() async {
        answer = Completer<void>();
        api = FakeApi()
          ..tellsAgents = false
          ..descriptorsHeld = answer.future;
        lists = heard(backendOver(api).watchChats());
        await pumpEventQueue();
      });

      test(
        'when it lists Retry fix blocked on a permission, its Allow? on its way, '
        'then the app lists no chat yet.',
        () async {
          await api.list(snapshotOf([_blockedOnAPermission()]));

          expect(lists, isEmpty);
        },
      );

      test(
        'when it lists Retry fix blocked on a permission, its Allow? on its way, and then its registry answers, '
        "then Retry fix's agent rests, waiting for its Allow?.",
        () async {
          await api.list(snapshotOf([_blockedOnAPermission()]));
          answer.complete();
          await pumpEventQueue();

          expect(
            [for (final chat in lists.last) (chat.name, chat.state, chat.stop)],
            [('Retry fix', AgentState.idle, null)],
          );
        },
      );
    },
  );
}

/// The team New team asked the server to start, its one start.
wire.TeamTemplate _startedTeam(FakeApi api) =>
    api.calls.singleWhere((call) => call.first == 'startTeam')[2]
        as wire.TeamTemplate;

/// Retry fix's row blocked on a permission, with no Allow? yet.
wire.ChatListRow _blockedOnAPermission() => retryFixRow(
  status: statusOf(wire.AgentState.blocked, blockKind: 'permission'),
);
