import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A role's file says what its agents leave out (S121, SPEC §8.1, §19):
/// an agent's Claude launch in it, a member's or not, passes the hooks'
/// settings whole with the role's skills off and tools denied, as one JSON
/// in the file's place, and leaves the connectors out of its environment.
/// A Codex launch in it turns its skills and apps off on its command line,
/// and denies no tool (S124). A Grok launch removes its tools and turns its
/// grok.com connectors off, and an Antigravity launch denies its tools in
/// its session's settings, after your own; neither leaves out a skill
/// (S386). A role without the keys and a chat in no role leave out
/// nothing.
void main() {
  withServerpod('A role\'s left out', (sessionBuilder, _) {
    group(
      'Given a server with its own hooks, an implementer role on Claude leaving out dataviz, pdf, Workflow and the connectors, a writer on Claude leaving out nothing, and a reviewer on Codex leaving out what the implementer does,',
      () {
        final hooks = '${Directory.current.path}/hooks';
        late ChatWorld world;
        late Map<String, Object?> hooksSettings;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => folder.delete(recursive: true));
          const leaves =
              'skills-off: dataviz, pdf\n'
              'tools-off: Workflow\n'
              'connectors: off\n';
          await File(
            '${folder.path}/implementer.md',
          ).writeAsString('---\nagent: claude\n$leaves---\nYou implement.\n');
          await File(
            '${folder.path}/writer.md',
          ).writeAsString('---\nagent: claude\n---\nYou write.\n');
          await File(
            '${folder.path}/reviewer.md',
          ).writeAsString('---\nagent: codex\n$leaves---\nYou review.\n');
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: hooks,
            roles: Roles(directory: folder.path),
          );
          hooksSettings =
              (jsonDecode(
                        await File(
                          '$hooks/claude-settings.json',
                        ).readAsString(),
                      )
                      as Map)
                  .cast<String, Object?>();
        });

        group('when a coordinator in no role starts an implementer,', () {
          late Map<String, Object?> implementer;
          late Map<String, Object?> coordinators;

          setUpAll(() async {
            final coordinator = await coordinatorIn(world);
            final started = await startIn(world, coordinator, 'implementer');
            implementer = runOf(world.core, started.chatId);
            coordinators = runOf(world.core, coordinator.chatId);
          });

          test(
            'then the implementer\'s Claude gets the hooks\' settings whole, with dataviz and pdf off and Workflow denied.',
            () {
              final argv = (implementer['argv']! as List).cast<String>();

              expect(jsonDecode(argv[argv.indexOf('--settings') + 1]), {
                ...hooksSettings,
                'permissions': {
                  ...(hooksSettings['permissions']! as Map),
                  'deny': ['Workflow'],
                },
                'skillOverrides': {'dataviz': 'off', 'pdf': 'off'},
              });
            },
          );

          test(
            'then the implementer\'s environment leaves out the claude.ai connectors.',
            () {
              expect(
                (implementer['env']! as Map)['ENABLE_CLAUDEAI_MCP_SERVERS'],
                'false',
              );
            },
          );

          test(
            'then the coordinator\'s Claude loaded the hooks\' file, with the connectors in.',
            () {
              final argv = (coordinators['argv']! as List).cast<String>();

              expect(
                [
                  argv[argv.indexOf('--settings') + 1],
                  (coordinators['env']! as Map).containsKey(
                    'ENABLE_CLAUDEAI_MCP_SERVERS',
                  ),
                ],
                ['$hooks/claude-settings.json', false],
              );
            },
          );
        });

        test(
          'when you start a chat in the implementer role, '
          'then its Claude gets the hooks\' settings with dataviz and pdf off and Workflow denied, and the connectors out.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(world, 'implementer')).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            final settings =
                jsonDecode(argv[argv.indexOf('--settings') + 1]) as Map;
            expect(
              [
                settings['skillOverrides'],
                (settings['permissions'] as Map)['deny'],
                (run['env']! as Map)['ENABLE_CLAUDEAI_MCP_SERVERS'],
              ],
              [
                {'dataviz': 'off', 'pdf': 'off'},
                ['Workflow'],
                'false',
              ],
            );
          },
        );

        test(
          'when you start a chat in the writer role, '
          'then its Claude loads the hooks\' file, with the connectors in.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(world, 'writer')).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            expect(
              [
                argv[argv.indexOf('--settings') + 1],
                (run['env']! as Map).containsKey('ENABLE_CLAUDEAI_MCP_SERVERS'),
              ],
              ['$hooks/claude-settings.json', false],
            );
          },
        );

        test(
          'when you start a chat in the reviewer role on Codex, '
          'then its launch passes no settings, turns dataviz and pdf off in its skills config and its apps off, and denies no tool.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(
                world,
                'reviewer',
                kind: AgentKind.codex,
              )).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            expect(
              [
                argv.contains('--settings'),
                [
                  for (final arg in argv)
                    if (arg.startsWith('skills.') ||
                        arg.startsWith('features.') ||
                        arg.contains('Workflow'))
                      arg,
                ],
                (run['env']! as Map).containsKey('ENABLE_CLAUDEAI_MCP_SERVERS'),
              ],
              [
                false,
                [
                  'skills.config=[{name="dataviz",enabled=false},'
                      '{name="pdf",enabled=false}]',
                  'features.apps=false',
                ],
                false,
              ],
            );
          },
        );
      },
    );

    group(
      'Given a server whose hooks\' folder holds no settings yet, and a reviewer role on Codex leaving out dataviz,',
      () {
        late ChatWorld world;

        setUpAll(() async {
          final hooks = await Directory.systemTemp.createTemp('hooks.');
          addTearDown(() => hooks.delete(recursive: true));
          final folder = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => folder.delete(recursive: true));
          await File('${folder.path}/reviewer.md').writeAsString(
            '---\nagent: codex\nskills-off: dataviz\n---\nYou review.\n',
          );
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: hooks.path,
            roles: Roles(directory: folder.path),
          );
        });

        test(
          'when you start a chat in the reviewer role on Codex, '
          'then its launch turns dataviz off all the same, as Codex reads no hooks\' settings.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(
                world,
                'reviewer',
                kind: AgentKind.codex,
              )).chatId,
            );

            expect(
              (run['argv']! as List).cast<String>(),
              contains('skills.config=[{name="dataviz",enabled=false}]'),
            );
          },
        );
      },
    );

    group(
      'Given a server whose Antigravity home holds your settings, allowing command(git status), a builder role on Grok leaving out dataviz, run_terminal_cmd, web_search and the connectors, and a scout role on Antigravity leaving out dataviz, mcp(github/*) and the connectors (S386),',
      () {
        late ChatWorld world;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => folder.delete(recursive: true));
          final home = await Directory.systemTemp.createTemp('agy-home.');
          addTearDown(() => home.delete(recursive: true));
          await File('${home.path}/settings.json').writeAsString(
            jsonEncode({
              'permissions': {
                'allow': ['command(git status)'],
              },
            }),
          );
          await File('${folder.path}/builder.md').writeAsString(
            '---\nagent: grok\nskills-off: dataviz\n'
            'tools-off: run_terminal_cmd, web_search\nconnectors: off\n'
            '---\nYou build.\n',
          );
          await File('${folder.path}/scout.md').writeAsString(
            '---\nagent: antigravity\nskills-off: dataviz\n'
            'tools-off: mcp(github/*)\nconnectors: off\n'
            '---\nYou scout.\n',
          );
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: '${Directory.current.path}/hooks',
            roles: Roles(directory: folder.path),
            homes: {AgentKind.antigravity: home.path},
          );
        });

        test(
          'when you start a chat in the builder role on Grok, '
          'then its launch removes run_terminal_cmd and web_search, and turns its managed MCPs and their gateway\'s tools off.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(
                world,
                'builder',
                kind: AgentKind.grok,
              )).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            final env = run['env']! as Map;
            expect(
              [
                argv[argv.indexOf('--disallowed-tools') + 1],
                env['GROK_MANAGED_MCPS_ENABLED'],
                env['GROK_MANAGED_MCP_GATEWAY_TOOLS_ENABLED'],
              ],
              ['run_terminal_cmd,web_search', 'false', 'false'],
            );
          },
        );

        test(
          'when you start a chat in the scout role on Antigravity, '
          'then its session\'s settings keep your allow rule and deny mcp(github/*).',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(
                world,
                'scout',
                kind: AgentKind.antigravity,
              )).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            expect(
              (jsonDecode(argv[argv.indexOf('--settings') + 1])
                  as Map)['permissions'],
              {
                'allow': ['command(git status)'],
                'deny': ['mcp(github/*)'],
              },
            );
          },
        );
      },
    );

    group(
      'Given a server whose Antigravity home holds no settings of yours, and a scout role on Antigravity leaving out mcp(github/*) (S386),',
      () {
        late ChatWorld world;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => folder.delete(recursive: true));
          final home = await Directory.systemTemp.createTemp('agy-home.');
          addTearDown(() => home.delete(recursive: true));
          await File('${folder.path}/scout.md').writeAsString(
            '---\nagent: antigravity\ntools-off: mcp(github/*)\n'
            '---\nYou scout.\n',
          );
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: '${Directory.current.path}/hooks',
            roles: Roles(directory: folder.path),
            homes: {AgentKind.antigravity: home.path},
          );
        });

        test(
          'when you start a chat in the scout role on Antigravity, '
          'then its session\'s settings deny mcp(github/*) alone.',
          () async {
            final run = runOf(
              world.core,
              (await _launchIn(
                world,
                'scout',
                kind: AgentKind.antigravity,
              )).chatId,
            );

            final argv = (run['argv']! as List).cast<String>();
            expect(
              (jsonDecode(argv[argv.indexOf('--settings') + 1])
                  as Map)['permissions'],
              {
                'deny': ['mcp(github/*)'],
              },
            );
          },
        );
      },
    );

    group(
      'Given a server whose Antigravity home holds settings of yours that aren\'t JSON, cut short after "write_file(notes-held-back.md)", and a scout role on Antigravity leaving out mcp(github/*) (S386),',
      () {
        late ChatWorld world;
        late String settings;
        late List<String> logged;

        setUpAll(() async {
          final folder = await Directory.systemTemp.createTemp('roles.');
          addTearDown(() => folder.delete(recursive: true));
          final home = await Directory.systemTemp.createTemp('agy-home.');
          addTearDown(() => home.delete(recursive: true));
          settings = '${home.path}/settings.json';
          await File(
            settings,
          ).writeAsString(
            '{"permissions": {"deny": ["write_file(notes-held-back.md)"',
          );
          await File('${folder.path}/scout.md').writeAsString(
            '---\nagent: antigravity\ntools-off: mcp(github/*)\n'
            '---\nYou scout.\n',
          );
          logged = [];
          world = await ChatWorld.start(
            sessionBuilder,
            hooksDirectory: '${Directory.current.path}/hooks',
            roles: Roles(directory: folder.path),
            homes: {AgentKind.antigravity: home.path},
            log: logged.add,
          );
        });

        test(
          'when you start a chat in the scout role on Antigravity, '
          'then the server\'s log names your settings\' file and that it isn\'t JSON, never what it holds.',
          () async {
            await _launchIn(world, 'scout', kind: AgentKind.antigravity);

            expect(
              [
                for (final line in logged)
                  if (line.contains(settings) ||
                      line.contains('notes-held-back'))
                    line,
              ],
              [
                allOf(
                  startsWith('could not read $settings'),
                  contains('it isn\'t JSON'),
                  isNot(contains('notes-held-back')),
                ),
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// Starts a chat of yours in [role], on [kind], in a folder of its own,
/// and waits for it in the fleet.
Future<AgentView> _launchIn(
  ChatWorld world,
  String role, {
  AgentKind kind = AgentKind.claude,
}) async {
  final folder = await Directory.systemTemp.createTemp('work.');
  addTearDown(() => folder.delete(recursive: true));
  final agent = await world.agents.launch(
    LaunchRequest(kind: kind, cwd: folder.path, role: role),
  );
  await until(() => world.agents.agents.containsKey(agent.id));
  return agent;
}
