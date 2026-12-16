import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import 'support/folders.dart';

void main() {
  withServerpod('A chat\'s project', (builder, _) {
    ProjectService projectsOn() => ProjectService(
      withSession: <T>(action) => action(builder.build()),
      environment: scratchGit,
    );

    /// Launches Claude in [cwd] in [world], and waits for its row.
    Future<AgentView> launchIn(ChatWorld world, String cwd) async {
      final agent = await world.agents.launch(
        LaunchRequest(kind: AgentKind.claude, cwd: cwd),
      );
      await until(() => world.list.rowOf(agent.chatId) != null);
      return agent;
    }

    /// The project [world]'s projects list as [chatId]'s.
    Future<ProjectView> projectOf(
      ChatWorld world,
      ProjectService projects,
      int chatId,
    ) async {
      final projectId = world.agents.chat(chatId)!.projectId;
      return (await projects.list()).singleWhere((p) => p.id == projectId);
    }

    group('Given a git repository "app" with a folder "lib",', () {
      late ChatWorld world;
      late ProjectService projects;
      late String repository;

      setUpAll(() async {
        projects = projectsOn();
        world = await ChatWorld.start(builder, projects: projects);
        repository = await gitRepository(name: 'app');
        await Directory('$repository/lib').create();
      });

      group('when a chat launches in "lib",', () {
        late ProjectView project;
        late int? rowProject;

        setUpAll(() async {
          final agent = await launchIn(world, '$repository/lib');
          project = await projectOf(world, projects, agent.chatId);
          rowProject = world.list.rowOf(agent.chatId)!.projectId;
        });

        test(
          'then it joins a project of the repository, named after its folder.',
          () {
            expect((project.name, project.folder), ('app', repository));
          },
        );

        test('then its row names that project.', () {
          expect(rowProject, project.id);
        });
      });
    });

    group(
      'Given a chat in a git repository "app" whose origin is https://github.com/example/app.git, and a clone of it elsewhere whose origin is git@github.com:example/app.git,',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late String clone;
        late AgentView first;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          final repository = await gitRepository(name: 'app');
          await gitOrigin(repository, 'https://github.com/example/app.git');
          clone = await gitClone(repository, name: 'app-copy');
          await gitOrigin(clone, 'git@github.com:example/app.git');
          first = await launchIn(world, repository);
        });

        test(
          'when a chat launches in the clone, '
          'then it joins the project of the repository it was cloned from (S100).',
          () async {
            final agent = await launchIn(world, clone);

            expect(
              world.agents.chat(agent.chatId)!.projectId,
              world.agents.chat(first.chatId)!.projectId,
            );
          },
        );
      },
    );

    group(
      'Given projects of the repositories "app" and "app-copy", made before both had the origin https://github.com/example/app.git,',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late String copy;
        late int copyProject;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          final repository = await gitRepository(name: 'app');
          copy = await gitRepository(name: 'app-copy');
          await projects.projectFor(repository);
          copyProject = (await projects.projectFor(copy))!;
          await gitOrigin(repository, 'https://github.com/example/app.git');
          await gitOrigin(copy, 'https://github.com/example/app.git');
        });

        test(
          'when a chat launches in "app-copy", '
          'then it keeps that repository\'s own project.',
          () async {
            final agent = await launchIn(world, copy);

            expect(world.agents.chat(agent.chatId)!.projectId, copyProject);
          },
        );
      },
    );

    group('Given a chat in a git repository "app",', () {
      late ChatWorld world;
      late ProjectService projects;
      late String repository;
      late AgentView first;

      setUpAll(() async {
        projects = projectsOn();
        world = await ChatWorld.start(builder, projects: projects);
        repository = await gitRepository(name: 'app');
        first = await launchIn(world, repository);
      });

      group('when a chat launches in a worktree of it beside it,', () {
        late int? projectId;

        setUpAll(() async {
          final worktree = await world.team.worktrees.add(repository, 'docs');
          final agent = await launchIn(world, worktree);
          projectId = world.agents.chat(agent.chatId)!.projectId;
        });

        test('then it joins the same project.', () {
          expect(projectId, world.agents.chat(first.chatId)!.projectId);
        });
      });
    });

    group(
      'Given a chat in a git repository "app" whose git directory is kept elsewhere, in its folder "lib",',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late String repository;
        late AgentView first;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          repository = await separateGitRepository('app');
          await Directory('$repository/lib').create();
          first = await launchIn(world, '$repository/lib');
        });

        group('when a chat launches at its top,', () {
          late AgentView top;
          late ProjectView project;

          setUpAll(() async {
            top = await launchIn(world, repository);
            project = await projectOf(world, projects, top.chatId);
          });

          test('then both chats share one project.', () {
            expect(
              world.agents.chat(first.chatId)!.projectId,
              world.agents.chat(top.chatId)!.projectId,
            );
          });

          test('then it is the repository\'s, named after its folder.', () {
            expect((project.name, project.folder), ('app', repository));
          });
        });
      },
    );

    group(
      'Given a chat in a folder "notes" outside git, with a folder "notes/drafts",',
      () {
        late ChatWorld world;
        late String notes;
        late AgentView first;

        setUpAll(() async {
          world = await ChatWorld.start(builder, projects: projectsOn());
          notes = await scratchFolder('notes');
          await Directory('$notes/drafts').create();
          first = await launchIn(world, notes);
        });

        group('when a chat launches in "notes/drafts",', () {
          late int? projectId;

          setUpAll(() async {
            final agent = await launchIn(world, '$notes/drafts');
            projectId = world.agents.chat(agent.chatId)!.projectId;
          });

          test('then it joins the project of the folder holding it.', () {
            expect(projectId, world.agents.chat(first.chatId)!.projectId);
          });
        });
      },
    );

    group('Given a chat in a folder "notes" outside git,', () {
      late ChatWorld world;
      late ProjectService projects;
      late AgentView first;

      setUpAll(() async {
        projects = projectsOn();
        world = await ChatWorld.start(builder, projects: projects);
        first = await launchIn(world, await scratchFolder('notes'));
      });

      group(
        'when a chat launches in a folder "other" outside git and outside "notes",',
        () {
          late ProjectView project;
          late int? firstProject;

          setUpAll(() async {
            final agent = await launchIn(world, await scratchFolder('other'));
            project = await projectOf(world, projects, agent.chatId);
            firstProject = world.agents.chat(first.chatId)!.projectId;
          });

          test('then it makes a project of its own, named after it.', () {
            expect(project.name, 'other');
            expect(project.id, isNot(firstProject));
          });
        },
      );
    });

    group(
      'Given a chat in a folder "first" outside git, and a folder "second" beside it,',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late String first;
        late AgentView original;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          first = await scratchFolder('first');
          await Directory('${Directory(first).parent.path}/second').create();
          original = await launchIn(world, first);
        });

        group('when a chat launches in "first/../second",', () {
          late ProjectView project;
          late int? firstProject;

          setUpAll(() async {
            final agent = await launchIn(world, '$first/../second');
            project = await projectOf(world, projects, agent.chatId);
            firstProject = world.agents.chat(original.chatId)!.projectId;
          });

          test('then it makes a project of its own, named "second".', () {
            expect(project.name, 'second');
            expect(project.id, isNot(firstProject));
          });
        });
      },
    );

    group(
      'Given no project of a folder "pebble_sync_server", and the palettes the projects already there hold,',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late List<ProjectPalette> held;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          held = [for (final project in await projects.list()) project.palette];
        });

        test(
          'when a chat launches in it, '
          'then its project takes the palette next in turn, as a project of any name does (go-to-market/p1 A).',
          () async {
            final agent = await launchIn(
              world,
              await scratchFolder('pebble_sync_server'),
            );

            expect(
              (await projectOf(world, projects, agent.chatId)).palette,
              ProjectService.paletteFor(held),
            );
          },
        );
      },
    );

    group('Given a project "pebble_sync" kept in blue,', () {
      late Project kept;

      setUpAll(() async {
        kept = await Project.db.insertRow(
          builder.build(),
          Project(
            name: 'pebble_sync',
            folder: await scratchFolder('pebble_sync'),
            palette: ProjectPalette.blue,
            createdAt: DateTime.now().toUtc(),
          ),
        );
      });

      test(
        'when the server starts and lists its projects, '
        'then it is still blue.',
        () async {
          final projects = projectsOn();
          await projects.start();

          final listed = await projects.list();

          expect(
            listed.singleWhere((project) => project.id == kept.id).palette,
            ProjectPalette.blue,
          );
        },
      );
    });

    group('Given a coordinator in a git repository "app",', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await ChatWorld.start(
          builder,
          projects: projectsOn(),
          roles: await teamRoles(),
        );
        coordinator = await coordinatorIn(
          world,
          cwd: await gitRepository(name: 'app'),
        );
      });

      group('when it starts a member in a worktree of its own,', () {
        late Chat member;

        setUpAll(() async {
          final name = await world.team.start(
            coordinator.token,
            role: 'implementer',
            task: 'Fix the parser',
            worktree: 'feature',
          );
          member = memberNamed(world, coordinator.chatId, name);
        });

        test('then the member takes its coordinator\'s project.', () {
          expect(
            member.projectId,
            world.agents.chat(coordinator.chatId)!.projectId,
          );
        });
      });
    });

    group(
      'Given a chat in a folder "old" and a member of its team, both from before projects, with none,',
      () {
        late Chat coordinator;
        late Chat member;

        setUpAll(() async {
          final folder = await scratchFolder('old');
          coordinator = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.now().toUtc(),
                avatarSeed: 'a0ld',
              ),
              AgentColumns(
                endedAt: DateTime.now().toUtc(),
              ),
            ),
          );
          member = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: await scratchFolder('elsewhere'),
                createdAt: DateTime.now().toUtc(),
                avatarSeed: 'a0lm',
                coordinatorChatId: coordinator.id,
                memberName: 'implementer',
              ),
              AgentColumns(
                endedAt: DateTime.now().toUtc(),
              ),
            ),
          );
        });

        group('when the server starts,', () {
          late ProjectView project;
          late Chat storedMember;

          setUpAll(() async {
            final projects = projectsOn();
            final world = await ChatWorld.start(builder, projects: projects);
            project = await projectOf(world, projects, coordinator.id!);
            storedMember = (await Chat.db.findById(
              builder.build(),
              member.id!,
            ))!;
          });

          test('then the chat gets the project of its folder.', () {
            expect(project.name, 'old');
          });

          test('then its member gets the same, on disk.', () {
            expect(storedMember.projectId, project.id);
          });
        });
      },
    );

    group('Given no project of a folder "twice",', () {
      late ChatWorld world;
      late String folder;

      setUpAll(() async {
        world = await ChatWorld.start(builder, projects: projectsOn());
        folder = await scratchFolder('twice');
      });

      group('when two chats launch in it at once,', () {
        late List<Project> stored;
        late List<int?> linked;

        setUpAll(() async {
          final agents = await Future.wait([
            launchIn(world, folder),
            launchIn(world, folder),
          ]);
          stored = await Project.db.find(
            builder.build(),
            where: (t) => t.folder.equals(folder),
          );
          linked = [
            for (final agent in agents)
              world.agents.chat(agent.chatId)!.projectId,
          ];
        });

        test('then one project of it is stored.', () {
          expect(stored, hasLength(1));
        });

        test('then both chats link to it.', () {
          expect(linked, [stored.single.id, stored.single.id]);
        });
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);

  test(
    'Given projects holding teal and warm, '
    'when one is made, '
    'then it takes green, the earliest no project holds.',
    () {
      const held = [ProjectPalette.teal, ProjectPalette.warm];

      expect(ProjectService.paletteFor(held), ProjectPalette.green);
    },
  );

  test(
    'Given projects holding every palette once, '
    'when one is made, '
    'then it takes warm, the first.',
    () {
      const held = [
        ProjectPalette.teal,
        ProjectPalette.blue,
        ProjectPalette.purple,
        ProjectPalette.green,
        ProjectPalette.warm,
      ];

      expect(ProjectService.paletteFor(held), ProjectPalette.warm);
    },
  );
}
