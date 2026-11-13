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

  test('Given a new chat as its reviewer, '
      'when its agent starts, '
      'then the server starts it in the reviewer\'s role.', () async {
    final api = FakeApi();

    await ServerBackend(api).launch(
      kind: AgentKind.codex,
      folder: '~/code/herdr',
      task: 'Review the change named below.',
      seed: 'as56',
      role: 'reviewer',
    );

    expect(api.calls, [
      [
        'launch',
        wire.AgentKind.codex,
        '~/code/herdr',
        'Review the change named below.',
        'as56',
        'reviewer',
      ],
    ]);
  });
}
