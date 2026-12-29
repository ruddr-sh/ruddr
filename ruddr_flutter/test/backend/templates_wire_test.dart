import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/model/role.dart';

import '../support/fake_api.dart';

// Roles and team templates in two places, on the wire (A90, on S101):
// what the app reads of each, and what it writes and starts.

void main() {
  test(
    "Given the server's roles for project 3, its own reviewer and yours it replaces, "
    'when the app reads them for project 3, '
    'then it asks for project 3, and each comes with its place, its path and whether it is replaced.',
    () async {
      final api = FakeApi()
        ..roleFiles = [
          wire.AgentRole(
            name: 'reviewer',
            agent: wire.AgentKind.codex,
            model: 'astra',
            effort: 'xhigh',
            place: wire.TemplatePlace.project,
            path: '/home/you/kestrel/.agents/roles/reviewer.md',
          ),
          wire.AgentRole(
            name: 'reviewer',
            agent: wire.AgentKind.claude,
            place: wire.TemplatePlace.yours,
            path: '/home/you/.local/share/ruddr/roles/reviewer.md',
            replaced: true,
          ),
        ];

      final roles = await ServerBackend(api).roles(project: const ProjectId(3));

      expect(api.calls.single.join(' '), 'roles 3');
      expect(roles, const [
        Role(
          name: 'reviewer',
          agent: AgentKind.codex,
          model: 'astra',
          effort: 'xhigh',
          place: TemplatePlace.project,
          path: '/home/you/kestrel/.agents/roles/reviewer.md',
        ),
        Role(
          name: 'reviewer',
          agent: AgentKind.claude,
          place: TemplatePlace.yours,
          path: '/home/you/.local/share/ruddr/roles/reviewer.md',
          replaced: true,
        ),
      ]);
    },
  );

  test(
    'Given a role of project 3 written in place, '
    'when the app saves it, '
    'then the server gets its place, what it runs on and its instructions, for project 3.',
    () async {
      final api = FakeApi();

      await ServerBackend(api).saveRole(
        const RoleFile(
          role: Role(
            name: 'planner',
            agent: AgentKind.claude,
            model: 'Opus',
            effort: 'high',
            place: TemplatePlace.project,
          ),
          body: '# Planner',
        ),
        project: const ProjectId(3),
      );

      final [_, sent as wire.RoleTemplate, project as int?] = api.calls.single;
      expect(
        (
          name: sent.role.name,
          agent: sent.role.agent,
          model: sent.role.model,
          effort: sent.role.effort,
          place: sent.role.place,
          body: sent.body,
          project: project,
        ),
        (
          name: 'planner',
          agent: wire.AgentKind.claude,
          model: 'Opus',
          effort: 'high',
          place: wire.TemplatePlace.project,
          body: '# Planner',
          project: 3,
        ),
      );
    },
  );

  test(
    "Given a server that writes chat 5's team as kestrel's design-pages, "
    "when the app saves chat 5's team as the project's own template design-pages, "
    'then it asks for chat 5, the name and the project, and gets the template with its place and its path.',
    () async {
      final api = FakeApi()
        ..teamTemplates = [
          wire.TeamTemplate(
            name: 'design-pages',
            coordinator: wire.TeamTemplateAgent(role: 'coordinator'),
            members: [],
            about: '',
            place: wire.TemplatePlace.project,
            path: '/home/you/kestrel/.agents/teams/design-pages.md',
          ),
        ];

      final saved = await ServerBackend(
        api,
      ).saveTeamFrom(const ChatId(5), 'design-pages', TemplatePlace.project);

      expect(api.calls.single.join(' '), 'saveTeamFrom 5 design-pages project');
      expect(
        saved,
        const TeamTemplate(
          name: 'design-pages',
          coordinator: TeamAgent(role: 'coordinator'),
          place: TemplatePlace.project,
          path: '/home/you/kestrel/.agents/teams/design-pages.md',
        ),
      );
    },
  );

  test(
    "Given the server's team templates, kestrel's Build team with its coordinator and a reviewer on Codex, "
    'when the app reads them, '
    'then each comes with its agents, its place and its path.',
    () async {
      final api = FakeApi()
        ..teamTemplates = [
          wire.TeamTemplate(
            name: 'build-team',
            coordinator: wire.TeamTemplateAgent(role: 'coordinator'),
            members: [
              wire.TeamTemplateAgent(
                name: 'app-reviewer',
                role: 'reviewer',
                agent: wire.AgentKind.codex,
              ),
            ],
            about: 'Build and review.',
            place: wire.TemplatePlace.project,
            path: '/home/you/kestrel/.agents/teams/build-team.md',
          ),
        ];

      final teams = await ServerBackend(api).teams();

      expect(teams, const [
        TeamTemplate(
          name: 'build-team',
          coordinator: TeamAgent(role: 'coordinator'),
          members: [
            TeamAgent(
              name: 'app-reviewer',
              role: 'reviewer',
              agent: AgentKind.codex,
            ),
          ],
          about: 'Build and review.',
          place: TemplatePlace.project,
          path: '/home/you/kestrel/.agents/teams/build-team.md',
        ),
      ]);
    },
  );

  test(
    'Given a team of a lead coordinator with face s1 and an app-reviewer on Codex at high with face s2, '
    'when the app starts it in kestrel, '
    "then the server starts it there, each agent in its role, on what it runs on, with its face, the coordinator's chat named lead, and that chat is the one it answers.",
    () async {
      final api = FakeApi();

      final chat = await ServerBackend(api).startTeam(
        '~/code/kestrel',
        const TeamTemplate(
          name: 'build-team',
          coordinator: TeamAgent(
            name: 'lead',
            role: 'coordinator',
            agent: AgentKind.claude,
            seed: 's1',
          ),
          members: [
            TeamAgent(
              name: 'app-reviewer',
              role: 'reviewer',
              agent: AgentKind.codex,
              effort: 'high',
              seed: 's2',
            ),
          ],
        ),
      );

      final [_, folder as String, sent as wire.TeamTemplate, name as String?] =
          api.calls.single;
      String agentOf(wire.TeamTemplateAgent agent) => [
        ?agent.name,
        ?agent.role,
        ?agent.agent?.name,
        ?agent.model,
        ?agent.effort,
        ?agent.avatarSeed,
      ].join(' · ');
      expect(
        (
          folder: folder,
          agents: [
            agentOf(sent.coordinator),
            for (final member in sent.members) agentOf(member),
          ].join(' | '),
          name: name,
          chat: chat,
        ),
        (
          folder: '~/code/kestrel',
          agents:
              'lead · coordinator · claude · s1 | '
              'app-reviewer · reviewer · codex · high · s2',
          name: 'lead',
          chat: const ChatId(12),
        ),
      );
    },
  );

  test("Given a server that refuses a team as there's no role tester, "
      'when the app starts one, '
      "then it's refused in the server's words.", () async {
    final api = FakeApi()
      ..teamRefusal = wire.AgentException(
        kind: wire.AgentErrorKind.invalid,
        message: "there's no role tester",
      );

    final started = ServerBackend(api).startTeam(
      '~/code/kestrel',
      const TeamTemplate(
        name: 'audit',
        coordinator: TeamAgent(role: 'coordinator'),
        members: [TeamAgent(role: 'tester')],
      ),
    );

    await expectLater(
      started,
      throwsA(
        isA<Refused>().having(
          (refused) => refused.reason,
          'reason',
          "There's no role tester.",
        ),
      ),
    );
  });
}
