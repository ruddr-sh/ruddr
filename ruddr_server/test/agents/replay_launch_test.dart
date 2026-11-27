import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// A chat launched again comes back as its launch ran (SPEC §8.5): with
/// the model, effort and permission mode its chat kept, whatever the
/// repeat names.
void main() {
  withServerpod('Replaying a chat as it ran', (builder, _) {
    group(
      'Given a stuck Claude chat launched with --model opus --effort max --permission-mode plan,',
      () {
        const session = '39390000-0000-4000-8000-000000000001';
        late FakeHcCore core;
        late AgentService agents;
        late String folder;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('claude-kept-replay');
          await homes.claudeSession(session, cwd: folder);
          await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 9),
                avatarSeed: 'kept chat',
                sessionId: session,
                model: 'opus',
                effort: 'max',
                permissionMode: 'plan',
                launchKept: true,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 9, 0, 1),
              ),
            ),
          );
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(builder.build()),
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
          );
          addTearDown(agents.close);
          await agents.start();
          await until(() => agents.gateway.connected);
        });

        group('when its session is brought in again naming --model haiku,', () {
          late BringInResult result;
          late List<String> argv;

          setUpAll(() async {
            result = await agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
                model: 'haiku',
              ),
            );
            argv = [
              for (final part
                  in (core.calls
                              .lastWhere((call) => call.$1 == 'terminal.run')
                              .$2['argv']
                          as List)
                      .skip(3))
                part as String,
            ];
          });

          test('then it is replayed.', () {
            expect(result.outcome, BringInOutcome.replayed);
          });

          test(
            'then Claude runs again with --model opus --effort max --permission-mode plan.',
            () {
              expect(argv, [
                'claude',
                '--settings',
                '/srv/ruddr/hooks/claude-settings.json',
                '--plugin-dir',
                '/srv/ruddr/hooks/plugin',
                '--plugin-dir',
                '/srv/ruddr/hooks/quiet',
                '--model',
                'opus',
                '--effort',
                'max',
                '--permission-mode',
                'plan',
                '--resume',
                session,
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
