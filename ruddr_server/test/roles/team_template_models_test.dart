import 'dart:io';

import 'package:ruddr_server/src/agents/model_lists.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show gitRepository;
import '../support/sessions.dart';

/// A team template's models by their names (S109): every team call gives
/// the coordinator's and each member's model by its name, by the list of
/// the agent it runs on, its own or its role's, as a role's comes (S98);
/// what a template's file keeps stays as it is.
void main() {
  withServerpod('A team template\'s models', (sessionBuilder, endpoints) {
    /// A scratch folder holding [files], by their paths in it, deleted
    /// after the group or test.
    Future<String> folderWith(Map<String, String> files) async {
      final folder = await Directory.systemTemp.createTemp('team-models.');
      addTearDown(() => folder.delete(recursive: true));
      for (final MapEntry(key: path, value: text) in files.entries) {
        final file = File('${folder.path}/$path');
        await file.parent.create(recursive: true);
        await file.writeAsString(text);
      }
      return folder.path;
    }

    /// The projects, as the server finds them, read.
    Future<ProjectService> projectsRead() async {
      final projects = ProjectService(
        withSession: <T>(action) => action(sessionBuilder.build()),
        environment: scratchGit,
      );
      await projects.start();
      return projects;
    }

    /// [template]'s models: its coordinator's, then each member's.
    List<String?> modelsOf(TeamTemplate template) => [
      template.coordinator.model,
      for (final member in template.members) member.model,
    ];

    group(
      'Given your implementer on Claude and your reviewer on Codex, and model lists naming Claude\'s Sonnet claude-sonnet-5-5 and Opus claude-opus-5-5 and Codex\'s astra gpt-6-astra,',
      () {
        late String roles;

        setUpAll(() async {
          final root = await folderWith({
            'roles/implementer.md':
                '---\nagent: claude\n---\nYou implement the task.\n',
            'roles/reviewer.md':
                '---\nagent: codex\n---\nYou review the change.\n',
            'models.yaml':
                'claude:\n'
                '  models:\n'
                '    Sonnet: claude-sonnet-5-5\n'
                '    Opus: claude-opus-5-5\n'
                '  efforts: [high]\n'
                'codex:\n'
                '  models:\n'
                '    astra: gpt-6-astra\n'
                '  efforts: [high]\n',
          });
          roles = '$root/roles';
          RuddrServices.models = ModelLists(path: '$root/models.yaml');
          addTearDown(() => RuddrServices.models = null);
        });

        group(
          'and a project, and your team template build: its coordinator on Claude on claude-sonnet-5-5, a reviewer on gpt-6-astra, an implementer on Opus and an implementer named helper on none,',
          () {
            late int projectId;

            setUpAll(() async {
              final repository = await gitRepository(name: 'app');
              final projects = await projectsRead();
              projectId = (await projects.projectFor(repository))!;
              RuddrServices.projects = projects;
              addTearDown(() => RuddrServices.projects = null);
            });

            setUp(() async {
              final teams = await folderWith({
                'build.md':
                    '---\n'
                    'coordinator:\n'
                    '  agent: claude\n'
                    '  model: claude-sonnet-5-5\n'
                    'members:\n'
                    '  - role: reviewer\n'
                    '    model: gpt-6-astra\n'
                    '  - role: implementer\n'
                    '    model: Opus\n'
                    '  - name: helper\n'
                    '    role: implementer\n'
                    '---\n'
                    'Builds the app.\n',
              });
              RuddrServices.roles = Roles(directory: roles, teams: teams);
              addTearDown(() => RuddrServices.roles = null);
            });

            test(
              'when the app lists the team templates, '
              'then build comes with each model by its name, by the list of the agent it runs on, its own or its role\'s: Sonnet, astra, Opus and none.',
              () async {
                final listed = await endpoints.roles.teams(
                  asOwner(sessionBuilder),
                );

                expect(
                  [
                    for (final team in listed) [team.name, ...modelsOf(team)],
                  ],
                  [
                    ['build', 'Sonnet', 'astra', 'Opus', null],
                  ],
                );
              },
            );

            test(
              'when the app reads build, '
              'then each model comes by its name, by the list of the agent it runs on, its own or its role\'s: Sonnet, astra, Opus and none.',
              () async {
                final build = await endpoints.roles.team(
                  asOwner(sessionBuilder),
                  'build',
                );

                expect(modelsOf(build), ['Sonnet', 'astra', 'Opus', null]);
              },
            );

            test(
              'when the app moves build to the project, '
              'then it comes back with each model by its name, by the list of the agent it runs on, its own or its role\'s: Sonnet, astra, Opus and none.',
              () async {
                final moved = await endpoints.roles.moveTeam(
                  asOwner(sessionBuilder),
                  'build',
                  TemplatePlace.yours,
                  TemplatePlace.project,
                  projectId,
                );

                expect(
                  [moved.place, modelsOf(moved)],
                  [
                    TemplatePlace.project,
                    ['Sonnet', 'astra', 'Opus', null],
                  ],
                );
              },
            );
          },
        );

        group('and no team templates,', () {
          late String teams;

          setUpAll(() async {
            teams = await folderWith({});
            RuddrServices.roles = Roles(directory: roles, teams: teams);
            addTearDown(() => RuddrServices.roles = null);
          });

          group(
            'when the app saves your team template build: its coordinator on Claude on claude-sonnet-5-5, a reviewer on gpt-6-astra, an implementer on Opus and an implementer named helper on none,',
            () {
              late TeamTemplate saved;
              late String file;

              setUpAll(() async {
                saved = await endpoints.roles.saveTeam(
                  asOwner(sessionBuilder),
                  TeamTemplate(
                    name: 'build',
                    coordinator: TeamTemplateAgent(
                      agent: AgentKind.claude,
                      model: 'claude-sonnet-5-5',
                    ),
                    members: [
                      TeamTemplateAgent(role: 'reviewer', model: 'gpt-6-astra'),
                      TeamTemplateAgent(role: 'implementer', model: 'Opus'),
                      TeamTemplateAgent(name: 'helper', role: 'implementer'),
                    ],
                    about: 'Builds the app.',
                  ),
                );
                file = await File('$teams/build.md').readAsString();
              });

              test(
                'then it comes back with each model by its name, by the list of the agent it runs on, its own or its role\'s: Sonnet, astra, Opus and none.',
                () {
                  expect(modelsOf(saved), ['Sonnet', 'astra', 'Opus', null]);
                },
              );

              test('then its file keeps each model as the app gave it.', () {
                expect(
                  file,
                  '---\n'
                  'coordinator:\n'
                  '  agent: claude\n'
                  '  model: claude-sonnet-5-5\n'
                  'members:\n'
                  '  - role: reviewer\n'
                  '    model: gpt-6-astra\n'
                  '  - role: implementer\n'
                  '    model: Opus\n'
                  '  - name: helper\n'
                  '    role: implementer\n'
                  '---\n'
                  'Builds the app.\n',
                );
              });
            },
          );
        });

        group(
          'and a team running in a project\'s repository: its coordinator on Claude on claude-sonnet-5-5, a reviewer on gpt-6-astra, an implementer on Opus and an implementer named helper on none,',
          () {
            late String repository;
            late AgentView lead;

            setUpAll(() async {
              repository = await gitRepository(name: 'app');
              final projects = await projectsRead();
              final world = await ChatWorld.start(
                sessionBuilder,
                roles: Roles(directory: roles),
                projects: projects,
              );
              RuddrServices.roles = world.agents.roles;
              RuddrServices.agents = world.agents;
              RuddrServices.team = world.team;
              RuddrServices.projects = projects;
              addTearDown(() {
                RuddrServices.roles = null;
                RuddrServices.agents = null;
                RuddrServices.team = null;
                RuddrServices.projects = null;
              });
              lead = await world.team.startTeam(
                repository,
                TeamTemplate(
                  name: 'build',
                  coordinator: TeamTemplateAgent(
                    agent: AgentKind.claude,
                    model: 'claude-sonnet-5-5',
                  ),
                  members: [
                    TeamTemplateAgent(role: 'reviewer', model: 'gpt-6-astra'),
                    TeamTemplateAgent(role: 'implementer', model: 'Opus'),
                    TeamTemplateAgent(name: 'helper', role: 'implementer'),
                  ],
                  about: '',
                ),
              );
            });

            group('when the app saves it as the project\'s template build,', () {
              late TeamTemplate saved;
              late String file;

              setUpAll(() async {
                saved = await endpoints.roles.saveTeamFrom(
                  asOwner(sessionBuilder),
                  lead.chatId,
                  'build',
                  TemplatePlace.project,
                );
                file = await File(
                  '$repository/.agents/teams/build.md',
                ).readAsString();
              });

              test(
                'then it comes back with each model by its name, by the list of the agent it runs on: Sonnet, astra, Opus and none.',
                () {
                  expect(modelsOf(saved), ['Sonnet', 'astra', 'Opus', null]);
                },
              );

              test('then its file keeps each model as its chat runs it.', () {
                expect(
                  file,
                  '---\n'
                  'coordinator:\n'
                  '  agent: claude\n'
                  '  model: claude-sonnet-5-5\n'
                  'members:\n'
                  '  - name: reviewer\n'
                  '    role: reviewer\n'
                  '    agent: codex\n'
                  '    model: gpt-6-astra\n'
                  '  - name: implementer\n'
                  '    role: implementer\n'
                  '    agent: claude\n'
                  '    model: Opus\n'
                  '  - name: helper\n'
                  '    role: implementer\n'
                  '    agent: claude\n'
                  '---\n',
                );
              });
            });
          },
        );

        group(
          'and your team template odd: its coordinator on Claude, and a member in the role tester, which there\'s none of, on gpt-6-astra,',
          () {
            setUpAll(() async {
              final teams = await folderWith({
                'odd.md':
                    '---\n'
                    'coordinator:\n'
                    '  agent: claude\n'
                    'members:\n'
                    '  - role: tester\n'
                    '    model: gpt-6-astra\n'
                    '---\n',
              });
              RuddrServices.roles = Roles(directory: roles, teams: teams);
              addTearDown(() => RuddrServices.roles = null);
            });

            test(
              'when the app lists the team templates, '
              'then odd still comes, its member\'s model as its file has it: no agent of its to name it by.',
              () async {
                final listed = await endpoints.roles.teams(
                  asOwner(sessionBuilder),
                );

                expect(
                  [
                    for (final team in listed) [team.name, ...modelsOf(team)],
                  ],
                  [
                    ['odd', null, 'gpt-6-astra'],
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
