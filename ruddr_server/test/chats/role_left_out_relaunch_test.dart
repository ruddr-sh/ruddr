import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/text_way.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../roles/support/held_role_read.dart';
import '../team/support/team_support.dart' show runOf;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// The fresh launches so far, which name each one's own session, as one
/// session runs in one chat alone (§8.5).
var _runs = 0;

/// Agents follow their role's file (S121, S124, SPEC §8.6): a change to
/// what it leaves out, its `skills-off` or `connectors`, Claude's, Grok's
/// and Antigravity's `tools-off` (S386) or Codex's `features-off`,
/// relaunches who runs in it with their next work (S782), on their own
/// session with their model and effort: known at its turn's end for one
/// working when it changed, at once for one already idle when Roles and
/// teams writes the role, and at the server's look, each minute, for a hand
/// edit while it rests. A change to its body alone waits for their next
/// launch, as before, and a Codex session keeps the skills it was taught,
/// a change to which it's given with that work (S45).
///
/// The looks come as each test tells them.
void main() {
  withServerpod(
    'A role\'s left out reaches its running agents',
    (builder, _) {
      final hooks = '${Directory.current.path}/hooks';

      group(
        'Given a working chat on Claude in the implementer role, which leaves out dataviz, launched by a server with its own hooks whose looks at its chats in a role never come, reporting session "s121-busy",',
        () {
          late PauseWorld world;
          late String role;
          late AgentView old;

          setUpAll(() async {
            role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: File(role).parent.path),
              relaunching: true,
            );
            old = await claudeIn(
              world,
              session: 's121-busy',
              role: 'implementer',
              state: 'working',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out pdf too, its turn ends, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                await File(role).writeAsString(
                  _text(skillsOff: 'dataviz, pdf', body: 'You implement.'),
                );
                await world.status(old.id, 'done');
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then its agent comes back on its session, with dataviz and pdf off.',
                () {
                  expect(
                    [
                      resumed.sublist(resumed.length - 2),
                      (jsonDecode(resumed[resumed.indexOf('--settings') + 1])
                          as Map)['skillOverrides'],
                    ],
                    [
                      ['--resume', 's121-busy'],
                      {'dataviz': 'off', 'pdf': 'off'},
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on claude-haiku-5-5 at low effort in the implementer role, which leaves out dataviz, launched by a server with its own hooks whose looks at its chats in a role come as told, reporting session "s121-lean",',
        () {
          late PauseWorld world;
          late String role;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: File(role).parent.path),
              relaunching: true,
              roleLooks: looks.stream,
            );
            old = await claudeIn(
              world,
              session: 's121-lean',
              model: 'claude-haiku-5-5',
              effort: 'low',
              role: 'implementer',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out pdf too, a look comes, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                await File(role).writeAsString(
                  _text(skillsOff: 'dataviz, pdf', body: 'You implement.'),
                );
                looks.add(null);
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then its agent comes back on its session, on claude-haiku-5-5 at low effort.',
                () {
                  expect(
                    resumed,
                    containsAllInOrder([
                      '--model',
                      'claude-haiku-5-5',
                      '--effort',
                      'low',
                      '--resume',
                      's121-lean',
                    ]),
                  );
                },
              );

              test('then it comes back with dataviz and pdf off.', () {
                final settings =
                    jsonDecode(resumed[resumed.indexOf('--settings') + 1])
                        as Map;

                expect(settings['skillOverrides'], {
                  'dataviz': 'off',
                  'pdf': 'off',
                });
              });
            },
          );
        },
      );

      group(
        'Given an idle chat on Grok in the builder role, which leaves out nothing, launched by a server with its own hooks whose looks at its chats in a role come as told, reporting session c0ffee00-0000-4000-8000-000000000386 (S386),',
        () {
          late PauseWorld world;
          late File role;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            final folder = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => folder.delete(recursive: true));
            role = File('${folder.path}/builder.md');
            await role.writeAsString('---\nagent: grok\n---\nYou build.\n');
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: folder.path),
              relaunching: true,
              roleLooks: looks.stream,
            );
            old = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000386',
              role: 'builder',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out run_terminal_cmd, a look comes, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                await role.writeAsString(
                  '---\nagent: grok\ntools-off: run_terminal_cmd\n'
                  '---\nYou build.\n',
                );
                looks.add(null);
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then its agent comes back on its session, run_terminal_cmd removed.',
                () {
                  expect(resumed.sublist(resumed.indexOf('grok')), [
                    'grok',
                    '--disallowed-tools',
                    'run_terminal_cmd',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000386',
                    '--trust',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Grok in the builder role, which leaves out nothing, launched by a server with its own hooks whose looks at its chats in a role come as told, reporting session c0ffee00-0000-4000-8000-000000000387 (S386),',
        () {
          late PauseWorld world;
          late File role;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            final folder = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => folder.delete(recursive: true));
            role = File('${folder.path}/builder.md');
            await role.writeAsString('---\nagent: grok\n---\nYou build.\n');
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: folder.path),
              relaunching: true,
              roleLooks: looks.stream,
            );
            old = await grokIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000387',
              role: 'builder',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to turn its connectors off, and nothing else, a look comes, and you send it "Go on.",',
            () {
              late List<String> resumed;
              late Map<Object?, Object?> env;

              setUpAll(() async {
                await role.writeAsString(
                  '---\nagent: grok\nconnectors: off\n---\nYou build.\n',
                );
                looks.add(null);
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                final run = runOf(world.core, old.chatId);
                resumed = (run['argv']! as List).cast<String>();
                env = run['env']! as Map;
              });

              test(
                'then its agent comes back on its session, removing no tool.',
                () {
                  expect(resumed.sublist(resumed.indexOf('grok')), [
                    'grok',
                    '--resume',
                    'c0ffee00-0000-4000-8000-000000000387',
                    '--trust',
                  ]);
                },
              );

              test(
                'then it comes back with its managed MCPs and their gateway\'s tools off.',
                () {
                  expect(
                    [
                      env['GROK_MANAGED_MCPS_ENABLED'],
                      env['GROK_MANAGED_MCP_GATEWAY_TOOLS_ENABLED'],
                    ],
                    ['false', 'false'],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Antigravity in the scout role, which leaves out nothing, your settings in its home allowing command(git status), launched by a server with its own hooks whose looks at its chats in a role come as told, reporting conversation c0ffee00-0000-4000-8000-000000000388 (S386),',
        () {
          late PauseWorld world;
          late File role;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            final folder = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => folder.delete(recursive: true));
            role = File('${folder.path}/scout.md');
            await role.writeAsString(
              '---\nagent: antigravity\n---\nYou scout.\n',
            );
            final home = await Directory.systemTemp.createTemp('agy-home.');
            addTearDown(() => home.delete(recursive: true));
            await File('${home.path}/settings.json').writeAsString(
              jsonEncode({
                'permissions': {
                  'allow': ['command(git status)'],
                },
              }),
            );
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: folder.path),
              relaunching: true,
              roleLooks: looks.stream,
              homes: {AgentKind.antigravity: home.path},
            );
            old = await antigravityIn(
              world,
              session: 'c0ffee00-0000-4000-8000-000000000388',
              model: 'gemini-4-hydrogen',
              effort: 'low',
              role: 'scout',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out mcp(github/*), a look comes, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                await role.writeAsString(
                  '---\nagent: antigravity\ntools-off: mcp(github/*)\n'
                  '---\nYou scout.\n',
                );
                looks.add(null);
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then its agent comes back on its conversation.',
                () {
                  expect(
                    resumed[resumed.indexOf('--conversation') + 1],
                    'c0ffee00-0000-4000-8000-000000000388',
                  );
                },
              );

              test(
                'then its session\'s settings keep your allow rule and deny mcp(github/*).',
                () {
                  final settings =
                      jsonDecode(resumed[resumed.indexOf('--settings') + 1])
                          as Map;

                  expect(settings['permissions'], {
                    'allow': ['command(git status)'],
                    'deny': ['mcp(github/*)'],
                  });
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Claude in your implementer role, which leaves out dataviz, launched by a server with its own hooks whose looks at its chats in a role come as told, reporting session "s121-saved",',
        () {
          late PauseWorld world;
          late String role;
          late Roles roles;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            roles = Roles(directory: File(role).parent.path);
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: roles,
              relaunching: true,
              roleLooks: looks.stream,
            );
            old = await claudeIn(
              world,
              session: 's121-saved',
              role: 'implementer',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out pdf too, Roles and teams then saves the role as it is, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                await File(role).writeAsString(
                  _text(skillsOff: 'dataviz, pdf', body: 'You implement.'),
                );
                await roles.write(
                  RoleTemplate(
                    role: AgentRole(
                      name: 'implementer',
                      agent: AgentKind.claude,
                      place: TemplatePlace.yours,
                      skillsOff: ['dataviz', 'pdf'],
                    ),
                    body: 'You implement.',
                  ),
                );
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then its agent comes back on its session, with dataviz and pdf off.',
                () {
                  expect(
                    [
                      resumed.sublist(resumed.length - 2),
                      (jsonDecode(resumed[resumed.indexOf('--settings') + 1])
                          as Map)['skillOverrides'],
                    ],
                    [
                      ['--resume', 's121-saved'],
                      {'dataviz': 'off', 'pdf': 'off'},
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Claude in the implementer role, which leaves out dataviz, launched by a server with its own hooks whose looks at its chats in a role come as told, reporting session "s474-kept", a look at it held once it read its role\'s file, and that file then edited by hand to leave out pdf too,',
        () {
          late PauseWorld world;
          late StreamController<Object?> looks;
          late AgentView old;
          late HeldRoleRead read;

          setUpAll(() async {
            final role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            read = HeldRoleRead();
            addTearDown(read.release);
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await read.run(
              () => PauseWorld.start(
                builder,
                hooksDirectory: hooks,
                roles: Roles(directory: File(role).parent.path),
                relaunching: true,
                roleLooks: looks.stream,
              ),
            );
            old = await claudeIn(
              world,
              session: 's474-kept',
              role: 'implementer',
              state: 'done',
            );
            read.arm(role);
            looks.add(null);
            await until(() => read.reached, what: 'a look at its role\'s file');
            await File(role).writeAsString(
              _text(skillsOff: 'dataviz, pdf', body: 'You implement.'),
            );
          });

          group(
            'when a look comes while it is held, the held look then goes, and you send it "Go on.",',
            () {
              late List<String> resumed;

              setUpAll(() async {
                looks.add(null);
                await pumpEventQueue();
                read.release();
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                  what: 'its agent back, its chat at the new terminal',
                );
                resumed = world.runsOf(old.chatId).last;
              });

              test(
                'then the look that came meanwhile has its agent come back on its session, with dataviz and pdf off (S474).',
                () {
                  expect(
                    [
                      resumed.sublist(resumed.length - 2),
                      (jsonDecode(resumed[resumed.indexOf('--settings') + 1])
                          as Map)['skillOverrides'],
                    ],
                    [
                      ['--resume', 's474-kept'],
                      {'dataviz': 'off', 'pdf': 'off'},
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude in the implementer role, which leaves out dataviz, launched by a server with its own hooks, its turn ended,',
        () {
          late PauseWorld world;
          late String role;
          late AgentView agent;

          setUp(() async {
            role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: File(role).parent.path),
            );
            agent = await claudeIn(
              world,
              session: 's121-body-${++_runs}',
              role: 'implementer',
              state: 'done',
            );
          });

          test(
            'when its role\'s body alone changes, '
            'then its agent isn\'t owed a relaunch.',
            () async {
              await File(role).writeAsString(
                _text(skillsOff: 'dataviz', body: 'You implement it well.'),
              );

              expect(await world.agents.leftOutChanged(agent.chatId), isFalse);
            },
          );

          test(
            'when its role\'s file comes to leave out the connectors too, '
            'then its agent is owed a relaunch.',
            () async {
              await File(role).writeAsString(
                _text(
                  skillsOff: 'dataviz',
                  connectors: true,
                  body: 'You implement.',
                ),
              );

              expect(await world.agents.leftOutChanged(agent.chatId), isTrue);
            },
          );
        },
      );

      group(
        'Given a chat on Claude in the implementer role, which leaves out dataviz, launched by a server whose hooks\' folder holds no settings yet, its turn ended,',
        () {
          late String folder;
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            final made = await Directory.systemTemp.createTemp('hooks.');
            addTearDown(() => made.delete(recursive: true));
            folder = made.path;
            final role = await _roleFile(
              skillsOff: 'dataviz',
              body: 'You implement.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: folder,
              roles: Roles(directory: File(role).parent.path),
            );
            agent = await claudeIn(
              world,
              session: 's121-unread-${++_runs}',
              role: 'implementer',
              state: 'done',
            );
          });

          test(
            'when the server looks at it, '
            'then its agent isn\'t owed a relaunch, which wouldn\'t mend it.',
            () async {
              expect(await world.agents.leftOutChanged(agent.chatId), isFalse);
            },
          );

          test(
            'when the hooks\' settings come, '
            'then its agent is owed a relaunch, to leave out dataviz at last.',
            () async {
              await File(
                '$hooks/claude-settings.json',
              ).copy('$folder/claude-settings.json');

              expect(await world.agents.leftOutChanged(agent.chatId), isTrue);
            },
          );
        },
      );

      group(
        'Given a chat on Claude in a writer role that leaves out nothing, as every chat launched before S121, its turn ended,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            final folder = await Directory.systemTemp.createTemp('roles.');
            addTearDown(() => folder.delete(recursive: true));
            await File(
              '${folder.path}/writer.md',
            ).writeAsString('---\nagent: claude\n---\nYou write.\n');
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: folder.path),
            );
            agent = await claudeIn(
              world,
              session: 's121-writer',
              role: 'writer',
              state: 'done',
            );
          });

          test(
            'when the server looks at it, '
            'then its agent isn\'t owed a relaunch.',
            () async {
              expect(await world.agents.leftOutChanged(agent.chatId), isFalse);
            },
          );
        },
      );

      group(
        'Given an idle chat on Codex in the reviewer role, which leaves out the feature plugins, its session taught the server\'s skills, launched by a server whose looks at its chats in a role come as told, reporting thread "s124-lean",',
        () {
          late PauseWorld world;
          late String role;
          late StreamController<Object?> looks;
          late AgentView old;

          setUpAll(() async {
            role = await _codexRoleFile(
              featuresOff: 'plugins',
              body: 'You review.',
            );
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: File(role).parent.path),
              relaunching: true,
              roleLooks: looks.stream,
            );
            world.agents.taughtSkills = _skills;
            old = await codexIn(
              world,
              session: 's124-lean',
              role: 'reviewer',
              state: 'done',
            );
          });

          group(
            'when its role\'s file is edited by hand to leave out image_generation too, a look comes, you send it "Go on.", and its agent is back and ready,',
            () {
              late List<String> resumed;
              late String? skillsHash;
              late AgentView back;

              setUpAll(() async {
                await File(role).writeAsString(
                  _codexText(
                    featuresOff: 'plugins, image_generation',
                    body: 'You review.',
                  ),
                );
                looks.add(null);
                await workFor(world, old);
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      world.stateOf(old.chatId).hcAddress ==
                          world.resumedAgentOf(old)!.id,
                );
                resumed = world.runsOf(old.chatId).last;
                // As it came back, before anything could be typed into it.
                skillsHash = world.chatOf(old.chatId).skillsHash;
                back = await world.readyResumed(old);
                // A round trip after readiness: anything typed at once is in.
                await world.agents.gateway.get(back.id);
              });

              test(
                'then its agent comes back on its thread in its folder, with plugins and image_generation off.',
                () {
                  expect(resumed.sublist(resumed.length - 8), [
                    '-c',
                    'features.plugins=false',
                    '-c',
                    'features.image_generation=false',
                    '-C',
                    world.chatOf(old.chatId).cwd,
                    'resume',
                    's124-lean',
                  ]);
                },
              );

              test(
                'then its chat comes back keeping the hash of the skills its session holds.',
                () {
                  expect(
                    skillsHash,
                    TaughtSkills.hashOf(
                      _skills.textFor(quiet: true, way: TextWay.file),
                    ),
                  );
                },
              );

              test('then the skills aren\'t typed into it again.', () {
                expect(
                  [
                    for (final text in world.typedInto(back.id))
                      if (text.contains('<ruddr-skills>')) text,
                  ],
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given a chat on Codex in the reviewer role, which leaves out the feature plugins, its session taught the server\'s skills, launched by a server with its own hooks, its turn ended,',
        () {
          late PauseWorld world;
          late String role;
          late AgentView agent;

          setUp(() async {
            role = await _codexRoleFile(
              featuresOff: 'plugins',
              body: 'You review.',
            );
            world = await PauseWorld.start(
              builder,
              hooksDirectory: hooks,
              roles: Roles(directory: File(role).parent.path),
            );
            world.agents.taughtSkills = _skills;
            agent = await codexIn(
              world,
              session: 's124-keys-${++_runs}',
              role: 'reviewer',
              state: 'done',
            );
          });

          test(
            'when its role\'s file comes to leave out image_generation too, '
            'then its agent is owed a relaunch.',
            () async {
              await File(role).writeAsString(
                _codexText(
                  featuresOff: 'plugins, image_generation',
                  body: 'You review.',
                ),
              );

              expect(await world.agents.leftOutChanged(agent.chatId), isTrue);
            },
          );

          test(
            'when its role\'s file comes to deny Workflow too, '
            'then its agent isn\'t owed a relaunch, as Codex takes no tools.',
            () async {
              await File(role).writeAsString(
                _codexText(
                  featuresOff: 'plugins',
                  toolsOff: 'Workflow',
                  body: 'You review.',
                ),
              );

              expect(await world.agents.leftOutChanged(agent.chatId), isFalse);
            },
          );

          test(
            'when the server\'s skills change, '
            'then its agent isn\'t owed a relaunch, as they go in with its next work.',
            () async {
              world.agents.taughtSkills = const TaughtSkills(
                ruddr: '## ruddr: Run your team through Ruddr.\n\nUse it.',
                quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
              );

              expect(await world.agents.leftOutChanged(agent.chatId), isFalse);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The skills of a test's server: the ruddr skill's section and the quiet
/// skill's.
const _skills = TaughtSkills(
  ruddr: '## ruddr: Run your team through Ruddr.\n\nUse `ruddr agent ls`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// A reviewer role's file on Codex, in a roles folder of its own, as
/// [_codexText] writes it; returns its path.
Future<String> _codexRoleFile({
  required String featuresOff,
  required String body,
}) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  final path = '${folder.path}/reviewer.md';
  await File(
    path,
  ).writeAsString(_codexText(featuresOff: featuresOff, body: body));
  return path;
}

/// A reviewer role on Codex leaving out the features [featuresOff], and
/// with [toolsOff] denying those tools, its instructions [body].
String _codexText({
  required String featuresOff,
  String? toolsOff,
  required String body,
}) =>
    '---\nagent: codex\nfeatures-off: $featuresOff\n'
    '${toolsOff == null ? '' : 'tools-off: $toolsOff\n'}---\n$body\n';

/// An implementer role's file, in a roles folder of its own, as [_text]
/// writes it; returns its path.
Future<String> _roleFile({
  required String skillsOff,
  required String body,
}) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  final path = '${folder.path}/implementer.md';
  await File(path).writeAsString(_text(skillsOff: skillsOff, body: body));
  return path;
}

/// An implementer role on Claude leaving out [skillsOff], and with
/// [connectors] the connectors too, its instructions [body].
String _text({
  required String skillsOff,
  bool connectors = false,
  required String body,
}) =>
    '---\nagent: claude\nskills-off: $skillsOff\n'
    '${connectors ? 'connectors: off\n' : ''}---\n$body\n';
