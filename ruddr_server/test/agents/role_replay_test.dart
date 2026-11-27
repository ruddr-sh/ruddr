import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// A chat in a role launched again (SPEC §19, §8.5): its agent gets the
/// body the chat was launched with as its own instructions, whatever the
/// role's file holds now.
void main() {
  withServerpod('Replaying a chat in a role', (builder, _) {
    /// A service on a new fake core, connected, reading [homes], with the
    /// coordinator's file holding [currentBody].
    Future<({FakeHcCore core, AgentService agents})> start(
      OutsideHomes homes, {
      required String currentBody,
    }) async {
      final roles = await Directory.systemTemp.createTemp('roles.');
      addTearDown(() => roles.delete(recursive: true));
      await File(
        '${roles.path}/coordinator.md',
      ).writeAsString('---\nagent: claude\n---\n$currentBody\n');
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      FakeTerminals(core, outside: homes.sessions);
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) => action(builder.build()),
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
        roles: Roles(directory: roles.path),
      );
      addTearDown(agents.close);
      await agents.start();
      await until(() => agents.gateway.connected);
      return (core: core, agents: agents);
    }

    /// The argv of hc's last `terminal.run`, past the login shell.
    List<String> lastArgv(FakeHcCore core) => [
      for (final part
          in (core.calls
                      .lastWhere((call) => call.$1 == 'terminal.run')
                      .$2['argv']
                  as List)
              .skip(3))
        part as String,
    ];

    group(
      'Given a stuck Claude chat launched as coordinator with "You coordinate this chat." whose role file has since changed,',
      () {
        const session = '19190000-0000-4000-8000-000000000001';
        late FakeHcCore core;
        late AgentService agents;
        late String folder;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('claude-role-replay');
          await homes.claudeSession(session, cwd: folder);
          await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 8),
                avatarSeed: 'role chat',
                sessionId: session,
                role: 'coordinator',
                roleBody: 'You coordinate this chat.',
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 8, 0, 1),
              ),
            ),
          );
          (:core, :agents) = await start(
            homes,
            currentBody: 'You lead this chat now.',
          );
        });

        group('when its session is brought in again,', () {
          late BringInResult result;
          late List<String> argv;

          setUpAll(() async {
            result = await agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            );
            argv = lastArgv(core);
          });

          test('then it is replayed.', () {
            expect(result.outcome, BringInOutcome.replayed);
          });

          test(
            'then Claude gets the body the chat was launched with as its own instructions, ahead of the resume.',
            () {
              expect(argv, [
                'claude',
                '--settings',
                '/srv/ruddr/hooks/claude-settings.json',
                '--plugin-dir',
                '/srv/ruddr/hooks/plugin',
                '--plugin-dir',
                '/srv/ruddr/hooks/quiet',
                '--append-system-prompt',
                'You coordinate this chat.',
                '--resume',
                session,
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a stuck Codex chat launched as coordinator with "You coordinate this chat." whose role file has since changed,',
      () {
        const thread = '19190000-0000-4000-8000-000000000002';
        late FakeHcCore core;
        late AgentService agents;
        late String folder;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('codex-role-replay');
          await homes.codexRollout(thread, cwd: folder);
          await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.codex,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 8),
                avatarSeed: 'role chat',
                sessionId: thread,
                role: 'coordinator',
                roleBody: 'You coordinate this chat.',
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 8, 0, 1),
              ),
            ),
          );
          (:core, :agents) = await start(
            homes,
            currentBody: 'You lead this chat now.',
          );
        });

        group('when its thread is brought in again,', () {
          late BringInResult result;
          late List<String> argv;

          setUpAll(() async {
            result = await agents.bringIn(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: thread,
              ),
            );
            argv = lastArgv(core);
          });

          test('then it is replayed.', () {
            expect(result.outcome, BringInOutcome.replayed);
          });

          test(
            'then Codex gets the body the chat was launched with as its developer instructions, ahead of the resume.',
            () {
              expect(argv, [
                'codex',
                '--no-daemon',
                '-c',
                'check_for_update_on_startup=false',
                '-c',
                'developer_instructions="You coordinate this chat."',
                '-C',
                folder,
                'resume',
                thread,
              ]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
