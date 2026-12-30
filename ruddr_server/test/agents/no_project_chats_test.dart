import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';
import 'package:toml/toml.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart' show claudeReply, claudeTurnEnd;
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show failureOf, teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';

/// A chat in no project (S353; agents.md, Chats with no project): a new
/// chat started in No project's own folder, `~/.ruddr/agents/no_project`,
/// runs in one of its own there, made and trusted for
/// its agents as it starts, `~/.ruddr/agents/no_project/<its number>/`, in
/// the server's home; its row names no project, and the projects' list
/// gains none for it; its role is yours, and Archive and Delete leave its
/// folder and its files.
void main() {
  /// No project's own folder, which a new chat starts in to run in no
  /// project, as the app starts one (S353).
  const noProject = '~/.ruddr/agents/no_project';

  withServerpod('A chat in no project', (sessionBuilder, _) {
    Future<T> withSession<T>(Future<T> Function(Session) action) =>
        action(sessionBuilder.build());

    /// The projects of a server whose home is [home], as `run` has them.
    ProjectService projectsIn(String home) =>
        ProjectService(withSession: withSession, home: home);

    /// The folders of [projects]' projects in [home], in their order: the
    /// database is shared, each scenario's projects in a home of its own.
    Future<List<String>> foldersIn(
      ProjectService projects,
      String home,
    ) async => [
      for (final project in await projects.list())
        if (project.folder.startsWith('$home/')) project.folder,
    ];

    /// The row of chat [chatId], as the database keeps it.
    Future<Chat> rowOf(int chatId) async =>
        (await Chat.db.findById(sessionBuilder.build(), chatId))!;

    /// Waits until [world]'s fleet holds [agent].
    Future<void> inFleet(ChatWorld world, AgentView agent) =>
        until(() => world.agents.agents.containsKey(agent.id));

    /// Who may do what with the file at [path], as `chmod` writes it.
    String modeOf(String path) =>
        (File(path).statSync().mode & 0x1ff).toRadixString(8);

    group(
      'Given a server whose home holds the project demo, '
      'and Claude\'s config trusting demo beside your theme, '
      'and Codex\'s holding your model and demo\'s table,',
      () {
        late String home;
        late String codexConfig;
        late ProjectService projects;
        late AgentKeeps keeps;
        late ChatWorld world;

        setUp(() async {
          home = (await scratchFolder()).path;
          await Directory('$home/code/demo').create(recursive: true);
          await File('$home/.claude.json').writeAsString(
            '${const JsonEncoder.withIndent('  ').convert({
              'theme': 'dark',
              'projects': {
                '$home/code/demo': {'hasTrustDialogAccepted': true},
              },
            })}\n',
          );
          codexConfig =
              'model = "gpt-6"\n'
              '\n'
              '[projects."$home/code/demo"]\n'
              'trust_level = "trusted"\n';
          await Directory('$home/.codex').create();
          await File('$home/.codex/config.toml').writeAsString(codexConfig);
          projects = projectsIn(home);
          keeps = AgentKeeps.of(const {}, home);
          world = await ChatWorld.start(
            sessionBuilder,
            home: home,
            projects: projects,
            keeps: keeps,
          );
          await projects.make('~/code/demo', name: 'demo');
        });

        group(
          'when Claude starts in no project with "Plan three days in Porto", '
          'and comes up idle,',
          () {
            late AgentView agent;
            late ({String cwd, bool made, String claude, String codex}) atRun;
            late List<String> typed;
            late Chat row;
            late List<String> folders;

            setUp(() async {
              final answer = world.core.onCall;
              world.core.onCall = (method, params) {
                if (method == 'terminal.run') {
                  final cwd = params['cwd']! as String;
                  atRun = (
                    cwd: cwd,
                    made: Directory(cwd).existsSync(),
                    claude: File('$home/.claude.json').readAsStringSync(),
                    codex: File('$home/.codex/config.toml').readAsStringSync(),
                  );
                }
                return answer(method, params);
              };
              agent = await world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: noProject,
                  task: 'Plan three days in Porto',
                ),
              );
              await inFleet(world, agent);
              await world.report(agent.id, 'idle');
              await until(() => world.typedInto(agent.id).isNotEmpty);
              typed = world.typedInto(agent.id);
              row = await rowOf(agent.chatId);
              folders = await foldersIn(projects, home);
            });

            test(
              'then hc runs it in ~/.ruddr/agents/no_project/<its number>, '
              'and its folder is there by then.',
              () {
                expect(
                  (atRun.cwd, atRun.made),
                  (
                    '$home/.ruddr/agents/no_project/${agent.chatId}',
                    true,
                  ),
                );
              },
            );

            test(
              'then Claude\'s config trusts its folder by then, '
              'and keeps your theme and demo\'s trust.',
              () {
                expect(jsonDecode(atRun.claude), {
                  'theme': 'dark',
                  'projects': {
                    '$home/code/demo': {'hasTrustDialogAccepted': true},
                    '$home/.ruddr/agents/no_project/${agent.chatId}': {
                      'hasTrustDialogAccepted': true,
                    },
                  },
                });
              },
            );

            test('then Codex\'s config is as it was (S952).', () {
              expect(atRun.codex, codexConfig);
            });

            test('then its first message is typed.', () {
              expect(typed, ['Plan three days in Porto']);
            });

            test('then its row names no project, and its folder.', () {
              expect(
                (row.projectId, row.cwd),
                (
                  null,
                  '$home/.ruddr/agents/no_project/${agent.chatId}',
                ),
              );
            });

            test('then the projects are demo alone, as before.', () {
              expect(folders, ['$home/code/demo']);
            });
          },
        );

        group('when two chats start in no project,', () {
          late List<int> chatIds;
          late List<String> folders;

          setUp(() async {
            final first = await world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: noProject),
            );
            final second = await world.agents.launch(
              LaunchRequest(kind: AgentKind.codex, cwd: noProject),
            );
            chatIds = [first.chatId, second.chatId];
            folders = [
              (await rowOf(first.chatId)).cwd,
              (await rowOf(second.chatId)).cwd,
            ];
          });

          test('then each runs in a folder of its own, by its number.', () {
            expect(folders, [
              '$home/.ruddr/agents/no_project/${chatIds[0]}',
              '$home/.ruddr/agents/no_project/${chatIds[1]}',
            ]);
            expect(folders.first, isNot(folders.last));
          });
        });

        group(
          'when four Claude chats and four Codex ones start in no project at once,',
          () {
            late List<int> claudeChats;
            late List<int> codexChats;
            late Object? claude;
            late Map<String, Object?> codex;

            setUp(() async {
              Future<List<int>> fourOf(AgentKind kind) async => [
                for (final agent in await Future.wait([
                  for (var chat = 0; chat < 4; chat++)
                    world.agents.launch(
                      LaunchRequest(kind: kind, cwd: noProject),
                    ),
                ]))
                  agent.chatId,
              ];
              [claudeChats, codexChats] = await Future.wait([
                fourOf(AgentKind.claude),
                fourOf(AgentKind.codex),
              ]);
              claude = jsonDecode(
                await File('$home/.claude.json').readAsString(),
              );
              codex =
                  TomlDocument.parse(
                        await File('$home/.codex/config.toml').readAsString(),
                      ).toMap()['projects']!
                      as Map<String, Object?>;
            });

            test(
              'then Claude\'s config trusts each Claude chat\'s folder, '
              'and keeps your theme and demo\'s trust.',
              () {
                expect(claude, {
                  'theme': 'dark',
                  'projects': {
                    '$home/code/demo': {'hasTrustDialogAccepted': true},
                    for (final chatId in claudeChats)
                      '$home/.ruddr/agents/no_project/$chatId': {
                        'hasTrustDialogAccepted': true,
                      },
                  },
                });
              },
            );

            test(
              'then Codex\'s config trusts each Codex chat\'s folder, '
              'and keeps demo\'s table.',
              () {
                expect(codex, {
                  '$home/code/demo': {'trust_level': 'trusted'},
                  for (final chatId in codexChats)
                    '$home/.ruddr/agents/no_project/$chatId': {
                      'trust_level': 'trusted',
                    },
                });
              },
            );
          },
        );

        group(
          'when the server starts again after a chat started in no project,',
          () {
            late Chat row;
            late List<String> folders;

            setUp(() async {
              final chatId = (await world.agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: noProject),
              )).chatId;
              await world.close();
              final projectsAfter = projectsIn(home);
              await ChatWorld.start(
                sessionBuilder,
                home: home,
                projects: projectsAfter,
                keeps: keeps,
              );
              row = await rowOf(chatId);
              folders = await foldersIn(projectsAfter, home);
            });

            test('then its row still names no project.', () {
              expect(row.projectId, isNull);
            });

            test('then the projects are still demo alone.', () {
              expect(folders, ['$home/code/demo']);
            });
          },
        );

        test(
          'when a session is brought in to No project\'s folder, '
          'then it is refused as invalid, and no chat is made.',
          () async {
            final before = await Chat.db.count(sessionBuilder.build());
            final failure = await failureOf(
              () => world.agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: noProject,
                  session: '0b0e5d9c-aaaa-4a1a-8a1a-000000000353',
                ),
              ),
            );
            final error = failure as AgentException;

            expect(
              (
                error.kind,
                error.message,
                await Chat.db.count(sessionBuilder.build()),
              ),
              (
                AgentErrorKind.invalid,
                'a session comes in from the folder it ran in, never No '
                    'project\'s',
                before,
              ),
            );
          },
        );
      },
    );

    group(
      'Given a server whose home holds no Claude config yet, '
      'and no Codex home,',
      () {
        late String home;
        late ChatWorld world;

        setUp(() async {
          home = (await scratchFolder()).path;
          world = await ChatWorld.start(
            sessionBuilder,
            home: home,
            projects: projectsIn(home),
            keeps: AgentKeeps.of(const {}, home),
          );
        });

        /// What the file at [path] holds as hc runs the chat [launch] starts;
        /// null for none there (mechanics only).
        Future<String?> atRunOf(
          String path,
          Future<AgentView> Function() launch,
        ) async {
          String? held;
          final answer = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.run') {
              final file = File(path);
              held = file.existsSync() ? file.readAsStringSync() : null;
            }
            return answer(method, params);
          };
          await inFleet(world, await launch());
          return held;
        }

        group('when Claude starts in no project,', () {
          late AgentView agent;
          late String? config;

          setUp(() async {
            config = await atRunOf(
              '$home/.claude.json',
              () async => agent = await world.agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: noProject),
              ),
            );
          });

          test(
            'then Claude\'s config, made for it, trusts its folder before its agent runs.',
            () {
              expect(jsonDecode(config!), {
                'projects': {
                  '$home/.ruddr/agents/no_project/${agent.chatId}': {
                    'hasTrustDialogAccepted': true,
                  },
                },
              });
            },
          );

          test(
            'then Claude\'s config is its user\'s alone, as its own is.',
            () {
              expect(modeOf('$home/.claude.json'), '600');
            },
          );

          test('then nothing is made for Codex (S952).', () {
            expect(Directory('$home/.codex').existsSync(), isFalse);
          });
        });

        group('when Codex starts in no project,', () {
          late AgentView agent;
          late String? config;

          setUp(() async {
            config = await atRunOf(
              '$home/.codex/config.toml',
              () async => agent = await world.agents.launch(
                LaunchRequest(kind: AgentKind.codex, cwd: noProject),
              ),
            );
          });

          test(
            'then Codex\'s config, made for it with its home, trusts its folder before its agent runs.',
            () {
              expect(
                config,
                '\n'
                '[projects."$home/.ruddr/agents/no_project/${agent.chatId}"]\n'
                'trust_level = "trusted"\n',
              );
            },
          );

          test('then Codex\'s config is its user\'s alone, as its own is.', () {
            expect(modeOf('$home/.codex/config.toml'), '600');
          });

          test('then nothing is made for Claude (S952).', () {
            expect(File('$home/.claude.json').existsSync(), isFalse);
          });
        });
      },
    );

    group(
      'Given a chat in no project, idle, and the roles implementer and reviewer,',
      () {
        late ChatWorld world;
        late AgentView chat;
        late String token;

        setUp(() async {
          final home = (await scratchFolder()).path;
          world = await ChatWorld.start(
            sessionBuilder,
            home: home,
            projects: projectsIn(home),
            roles: await teamRoles(),
          );
          chat = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: noProject),
          );
          await inFleet(world, chat);
          await world.report(chat.id, 'idle');
          token = tokenOf(world.core, chat.chatId);
        });

        test(
          'when its agent starts an implementer, '
          'then it is refused in words, and its team stays empty.',
          () async {
            final failure = await failureOf(
              () => world.team.startMember(
                token,
                role: 'implementer',
                task: 'Draft the plan.',
              ),
            );
            final error = failure as AgentException;

            expect(
              [error.kind, error.message, await world.team.list(token)],
              [
                AgentErrorKind.invalid,
                'you run in no project, and a team runs in a project: you '
                    'start no members',
                isEmpty,
              ],
            );
          },
        );

        test(
          'when its agent brings in a session as its member reviewer, '
          'then it is refused in words, and its team stays empty.',
          () async {
            final failure = await failureOf(
              () => world.team.bringInMember(
                token,
                role: 'reviewer',
                name: 'reviewer',
                session: '0b0e5d9c-aaaa-4a1a-8a1a-000000000355',
                kind: AgentKind.claude,
              ),
            );
            final error = failure as AgentException;

            expect(
              [error.kind, error.message, await world.team.list(token)],
              [
                AgentErrorKind.invalid,
                'you run in no project, and a team runs in a project: you '
                    'bring in no members',
                isEmpty,
              ],
            );
          },
        );

        test(
          'when New team starts a coordinator and an implementer in its chat\'s folder, '
          'then it is refused in words, and no chat starts there.',
          () async {
            final folder = (await rowOf(chat.chatId)).cwd;
            final failure = await failureOf(
              () => world.team.startTeam(
                folder,
                TeamTemplate(
                  name: 'build',
                  about: '',
                  coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                  members: [TeamTemplateAgent(role: 'implementer')],
                ),
              ),
            );
            final error = failure as AgentException;

            expect(
              [
                error.kind,
                error.message,
                [
                  for (final other in world.agents.chats.values)
                    if (other.id != chat.chatId && other.cwd == folder)
                      other.id,
                ],
              ],
              [
                AgentErrorKind.invalid,
                '$folder is a folder of a chat in no project, and a team '
                    'runs in a project: start it in one',
                isEmpty,
              ],
            );
          },
        );

        test(
          'when a session in another folder of no project is dropped onto its chat, '
          'then it is refused in words, and its team stays empty.',
          () async {
            final failure = await failureOf(
              () => world.team.bringInDropped(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: '~/.ruddr/agents/no_project/9999',
                  session: '0b0e5d9c-aaaa-4a1a-8a1a-000000000356',
                  coordinatorChatId: chat.chatId,
                ),
              ),
            );
            final error = failure as AgentException;

            expect(
              [error.kind, error.message, await world.team.list(token)],
              [
                AgentErrorKind.invalid,
                'chat ${chat.chatId} runs in no project, and a team runs in a '
                    'project: bring it in alone',
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group('Given your role writer, '
        'and a project at your home with a writer of its own,', () {
      late ChatWorld world;

      setUp(() async {
        final home = (await scratchFolder()).path;
        final yours = (await scratchFolder()).path;
        await File('$yours/writer.md').writeAsString(
          '---\nagent: claude\n---\nWrite as yours.\n',
        );
        await Directory('$home/.agents/roles').create(recursive: true);
        await File('$home/.agents/roles/writer.md').writeAsString(
          '---\nagent: claude\n---\nWrite as your home\'s.\n',
        );
        final projects = projectsIn(home);
        world = await ChatWorld.start(
          sessionBuilder,
          home: home,
          roles: Roles(directory: yours),
          projects: projects,
        );
        await projects.make('~', name: 'home');
      });

      test(
        'when a chat starts in no project in the role writer, '
        'then its agent runs in your writer\'s instructions.',
        () async {
          final agent = await world.agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: noProject,
              role: 'writer',
            ),
          );

          expect((await rowOf(agent.chatId)).roleBody, 'Write as yours.');
        },
      );
    });

    group(
      'Given a chat in no project, idle, whose agent wrote plan.md in its folder,',
      () {
        late PauseWorld world;
        late int chatId;
        late String folder;

        setUp(() async {
          final home = (await scratchFolder()).path;
          world = await PauseWorld.start(
            sessionBuilder,
            home: home,
            decisions: true,
          );
          final agent = await world.agents.launch(
            LaunchRequest(kind: AgentKind.claude, cwd: noProject),
          );
          await until(() => world.agents.agents.containsKey(agent.id));
          chatId = agent.chatId;
          folder = '$home/.ruddr/agents/no_project/$chatId';
          await File('$folder/plan.md').writeAsString('Porto by train\n');
          final at = DateTime.now().toUtc();
          final transcript = '${(await scratchFolder()).path}/s353.jsonl';
          await writeLines(transcript, [
            claudeReply('reply-s353', 'Planned.', at, tokens: 400),
            claudeTurnEnd('end-s353', at),
          ]);
          await world.labelSession(
            agent.id,
            sessionId: 's353-trip',
            path: transcript,
          );
          await world.status(agent.id, 'idle');
        });

        test(
          'when it is archived, then its folder keeps plan.md.',
          () async {
            await world.pauses.archive(chatId);
            await until(() => world.stateOf(chatId).pausedAt != null);

            expect(
              File('$folder/plan.md').readAsStringSync(),
              'Porto by train\n',
            );
          },
        );

        test('when it is deleted, then its folder keeps plan.md.', () async {
          await ChatDeletes(
            agents: world.agents,
            list: world.list,
            decisions: world.decisions!,
          ).delete(chatId);

          expect(
            File('$folder/plan.md').readAsStringSync(),
            'Porto by train\n',
          );
        });
      },
    );

    group(
      'Given a server whose home holds the folder of chat 7 in no project,',
      () {
        late String home;
        late ProjectService projects;

        setUp(() async {
          home = (await scratchFolder()).path;
          await Directory(
            '$home/.ruddr/agents/no_project/7',
          ).create(recursive: true);
          projects = projectsIn(home);
          await projects.start();
        });

        test(
          'when New project is asked for that folder, '
          'then it is refused as invalid, and no project is made.',
          () async {
            final failure = await failureOf(
              () => projects.make('~/.ruddr/agents/no_project/7', name: 'trip'),
            );
            final error = failure as AgentException;
            final folders = await foldersIn(projects, home);

            expect(
              [error.kind, error.message, ...folders],
              [
                AgentErrorKind.invalid,
                '~/.ruddr/agents/no_project/7 is a folder of the chats in no '
                    'project',
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
