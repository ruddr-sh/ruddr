import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';
import '../support/sessions.dart';

/// Teams from templates (S101; agents.md, Templates): a project's own role
/// takes the place of yours of the same name in that project, for a chat
/// and a member alike; a team template starts its coordinator and members,
/// idle, each in its role, with the faces and the coordinator's name New
/// team's sheet showed (S108); Save as a template writes one from a running
/// team, and no template's file keeps a face.
void main() {
  withServerpod(
    'Teams from templates',
    (sessionBuilder, endpoints) {
      /// The projects, as the server finds them.
      ProjectService projectsOf() => ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      );

      /// [repository]'s own role [name] on [agent], [body] its
      /// instructions.
      Future<void> ownRole(
        String repository,
        String name, {
        required String agent,
        required String body,
      }) async {
        final file = File('$repository/.agents/roles/$name.md');
        await file.parent.create(recursive: true);
        await file.writeAsString('---\nagent: $agent\n---\n$body\n');
      }

      /// The argv of hc's latest run for chat [chatId].
      List<String> argvOf(ChatWorld world, int chatId) =>
          (runOf(world.core, chatId)['argv']! as List).cast<String>();

      /// Chat [lead]'s members, oldest first.
      List<Chat> membersOf(ChatWorld world, int lead) =>
          world.agents.chats.values
              .where((chat) => chat.coordinatorChatId == lead)
              .toList()
            ..sort((a, b) => a.id!.compareTo(b.id!));

      group(
        'Given your implementer on Claude, "You implement the task.", and a repository whose own implementer is on Codex, "You implement here.", its coordinator running there,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            await ownRole(
              repository,
              'implementer',
              agent: 'codex',
              body: 'You implement here.',
            );
            world = await teamWorld(sessionBuilder, projects: projectsOf());
            coordinator = await coordinatorIn(world, cwd: repository);
          });

          group('when the coordinator starts an implementer,', () {
            late Chat member;
            late List<String> argv;

            setUpAll(() async {
              final started = await startIn(world, coordinator, 'implementer');
              member = world.agents.chat(started.chatId)!;
              argv = argvOf(world, started.chatId);
            });

            test('then it runs on Codex, the project\'s role\'s agent.', () {
              expect(member.agentKind, AgentKind.codex);
            });

            test(
              'then it gets the project\'s instructions, not yours.',
              () {
                expect(
                  [
                    argv.any((arg) => arg.contains('You implement here.')),
                    argv.any((arg) => arg.contains('You implement the task.')),
                  ],
                  [true, false],
                );
              },
            );
          });

          test(
            'when a chat of its own starts there in the implementer role, '
            'then it gets the project\'s instructions.',
            () async {
              final agent = await world.agents.launch(
                LaunchRequest(
                  kind: AgentKind.codex,
                  cwd: repository,
                  role: 'implementer',
                ),
              );

              expect(
                argvOf(
                  world,
                  agent.chatId,
                ).any((arg) => arg.contains('You implement here.')),
                isTrue,
              );
            },
          );
        },
      );

      group(
        'Given your implementer on Claude and your reviewer on Codex, and a repository,',
        () {
          late ChatWorld world;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
          });

          group(
            'when a team starts there from a template: its coordinator on Claude in no role, an implementer named app-implementer on opus, and a reviewer,',
            () {
              late AgentView lead;
              late List<Chat> members;

              setUpAll(() async {
                lead = await world.team.startTeam(
                  repository,
                  TeamTemplate(
                    name: 'build',
                    coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                    members: [
                      TeamTemplateAgent(
                        name: 'app-implementer',
                        role: 'implementer',
                        model: 'opus',
                      ),
                      TeamTemplateAgent(role: 'reviewer'),
                    ],
                    about: 'Builds the app.',
                  ),
                );
                List<Chat> led() =>
                    world.agents.chats.values
                        .where((chat) => chat.coordinatorChatId == lead.chatId)
                        .toList()
                      ..sort((a, b) => a.id!.compareTo(b.id!));
                await until(
                  () =>
                      led().length == 2 &&
                      led().every(
                        (chat) => world.agents.agentOf(chat.id!) != null,
                      ),
                );
                members = led();
              });

              test(
                'then its coordinator runs on Claude, in no role, in the repository.',
                () {
                  final chat = world.agents.chat(lead.chatId)!;

                  expect(
                    [chat.agentKind, chat.role, chat.cwd],
                    [AgentKind.claude, null, repository],
                  );
                },
              );

              test(
                'then its members are app-implementer, in the implementer role on Claude, on opus, and reviewer, in its role on Codex.',
                () {
                  expect(
                    [
                      for (final member in members)
                        (
                          member.memberName,
                          member.role,
                          member.agentKind,
                          member.model,
                        ),
                    ],
                    [
                      (
                        'app-implementer',
                        'implementer',
                        AgentKind.claude,
                        'opus',
                      ),
                      ('reviewer', 'reviewer', AgentKind.codex, null),
                    ],
                  );
                },
              );

              test(
                'then each member starts idle: nothing waits to go in.',
                () {
                  expect(
                    [
                      for (final member in members)
                        world.agents.heldOf(member.id!),
                    ],
                    [isEmpty, isEmpty],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given your implementer on Claude and your reviewer on Codex, a repository, and New team served by the endpoints,',
        () {
          late ChatWorld world;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
            RuddrServices.team = world.team;
            addTearDown(() => RuddrServices.team = null);
          });

          group(
            'when a team starts there as New team\'s sheet showed it, the coordinator\'s chat named "Build the app": its coordinator on Claude with the face ak3v, an implementer with the face am7q and a reviewer with the face ar2x,',
            () {
              late Chat lead;
              late List<Chat> members;

              setUpAll(() async {
                final started = await endpoints.agents.startTeam(
                  asOwner(sessionBuilder),
                  repository,
                  TeamTemplate(
                    name: 'build',
                    coordinator: TeamTemplateAgent(
                      agent: AgentKind.claude,
                      avatarSeed: 'ak3v',
                    ),
                    members: [
                      TeamTemplateAgent(
                        role: 'implementer',
                        avatarSeed: 'am7q',
                      ),
                      TeamTemplateAgent(role: 'reviewer', avatarSeed: 'ar2x'),
                    ],
                    about: 'Builds the app.',
                  ),
                  name: 'Build the app',
                );
                lead = world.agents.chat(started.chatId)!;
                members = membersOf(world, started.chatId);
              });

              test(
                'then the coordinator\'s chat has the face ak3v and the name "Build the app".',
                () {
                  expect(
                    [lead.avatarSeed, lead.name],
                    ['ak3v', 'Build the app'],
                  );
                },
              );

              test(
                'then its members have the faces the sheet showed them with, am7q the implementer\'s and ar2x the reviewer\'s.',
                () {
                  expect(
                    [
                      for (final member in members)
                        (member.memberName, member.avatarSeed),
                    ],
                    [('implementer', 'am7q'), ('reviewer', 'ar2x')],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given your implementer on Claude and your reviewer on Codex, a repository, and New team served by the endpoints,',
        () {
          late ChatWorld world;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
            RuddrServices.team = world.team;
            addTearDown(() => RuddrServices.team = null);
          });

          group(
            'when a team starts there from a template that gives no face and no name: its coordinator on Claude, an implementer and a reviewer,',
            () {
              late Chat lead;
              late List<Chat> members;

              setUpAll(() async {
                final started = await endpoints.agents.startTeam(
                  asOwner(sessionBuilder),
                  repository,
                  TeamTemplate(
                    name: 'build',
                    coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                    members: [
                      TeamTemplateAgent(role: 'implementer'),
                      TeamTemplateAgent(role: 'reviewer'),
                    ],
                    about: 'Builds the app.',
                  ),
                );
                lead = world.agents.chat(started.chatId)!;
                members = membersOf(world, started.chatId);
              });

              test(
                'then each of its three chats has a face drawn as a new chat\'s, a and three letters or digits.',
                () {
                  expect(
                    [
                      lead.avatarSeed,
                      for (final member in members) member.avatarSeed,
                    ],
                    List.filled(3, matches(RegExp(r'^a[0-9a-z]{3}$'))),
                  );
                },
              );

              test(
                'then the coordinator\'s chat has no name of its own, its agent\'s title showing.',
                () {
                  expect(lead.name, isNull);
                },
              );
            },
          );
        },
      );

      group(
        'Given a repository, and New team\'s sheet\'s template build, its coordinator on Claude with the face ak3v and an implementer with the face am7q,',
        () {
          late ChatWorld world;
          late String repository;
          late TeamTemplate template;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
            template = TeamTemplate(
              name: 'build',
              coordinator: TeamTemplateAgent(
                agent: AgentKind.claude,
                avatarSeed: 'ak3v',
              ),
              members: [
                TeamTemplateAgent(role: 'implementer', avatarSeed: 'am7q'),
              ],
              about: '',
            );
          });

          test(
            'when it is saved as the project\'s template, '
            'then its file holds no face: a template\'s agents are faces-free.',
            () async {
              await world.agents.roles!.writeTeam(
                template.copyWith(place: TemplatePlace.project),
                project: repository,
              );

              expect(
                await File('$repository/.agents/teams/build.md').readAsString(),
                '---\n'
                'coordinator:\n'
                '  agent: claude\n'
                'members:\n'
                '  - role: implementer\n'
                '---\n',
              );
            },
          );
        },
      );

      group(
        'Given your implementer on Claude and your reviewer on Codex, and a repository,',
        () {
          late ChatWorld world;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
          });

          group(
            'when a team starts there from a template whose member is in the role tester, which there\'s none of,',
            () {
              late Object? failure;
              late int chatsBefore;
              late int chatsAfter;

              setUpAll(() async {
                chatsBefore = world.agents.chats.length;
                failure = await failureOf(
                  () => world.team.startTeam(
                    repository,
                    TeamTemplate(
                      name: 'test',
                      coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                      members: [TeamTemplateAgent(role: 'tester')],
                      about: '',
                    ),
                  ),
                );
                chatsAfter = world.agents.chats.length;
              });

              test('then it is refused: there\'s no role tester.', () {
                expect(
                  failure,
                  agentError(AgentErrorKind.invalid, 'no role tester'),
                );
              });

              test('then no chat starts.', () {
                expect(chatsAfter, chatsBefore);
              });
            },
          );

          group(
            'when a team starts there from a template whose member is on Claude, as New team names it, in the role tester, whose file was deleted,',
            () {
              late Object? failure;
              late int chatsBefore;
              late int chatsAfter;

              setUpAll(() async {
                chatsBefore = world.agents.chats.length;
                failure = await failureOf(
                  () => world.team.startTeam(
                    repository,
                    TeamTemplate(
                      name: 'test',
                      coordinator: TeamTemplateAgent(agent: AgentKind.claude),
                      members: [
                        TeamTemplateAgent(
                          role: 'tester',
                          agent: AgentKind.claude,
                        ),
                      ],
                      about: '',
                    ),
                  ),
                );
                chatsAfter = world.agents.chats.length;
              });

              test('then it is refused: there\'s no role tester (A569).', () {
                expect(
                  failure,
                  agentError(AgentErrorKind.invalid, 'no role tester'),
                );
              });

              test('then no chat starts, its coordinator\'s neither.', () {
                expect(chatsAfter, chatsBefore);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude in a repository, with its implementer named app-implementer, on Claude, and its reviewer, on Codex,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late String repository;

          setUpAll(() async {
            repository = await gitRepository(name: 'app');
            world = await teamWorld(sessionBuilder, projects: projectsOf());
            coordinator = await coordinatorIn(world, cwd: repository);
            await startIn(
              world,
              coordinator,
              'implementer',
              name: 'app-implementer',
            );
            await startIn(world, coordinator, 'reviewer');
          });

          group(
            'when its team is saved as the project\'s template build,',
            () {
              late TeamTemplate saved;
              late String file;

              setUpAll(() async {
                final template = await world.team.templateOf(
                  coordinator.chatId,
                  'build',
                );
                saved = await world.agents.roles!.writeTeam(
                  template.copyWith(place: TemplatePlace.project),
                  project: repository,
                );
                file = await File(
                  '$repository/.agents/teams/build.md',
                ).readAsString();
              });

              test(
                'then its file in the repository holds the coordinator and each member, by its name and role, on its agent.',
                () {
                  expect(
                    file,
                    '---\n'
                    'coordinator:\n'
                    '  agent: claude\n'
                    'members:\n'
                    '  - name: app-implementer\n'
                    '    role: implementer\n'
                    '    agent: claude\n'
                    '  - name: reviewer\n'
                    '    role: reviewer\n'
                    '    agent: codex\n'
                    '---\n',
                  );
                },
              );

              test('then it reads back as the project\'s.', () {
                expect(
                  [saved.place, saved.path],
                  [
                    TemplatePlace.project,
                    '$repository/.agents/teams/build.md',
                  ],
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
