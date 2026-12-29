import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/team/worktrees.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/folders.dart';

/// New project (S106; agents.md, A project of your own): a project made of
/// a folder before any agent runs there, with its name and its colour; a
/// folder a project holds already, a worktree's or a clone's, answering
/// that project; a colour picked later; each kept across a restart and
/// told to every watcher at once.
void main() {
  withServerpod('New project', (builder, _) {
    ProjectService projectsOn({String? home}) => ProjectService(
      withSession: <T>(action) => action(builder.build()),
      home: home,
      environment: scratchGit,
    );

    /// [projects]' stream, its events kept as they come and cancelled at
    /// the group's end, once its snapshot came.
    Future<List<ProjectEvent>> watching(ProjectService projects) async {
      final events = <ProjectEvent>[];
      final subscription = projects.watch().listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    group(
      'Given a git repository "weather_app" with a folder "lib", of no project,',
      () {
        late ChatWorld world;
        late ProjectService projects;
        late String repository;

        setUpAll(() async {
          projects = projectsOn();
          world = await ChatWorld.start(builder, projects: projects);
          repository = await gitRepository(name: 'weather_app');
          await Directory('$repository/lib').create();
        });

        group(
          'when New project makes a project of it named "Weather" in #2F6FCF and a chat launches in "lib" after it,',
          () {
            late ProjectView made;
            late List<ProjectView> listed;
            late int? chatProject;

            setUpAll(() async {
              made = await projects.make(
                repository,
                name: 'Weather',
                color: '#2F6FCF',
              );
              listed = [
                for (final project in await projects.list())
                  if (project.folder == repository) project,
              ];
              final agent = await world.agents.launch(
                LaunchRequest(kind: AgentKind.claude, cwd: '$repository/lib'),
              );
              chatProject = world.agents.chat(agent.chatId)!.projectId;
            });

            test(
              'then it answers a project of the repository, named "Weather", in #2f6fcf.',
              () {
                expect(
                  (made.name, made.folder, made.color),
                  ('Weather', repository, '#2f6fcf'),
                );
              },
            );

            test('then the projects list it once, as it answered.', () {
              expect(
                [for (final project in listed) (project.id, project.name)],
                [(made.id, 'Weather')],
              );
            });

            test('then the chat joins it.', () {
              expect(chatProject, made.id);
            });
          },
        );
      },
    );

    group('Given a folder "kestrel" outside git, of no project,', () {
      late ProjectService projects;
      late String folder;

      setUpAll(() async {
        projects = projectsOn();
        await projects.start();
        folder = await scratchFolder('kestrel');
      });

      test(
        'when New project makes a project of it with a blank name and no colour, '
        'then it answers a project of the folder itself, named after it with no colour.',
        () async {
          final made = await projects.make(folder, name: '  ');

          expect(
            (made.folder, made.name, made.color),
            (folder, 'kestrel', null),
          );
        },
      );
    });

    group('Given a home holding a folder "sketches", of no project,', () {
      late ProjectService projects;
      late String home;

      setUpAll(() async {
        home = await scratchFolder('home');
        await Directory('$home/sketches').create();
        projects = projectsOn(home: home);
        await projects.start();
      });

      test(
        'when New project makes a project of "~/sketches", '
        'then it answers a project of the home\'s "sketches".',
        () async {
          final made = await projects.make('~/sketches', name: 'sketches');

          expect(made.folder, '$home/sketches');
        },
      );
    });

    group(
      'Given a project of the git repository "app" whose origin is https://github.com/example/s106-app.git, with a worktree "docs" beside it and a clone "app-copy" whose origin is git@github.com:example/s106-app.git,',
      () {
        late ProjectService projects;
        late int app;
        late String worktree;
        late String clone;

        setUpAll(() async {
          projects = projectsOn();
          await projects.start();
          final repository = await gitRepository(name: 'app');
          await gitOrigin(
            repository,
            'https://github.com/example/s106-app.git',
          );
          app = (await projects.projectFor(repository))!;
          worktree = await Worktrees(
            environment: scratchGit,
          ).add(repository, 'docs');
          clone = await gitClone(repository, name: 'app-copy');
          await gitOrigin(clone, 'git@github.com:example/s106-app.git');
        });

        group(
          'when New project is asked for the worktree, named "Docs" in #d45a68,',
          () {
            late ProjectView answer;
            late int before;
            late int after;

            setUpAll(() async {
              before = (await projects.list()).length;
              answer = await projects.make(
                worktree,
                name: 'Docs',
                color: '#d45a68',
              );
              after = (await projects.list()).length;
            });

            test(
              'then it answers app\'s project as it was, named "app", with no colour.',
              () {
                expect(
                  (answer.id, answer.name, answer.color),
                  (app, 'app', null),
                );
              },
            );

            test('then no project is added.', () {
              expect(after, before);
            });
          },
        );

        group(
          'when New project is asked for the clone, named "Copy" in #e0773a,',
          () {
            late ProjectView answer;
            late int before;
            late int after;

            setUpAll(() async {
              before = (await projects.list()).length;
              answer = await projects.make(
                clone,
                name: 'Copy',
                color: '#e0773a',
              );
              after = (await projects.list()).length;
            });

            test(
              'then it answers app\'s project as it was, named "app", with no colour.',
              () {
                expect(
                  (answer.id, answer.name, answer.color),
                  (app, 'app', null),
                );
              },
            );

            test('then no project is added.', () {
              expect(after, before);
            });
          },
        );
      },
    );

    group(
      'Given a project "Weather" in #123456 made by New project of a folder "new-app" outside git, which became a git repository with the origin https://github.com/example/s106-new-app.git since, and a clone "new-app-copy" of it with that origin,',
      () {
        late ProjectService projects;
        late int weather;
        late String clone;

        setUp(() async {
          projects = projectsOn();
          await projects.start();
          final folder = await scratchFolder('new-app');
          weather = (await projects.make(
            folder,
            name: 'Weather',
            color: '#123456',
          )).id;
          await gitInit(folder);
          await gitOrigin(
            folder,
            'https://github.com/example/s106-new-app.git',
          );
          clone = await gitClone(folder, name: 'new-app-copy');
          await gitOrigin(clone, 'https://github.com/example/s106-new-app.git');
        });

        test(
          'when New project is asked for the clone, named "Copy" in #abcdef, '
          'then it answers "Weather" as it was.',
          () async {
            final answer = await projects.make(
              clone,
              name: 'Copy',
              color: '#abcdef',
            );

            expect(
              (answer.id, answer.name, answer.color),
              (weather, 'Weather', '#123456'),
            );
          },
        );

        test(
          'when the server starts again and New project is asked for the clone, named "Copy" in #abcdef, '
          'then it answers "Weather" as it was.',
          () async {
            final restarted = projectsOn();
            await restarted.start();
            final answer = await restarted.make(
              clone,
              name: 'Copy',
              color: '#abcdef',
            );

            expect(
              (answer.id, answer.name, answer.color),
              (weather, 'Weather', '#123456'),
            );
          },
        );
      },
    );

    group(
      'Given a project "Original" in #123456 of a git repository "late-remote" with no remote, a project of the repository "unrelated" with an origin made after it, the origin https://github.com/example/s106-late-remote.git added to "late-remote" since, and a clone of it with that origin,',
      () {
        late ProjectService projects;
        late int original;
        late String clone;

        setUpAll(() async {
          projects = projectsOn();
          await projects.start();
          final folder = await gitRepository(name: 'late-remote');
          original = (await projects.make(
            folder,
            name: 'Original',
            color: '#123456',
          )).id;
          final unrelated = await gitRepository(name: 'unrelated');
          await gitOrigin(
            unrelated,
            'https://github.com/example/s106-unrelated.git',
          );
          await projects.make(unrelated, name: 'unrelated');
          await gitOrigin(
            folder,
            'https://github.com/example/s106-late-remote.git',
          );
          clone = await gitClone(folder, name: 'late-copy');
          await gitOrigin(
            clone,
            'https://github.com/example/s106-late-remote.git',
          );
        });

        test(
          'when New project is asked for the clone, named "Copy" in #abcdef, '
          'then it answers "Original" as it was.',
          () async {
            final answer = await projects.make(
              clone,
              name: 'Copy',
              color: '#abcdef',
            );

            expect(
              (answer.id, answer.name, answer.color),
              (original, 'Original', '#123456'),
            );
          },
        );
      },
    );

    group(
      'Given a folder "sketches" outside git, of no project, on a server whose home is another folder,',
      () {
        late ProjectService projects;
        late String home;
        late String folder;

        setUpAll(() async {
          home = await scratchFolder('home');
          projects = projectsOn(home: home);
          await projects.start();
          folder = await scratchFolder('sketches');
        });

        group('when New project is asked for it in the colour "teal",', () {
          late Object? error;
          late List<ProjectView> listed;

          setUpAll(() async {
            try {
              await projects.make(folder, name: 'sketches', color: 'teal');
              error = null;
            } on AgentException catch (refusal) {
              error = refusal;
            }
            listed = [
              for (final project in await projects.list())
                if (project.folder == folder) project,
            ];
          });

          test('then it is refused as invalid, naming #rrggbb.', () {
            expect(
              error,
              agentError(
                AgentErrorKind.invalid,
                'a project\'s colour is #rrggbb, not teal',
              ),
            );
          });

          test('then no project of it is made.', () {
            expect(listed, isEmpty);
          });
        });

        test(
          'when New project is asked for it by the relative folder "sketches", '
          'then it is refused as invalid.',
          () async {
            await expectLater(
              projects.make('sketches', name: 'sketches'),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  'a folder on this machine looks like ~/shop or $home/shop, '
                  'not sketches',
                ),
              ),
            );
          },
        );

        test(
          'when New project is asked for a folder "missing" beside it, which isn\'t there, '
          'then it is refused as not found.',
          () async {
            final missing = '${Directory(folder).parent.path}/missing';

            await expectLater(
              projects.make(missing, name: 'missing'),
              throwsA(
                agentError(AgentErrorKind.notFound, 'no folder at $missing'),
              ),
            );
          },
        );
      },
    );

    group('Given a home holding a folder "Codes", with no "abcd" in it,', () {
      late ProjectService projects;
      late String home;

      setUpAll(() async {
        home = await scratchFolder('home');
        await Directory('$home/Codes').create();
        projects = projectsOn(home: home);
        await projects.start();
      });

      group(
        'when New project is asked for "~/Codes/abcd/app" with a blank name, making its folder, as you confirmed it,',
        () {
          late ProjectView made;
          late bool there;

          setUpAll(() async {
            made = await projects.make(
              '~/Codes/abcd/app',
              name: '',
              makeFolder: true,
            );
            there = await FileSystemEntity.isDirectory('$home/Codes/abcd/app');
          });

          test('then the folder is there, in a new "abcd".', () {
            expect(there, isTrue);
          });

          test('then it answers a project of that folder, named "app".', () {
            expect((made.folder, made.name), ('$home/Codes/abcd/app', 'app'));
          });
        },
      );
    });

    group('Given a home whose "plan" is a file,', () {
      late ProjectService projects;
      late String home;

      setUpAll(() async {
        home = await scratchFolder('home');
        await File('$home/plan').writeAsString('notes');
        projects = projectsOn(home: home);
        await projects.start();
      });

      group(
        'when New project is asked for "~/plan/app", making its folder, as you confirmed it,',
        () {
          late Object? error;
          late List<ProjectView> listed;

          setUpAll(() async {
            try {
              await projects.make(
                '~/plan/app',
                name: 'app',
                makeFolder: true,
              );
              error = null;
            } on AgentException catch (refusal) {
              error = refusal;
            }
            listed = [
              for (final project in await projects.list())
                if (project.folder.startsWith('$home/plan')) project,
            ];
          });

          test('then it is refused as invalid, in the system\'s words.', () {
            expect(
              error,
              agentError(
                AgentErrorKind.invalid,
                'couldn\'t make a folder at ~/plan/app: Not a directory',
              ),
            );
          });

          test('then no project of it is made.', () {
            expect(listed, isEmpty);
          });
        },
      );
    });

    group(
      'Given a project of a folder "palette" made by New project with no colour, and two watchers of the projects, each past its snapshot,',
      () {
        late ProjectService projects;
        late ProjectView project;
        late List<ProjectEvent> first;
        late List<ProjectEvent> second;

        setUpAll(() async {
          projects = projectsOn();
          await projects.start();
          project = await projects.make(
            await scratchFolder('palette'),
            name: 'palette',
          );
          first = await watching(projects);
          second = await watching(projects);
        });

        group('when its colour is picked as #7A5BD3,', () {
          late ProjectView answer;
          late ProjectView listed;

          setUpAll(() async {
            answer = await projects.setColor(project.id, '#7A5BD3');
            listed = (await projects.list()).singleWhere(
              (each) => each.id == project.id,
            );
            await until(() => first.length > 1 && second.length > 1);
          });

          test('then it answers the project in #7a5bd3.', () {
            expect((answer.id, answer.color), (project.id, '#7a5bd3'));
          });

          test('then the projects list it in #7a5bd3.', () {
            expect(listed.color, '#7a5bd3');
          });

          test('then each watcher is told it changed, in #7a5bd3.', () {
            expect(
              [
                for (final events in [first, second])
                  for (final event in events.skip(1))
                    (event.kind, event.project?.id, event.project?.color),
              ],
              [
                (ProjectEventKind.changed, project.id, '#7a5bd3'),
                (ProjectEventKind.changed, project.id, '#7a5bd3'),
              ],
            );
          });
        });
      },
    );

    group(
      'Given a project of a folder "hue" made by New project with no colour,',
      () {
        late ProjectService projects;
        late ProjectView project;

        setUp(() async {
          projects = projectsOn();
          await projects.start();
          project = await projects.make(
            await scratchFolder('hue'),
            name: 'hue',
          );
        });

        test(
          'when the colour of a project that isn\'t there is picked, '
          'then it is refused as not found.',
          () async {
            await expectLater(
              projects.setColor(-1, '#7a5bd3'),
              throwsA(agentError(AgentErrorKind.notFound, 'no project -1')),
            );
          },
        );

        test(
          'when its colour is picked as "#7a5bd", '
          'then it is refused as invalid.',
          () async {
            await expectLater(
              projects.setColor(project.id, '#7a5bd'),
              throwsA(
                agentError(
                  AgentErrorKind.invalid,
                  'a project\'s colour is #rrggbb, not #7a5bd',
                ),
              ),
            );
          },
        );
      },
    );

    group('Given a watcher of the projects past its snapshot,', () {
      late ChatWorld world;
      late ProjectService projects;
      late List<ProjectEvent> events;

      setUpAll(() async {
        projects = projectsOn();
        world = await ChatWorld.start(builder, projects: projects);
        events = await watching(projects);
      });

      group(
        'when New project makes "weather" in #24898a and a chat launches after it in a folder "notes" of no project,',
        () {
          late String weather;
          late String notes;

          setUpAll(() async {
            weather = await scratchFolder('weather');
            notes = await scratchFolder('notes');
            await projects.make(weather, name: 'weather', color: '#24898a');
            await world.agents.launch(
              LaunchRequest(kind: AgentKind.claude, cwd: notes),
            );
            await until(() => events.length > 2);
          });

          test(
            'then it is told each project as it was made, "weather" in #24898a and "notes" after it with no colour.',
            () {
              expect(
                [
                  for (final event in events.skip(1))
                    (
                      event.kind,
                      event.project?.folder,
                      event.project?.name,
                      event.project?.color,
                    ),
                ],
                [
                  (ProjectEventKind.changed, weather, 'weather', '#24898a'),
                  (ProjectEventKind.changed, notes, 'notes', null),
                ],
              );
            },
          );
        },
      );
    });

    group(
      'Given projects "first", made by New project in #1c8db5, and "second", by a chat\'s start,',
      () {
        late ProjectService projects;

        setUpAll(() async {
          projects = projectsOn();
          await projects.start();
          await projects.make(
            await scratchFolder('first'),
            name: 'first',
            color: '#1c8db5',
          );
          await projects.projectFor(await scratchFolder('second'));
        });

        group('when the projects are watched,', () {
          late ProjectEvent snapshot;
          late List<ProjectView> listed;

          setUpAll(() async {
            snapshot = (await watching(projects)).first;
            listed = await projects.list();
          });

          test(
            'then it is told a snapshot of every project, in the order they were made, the last two "first" in #1c8db5 and "second" with no colour.',
            () {
              final told = [
                for (final project in snapshot.projects!)
                  (project.id, project.name, project.color),
              ];
              expect(snapshot.kind, ProjectEventKind.snapshot);
              expect(told, [
                for (final project in listed)
                  (project.id, project.name, project.color),
              ]);
              expect(told.skip(told.length - 2).map((p) => (p.$2, p.$3)), [
                ('first', '#1c8db5'),
                ('second', null),
              ]);
            },
          );
        });
      },
    );

    group(
      'Given a project "kept" made by New project in #e0773a, and a project "picked" made in #d9a21b and picked #97a52b since,',
      () {
        late int kept;
        late int picked;

        setUpAll(() async {
          final projects = projectsOn();
          await projects.start();
          kept = (await projects.make(
            await scratchFolder('kept'),
            name: 'kept',
            color: '#e0773a',
          )).id;
          picked = (await projects.make(
            await scratchFolder('picked'),
            name: 'picked',
            color: '#d9a21b',
          )).id;
          await projects.setColor(picked, '#97a52b');
        });

        test(
          'when the server starts again, '
          'then each keeps its colour, "kept" #e0773a and "picked" #97a52b.',
          () async {
            final projects = projectsOn();
            await projects.start();

            final colours = {
              for (final project in await projects.list())
                if (project.id == kept || project.id == picked)
                  project.name: project.color,
            };
            expect(colours, {'kept': '#e0773a', 'picked': '#97a52b'});
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
