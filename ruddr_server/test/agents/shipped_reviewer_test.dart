import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// The reviewer role Ruddr ships names no model and no effort, so its
/// agent takes your Codex defaults (platform.md, *Neutral defaults ship*;
/// L275), and a project's own reviewer, which names its model, keeps it.
void main() {
  /// The reviewer role as the checkout ships it, in `roles/`.
  final shipped = File('roles/reviewer.md').readAsStringSync();

  /// A roles folder holding [roles], each file by its name, as your
  /// Ruddr's `roles/` holds them.
  Future<String> rolesFolder(Map<String, String> roles) async {
    final folder = await Directory.systemTemp.createTemp('roles.');
    addTearDown(() => folder.delete(recursive: true));
    for (final MapEntry(key: path, value: text) in roles.entries) {
      final file = File('${folder.path}/$path');
      await file.parent.create(recursive: true);
      await file.writeAsString(text);
    }
    return folder.path;
  }

  withServerpod('The shipped reviewer', (sessionBuilder, _) {
    group('Given your roles holding the reviewer Ruddr ships,', () {
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;

      setUpAll(() async {
        final roles = await rolesFolder({'reviewer.md': shipped});
        final homes = await OutsideHomes.create();
        core = await FakeHcCore.start();
        addTearDown(core.stop);
        terminals = FakeTerminals(core, outside: homes.sessions);
        agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
            minBackoff: const Duration(milliseconds: 10),
            maxBackoff: const Duration(milliseconds: 40),
          ),
          hooksDirectory: '/srv/ruddr/hooks',
          withSession: <T>(action) => action(sessionBuilder.build()),
          outside: OutsideSessions(
            homes: {
              AgentKind.claude: homes.claude,
              AgentKind.codex: homes.codex,
            },
          ),
          roles: Roles(directory: roles),
        );
        await agents.start();
        addTearDown(agents.close);
        await until(() => agents.gateway.connected);
      });

      group(
        'when a Codex chat starts as reviewer and its agent comes up idle,',
        () {
          late List<String> argv;

          setUpAll(() async {
            final cwd = await Directory.systemTemp.createTemp('work.');
            addTearDown(() => cwd.delete(recursive: true));
            final agent = await agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: cwd.path,
                role: 'reviewer',
                task: 'Review U1',
              ),
            );
            argv = [
              for (final part
                  in core.calls
                          .lastWhere((call) => call.$1 == 'terminal.run')
                          .$2['argv']
                      as List)
                part as String,
            ];
            await until(() => agents.agents.containsKey(agent.id));
            terminals.status(agent.id, 'idle');
          });

          test(
            'then Codex runs with no model and no effort named, so it takes your defaults.',
            () {
              final choices = LaunchRecipe.choicesIn(AgentKind.codex, argv);

              expect((choices.model, choices.effort), (null, null));
            },
          );

          test(
            'then its instructions send its findings from a file, as Codex\'s rule runs a send, and hold no here-document (S609).',
            () {
              final instructions = argv.singleWhere(
                (part) => part.startsWith('developer_instructions='),
              );

              expect(
                instructions,
                allOf(
                  contains('ruddr agent send coordinator --file <file>'),
                  isNot(contains('<<')),
                ),
              );
            },
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);

  test(
    "Given your roles holding the reviewer Ruddr ships, and a project whose repository has its own reviewer on gpt-6.2-astra at xhigh, "
    'when the reviewer is read for the project, '
    'then it is the project\'s, with its model and its effort.',
    () async {
      final root = await rolesFolder({
        'yours/reviewer.md': shipped,
        'project/.agents/roles/reviewer.md':
            '---\nagent: codex\nmodel: gpt-6.2-astra\neffort: xhigh\n---\n'
            'You review here.\n',
      });

      final read = await Roles(
        directory: '$root/yours',
      ).read('reviewer', project: '$root/project');

      expect(
        [read.role.model, read.role.effort],
        ['gpt-6.2-astra', 'xhigh'],
      );
    },
  );
}
