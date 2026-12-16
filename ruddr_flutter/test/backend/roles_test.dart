import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/role.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_api.dart';

void main() {
  test(
    'Given the server\'s roles, the coordinator on Claude with Opus and the reviewer on Codex, '
    'when the app reads them, '
    "then each is its name, the agent its file names and the model and effort it names, in the server's order.",
    () async {
      final api = FakeApi()
        ..roleFiles = [
          wire.AgentRole(
            name: 'coordinator',
            agent: wire.AgentKind.claude,
            model: 'opus',
            effort: 'max',
          ),
          wire.AgentRole(name: 'reviewer', agent: wire.AgentKind.codex),
        ];

      final roles = await ServerBackend(api).roles();

      expect(roles, const [
        Role(
          name: 'coordinator',
          agent: AgentKind.claude,
          model: 'opus',
          effort: 'max',
        ),
        Role(name: 'reviewer', agent: AgentKind.codex),
      ]);
    },
  );

  test(
    "Given the server's implementer, whose file leaves out pdf, Workflow, the connectors, and the features plugins and image_generation, "
    'when the app reads it and writes its duplicate, implementer-copy, as Roles and teams does, '
    'then what it sends the server leaves out the same four.',
    () async {
      final api = FakeApi()
        ..roleTemplate = wire.RoleTemplate(
          role: wire.AgentRole(
            name: 'implementer',
            agent: wire.AgentKind.claude,
            place: wire.TemplatePlace.yours,
            path: '/srv/ruddr/roles/implementer.md',
            skillsOff: ['pdf'],
            toolsOff: ['Workflow'],
            connectorsOff: true,
            featuresOff: ['plugins', 'image_generation'],
          ),
          body: 'You implement the task.',
        );
      final backend = ServerBackend(api);

      final file = await backend.roleFile('implementer', TemplatePlace.yours);
      await backend.saveRole(
        file.copyWith(
          role: file.role.copyWith(
            name: 'implementer-copy',
            place: TemplatePlace.yours,
            path: null,
            replaced: false,
          ),
        ),
      );

      final sent = (api.calls.last[1]! as wire.RoleTemplate).role;
      expect(
        [
          sent.name,
          sent.skillsOff,
          sent.toolsOff,
          sent.connectorsOff,
          sent.featuresOff,
        ],
        [
          'implementer-copy',
          ['pdf'],
          ['Workflow'],
          true,
          ['plugins', 'image_generation'],
        ],
      );
    },
  );

  test(
    "Given the server's reviewer, whose file starts its agents fresh on a skills change, "
    'when the app reads it and writes its duplicate, reviewer-copy, as Roles and teams does, '
    'then what it sends the server starts fresh on a skills change.',
    () async {
      final api = FakeApi()
        ..roleTemplate = wire.RoleTemplate(
          role: wire.AgentRole(
            name: 'reviewer',
            agent: wire.AgentKind.codex,
            place: wire.TemplatePlace.yours,
            path: '/srv/ruddr/roles/reviewer.md',
            startsFresh: wire.StartsFresh.onSkillsChange,
          ),
          body: 'You review the change.',
        );
      final backend = ServerBackend(api);

      final file = await backend.roleFile('reviewer', TemplatePlace.yours);
      await backend.saveRole(
        file.copyWith(
          role: file.role.copyWith(
            name: 'reviewer-copy',
            place: TemplatePlace.yours,
            path: null,
            replaced: false,
          ),
        ),
      );

      final sent = (api.calls.last[1]! as wire.RoleTemplate).role;
      expect(
        [sent.name, sent.startsFresh],
        ['reviewer-copy', wire.StartsFresh.onSkillsChange],
      );
    },
  );

  test(
    "Given a newer server's reviewer, whose file starts its agents fresh in a way this app can't read, "
    'when the app reads it and writes it back, '
    'then what it sends says nothing of it, which the server keeps as its file has it.',
    () async {
      final api = FakeApi()
        ..roleTemplate = wire.RoleTemplate(
          role: wire.AgentRole(
            name: 'reviewer',
            agent: wire.AgentKind.codex,
            place: wire.TemplatePlace.yours,
            path: '/srv/ruddr/roles/reviewer.md',
            startsFresh: wire.StartsFresh.unknown,
          ),
          body: 'You review the change.',
        );
      final backend = ServerBackend(api);

      final file = await backend.roleFile('reviewer', TemplatePlace.yours);
      await backend.saveRole(file);

      final sent = (api.calls.last[1]! as wire.RoleTemplate).role;
      expect(sent.startsFresh, isNull);
    },
  );

  test('Given a new chat as its reviewer, '
      'when its agent starts, '
      'then the server starts it in the reviewer\'s role.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.codex,
      folder: '~/code/kestrel',
      task: 'Review the change named below.',
      seed: 'as56',
      role: 'reviewer',
    );

    expect(api.calls, [
      [
        'launch',
        wire.AgentKind.codex,
        '~/code/kestrel',
        'Review the change named below.',
        'as56',
        'reviewer',
      ],
    ]);
  });
}
