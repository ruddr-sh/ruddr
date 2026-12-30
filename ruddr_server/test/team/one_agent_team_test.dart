import 'dart:io';

import 'package:ruddr_server/src/agents/agents_here.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pick_fixtures.dart' show listing;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A team on a machine with some of the agents alone (A652; agents.md): a
/// member whose role's agent isn't there starts on its coordinator's own, and
/// a template's agent that isn't on the first that is, each on that one's own
/// model and effort, and the line `ruddr agent start` prints says so.
void main() {
  withServerpod('A team with some agents alone', (builder, endpoints) {
    /// What hc last ran for chat [chatId], on [kind]: its model and its effort
    /// as named, each null for none.
    ({String? model, String? effort}) runsOn(
      ChatWorld world,
      int chatId,
      AgentKind kind,
    ) {
      final argv = (runOf(world.core, chatId)['argv']! as List).cast<String>();
      final choices = LaunchRecipe.choicesIn(kind, argv);
      return (model: choices.model, effort: choices.effort);
    }

    group(
      'Given a coordinator on Codex, on a PC with Codex alone, its implementer role on Claude\'s opus at high,',
      () {
        late ChatWorld world;
        late Teammate coordinator;

        setUp(() async {
          final roles = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => roles.delete(recursive: true));
          await File('${roles.path}/implementer.md').writeAsString(
            '---\nagent: claude\nmodel: opus\neffort: high\n---\n'
            'You implement the task.\n',
          );
          world = await ChatWorld.start(
            builder,
            roles: Roles(directory: roles.path),
            models: await listing('''
codex:
  models:
    luna: gpt-6-luna
    terra: gpt-6.1-terra
  efforts: [low, high, xhigh]
'''),
          );
          world.agents.here = AgentsHere(
            has: {AgentKind.codex}.contains,
            signedOut: () => const [],
          );
          RuddrServices.team = world.team;
          addTearDown(() => RuddrServices.team = null);
          coordinator = await coordinatorIn(world, kind: AgentKind.codex);
        });

        test(
          'when it starts an implementer, '
          'then the member runs in its role on Codex, with neither opus nor high.',
          () async {
            final member = await startIn(world, coordinator, 'implementer');

            final chat = world.agents.chat(member.chatId)!;
            final on = runsOn(world, member.chatId, AgentKind.codex);
            expect(
              (
                kind: chat.agentKind,
                role: chat.role,
                opus: on.model == 'opus',
                high: on.effort == 'high',
              ),
              (
                kind: AgentKind.codex,
                role: 'implementer',
                opus: false,
                high: false,
              ),
            );
          },
        );

        test(
          'when it starts an implementer by ruddr agent start, '
          'then its line says that it runs on Codex, and that Claude isn\'t on this PC.',
          () async {
            final line = await endpoints.team.start(
              builder,
              coordinator.token,
              'implementer',
              null,
              null,
              'Fix the parser',
            );

            final member = memberNamed(
              world,
              coordinator.chatId,
              'implementer',
            );
            expect(
              line,
              'started implementer, chat ${member.id} · on Codex: Claude, '
              'which its role names, isn\'t on this PC',
            );
          },
        );

        test(
          'when it starts an implementer with --model terra, '
          'then the member runs on Codex\'s gpt-6.1-terra.',
          () async {
            await world.team.start(
              coordinator.token,
              role: 'implementer',
              task: 'Fix the parser',
              model: 'terra',
            );

            final member = memberNamed(
              world,
              coordinator.chatId,
              'implementer',
            );
            expect(
              runsOn(world, member.id!, AgentKind.codex).model,
              'gpt-6.1-terra',
            );
          },
        );

        test(
          'when Claude is then on the PC, and it starts an implementer, '
          'then the member runs on Claude\'s opus at high, its role\'s.',
          () async {
            world.agents.here = AgentsHere(
              has: {AgentKind.claude, AgentKind.codex}.contains,
              signedOut: () => const [],
            );
            final member = await startIn(world, coordinator, 'implementer');

            expect(
              (
                kind: world.agents.chat(member.chatId)!.agentKind,
                on: runsOn(world, member.chatId, AgentKind.claude),
              ),
              (
                kind: AgentKind.claude,
                on: (model: 'opus', effort: 'high'),
              ),
            );
          },
        );
      },
    );

    test(
      'Given a coordinator on Claude, on a PC with Claude alone, its reviewer role on Codex, '
      'when it starts a reviewer, '
      'then the member runs in its role on Claude.',
      () async {
        final world = await teamWorld(builder);
        world.agents.here = AgentsHere(
          has: {AgentKind.claude}.contains,
          signedOut: () => const [],
        );
        final coordinator = await coordinatorIn(world);

        final member = await startIn(world, coordinator, 'reviewer');

        final chat = world.agents.chat(member.chatId)!;
        expect((chat.agentKind, chat.role), (AgentKind.claude, 'reviewer'));
      },
    );

    test(
      'Given a coordinator on Antigravity, on a PC with Antigravity alone, its implementer role on Claude, '
      'when it starts an implementer, '
      'then the member runs in its role on Antigravity.',
      () async {
        final world = await teamWorld(builder);
        world.agents.here = AgentsHere(
          has: {AgentKind.antigravity}.contains,
          signedOut: () => const [],
        );
        final coordinator = await coordinatorIn(
          world,
          kind: AgentKind.antigravity,
        );

        final member = await startIn(world, coordinator, 'implementer');

        final chat = world.agents.chat(member.chatId)!;
        expect(
          (chat.agentKind, chat.role),
          (AgentKind.antigravity, 'implementer'),
        );
      },
    );

    test(
      'Given a coordinator on Grok, on a PC with Grok alone, its implementer role on Claude, '
      'when it starts an implementer, '
      'then the member runs in its role on Grok.',
      () async {
        final world = await teamWorld(builder);
        world.agents.here = AgentsHere(
          has: {AgentKind.grok}.contains,
          signedOut: () => const [],
        );
        final coordinator = await coordinatorIn(world, kind: AgentKind.grok);

        final member = await startIn(world, coordinator, 'implementer');

        final chat = world.agents.chat(member.chatId)!;
        expect((chat.agentKind, chat.role), (AgentKind.grok, 'implementer'));
      },
    );

    group(
      'Given a PC with Codex, signed out, and Grok, your implementer on Claude and your reviewer on Codex,',
      () {
        late ChatWorld world;
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'app');
          world = await teamWorld(
            builder,
            projects: ProjectService(
              withSession: <T>(action) => action(builder.build()),
              environment: scratchGit,
            ),
          );
          world.agents.here = AgentsHere(
            has: {AgentKind.codex, AgentKind.grok}.contains,
            signedOut: () => const [AgentKind.codex],
          );
        });

        group(
          'when a team starts there from a template: its coordinator on Claude, an implementer on opus and a reviewer,',
          () {
            late Chat lead;
            late List<Chat> members;

            setUpAll(() async {
              final started = await world.team.startTeam(
                repository,
                TeamTemplate(
                  name: 'build',
                  coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                  members: [
                    TeamTemplateAgent(role: 'implementer', model: 'opus'),
                    TeamTemplateAgent(role: 'reviewer'),
                  ],
                  about: 'Builds the app.',
                ),
              );
              lead = world.agents.chat(started.chatId)!;
              List<Chat> led() =>
                  world.agents.chats.values
                      .where((chat) => chat.coordinatorChatId == lead.id)
                      .toList()
                    ..sort((a, b) => a.id!.compareTo(b.id!));
              await until(
                () => led().length == 2,
                what: 'both members to start',
              );
              members = led();
            });

            test(
              'then its coordinator runs on Grok, the first there that\'s signed in.',
              () {
                expect(lead.agentKind, AgentKind.grok);
              },
            );

            test('then its implementer runs on Grok, not on opus.', () {
              expect(
                (members.first.agentKind, members.first.model == 'opus'),
                (AgentKind.grok, false),
              );
            });

            test(
              'then its reviewer runs on Codex, its role\'s, which is there.',
              () {
                expect(members.last.agentKind, AgentKind.codex);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
