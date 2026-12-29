import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../support/looks.dart';
import '../team/support/team_support.dart';
import 'support/folders.dart';
import 'support/github_projects.dart' show addRemotes;

/// The projects are listed from what's held of each (S808): its notes'
/// count, moved by each write of a note, and what its git config says of its
/// repository, read again as that changes on disk, which its devices are
/// told. What isn't there is looked for at each ask.
void main() {
  withServerpod(
    'The projects held',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// How often a service of [projectsOn] asked the database.
      late int asked;

      /// The projects, started, closed after the test or group; a watch of
      /// their folders hears every write, unless [heard] says not.
      Future<ProjectService> projectsOn({bool heard = true}) async {
        asked = 0;
        final projects = ProjectService(
          withSession: <T>(Future<T> Function(Session session) action) {
            asked++;
            return action(builder.build());
          },
          environment: scratchGit,
          hearsWrites: (_) async => heard,
        );
        addTearDown(projects.close);
        await projects.start();
        return projects;
      }

      /// What a device that watches [projects] is told of project
      /// [projectId], from now on.
      Future<List<ProjectView>> toldOf(
        ProjectService projects,
        int projectId,
      ) async {
        final told = <ProjectView>[];
        var listed = false;
        final watching = projects.watch().listen((event) {
          if (event.kind == ProjectEventKind.snapshot) listed = true;
          if (event.project case final project? when project.id == projectId) {
            told.add(project);
          }
        });
        addTearDown(watching.cancel);
        await until(() => listed, what: 'the projects to be listed');
        return told;
      }

      Future<ProjectView> listedIn(
        ProjectService projects,
        int projectId,
      ) async =>
          (await projects.list()).singleWhere((view) => view.id == projectId);

      group(
        'Given atlas, a repository with no remote, listed, and a device that watches the projects,',
        () {
          late ProjectService projects;
          late String atlas;
          late int projectId;
          late List<ProjectView> told;

          setUpAll(() async {
            atlas = await gitRepository(name: 'atlas');
            projects = await projectsOn();
            projectId = (await projects.projectFor(atlas))!;
            told = await toldOf(projects, projectId);
          });

          group('when origin, acme/atlas, is added in a terminal,', () {
            late ProjectView listed;

            setUpAll(() async {
              await addRemotes(atlas, {'origin': 'acme/atlas'});
              await until(() => told.isNotEmpty, what: 'the remote told');
              listed = await listedIn(projects, projectId);
            });

            test('then the device is told it reads acme/atlas.', () {
              expect([for (final view in told) view.gitHub], ['acme/atlas']);
            });

            test('then the next list has it read acme/atlas.', () {
              expect(listed.gitHub, 'acme/atlas');
            });
          });
        },
      );

      group(
        'Given sled, a folder in no repository, listed, and a device that watches the projects,',
        () {
          late ProjectService projects;
          late String sled;
          late int projectId;
          late List<ProjectView> told;

          setUpAll(() async {
            sled = await scratchFolder('sled');
            projects = await projectsOn();
            projectId = (await projects.projectFor(sled))!;
            told = await toldOf(projects, projectId);
          });

          group('when it becomes a repository in a terminal,', () {
            late ProjectView listed;

            setUpAll(() async {
              await gitIn(sled, ['init', '-q', '-b', 'main']);
              await until(() async {
                listed = await listedIn(projects, projectId);
                return listed.repository;
              }, what: 'the repository listed');
            });

            test('then the device is told once that it\'s a repository.', () {
              expect([for (final view in told) view.repository], [true]);
            });
          });
        },
      );

      group(
        'Given harbor, on a drive Windows writes too, whose watch hears nothing of it, listed with no remote,',
        () {
          late ProjectService projects;
          late String harbor;
          late int projectId;

          setUpAll(() async {
            harbor = await gitRepository(name: 'harbor');
            projects = await projectsOn(heard: false);
            projectId = (await projects.projectFor(harbor))!;
            await projects.list();
          });

          test(
            'when a program of Windows adds its origin, acme/harbor, '
            'then the next list has it read acme/harbor.',
            () async {
              await addRemotes(harbor, {'origin': 'acme/harbor'});

              final listed = await listedIn(projects, projectId);

              expect(listed.gitHub, 'acme/harbor');
            },
          );
        },
      );

      group(
        'Given tide and dunes, two repositories, listed once,',
        () {
          late ProjectService projects;
          late String tide;
          late String dunes;

          setUpAll(() async {
            final before = await projectsOn();
            tide = await gitRepository(name: 'tide');
            dunes = await gitRepository(name: 'dunes');
            await before.projectFor(tide);
            await before.projectFor(dunes);
            await before.close();
            projects = await projectsOn();
            await projects.list();
          });

          group('when the app lists them again,', () {
            late int asks;
            late Looks looks;

            setUpAll(() async {
              final before = asked;
              looks = Looks();
              await looks.during(projects.list);
              asks = asked - before;
            });

            test('then the database is asked for nothing.', () {
              expect(asks, 0);
            });

            test('then no file of either is looked at.', () {
              expect([
                for (final path in looks.paths)
                  if (path.startsWith(tide) || path.startsWith(dunes)) path,
              ], isEmpty);
            });
          });
        },
      );

      group(
        'Given reef, a repository of acme/reef, whose folder was away as the projects were listed,',
        () {
          late ProjectService projects;
          late String reef;
          late int projectId;

          setUp(() async {
            reef = await gitRepository(name: 'reef');
            await addRemotes(reef, {'origin': 'acme/reef'});
            final before = await projectsOn();
            projectId = (await before.projectFor(reef))!;
            await before.close();
            await Directory(reef).rename('$reef-away');
            projects = await projectsOn();
            await projects.list();
          });

          test(
            'when it comes back, '
            'then the next list has it read acme/reef.',
            () async {
              await Directory('$reef-away').rename(reef);

              final listed = await listedIn(projects, projectId);

              expect(listed.gitHub, 'acme/reef');
            },
          );
        },
      );

      group(
        'Given tide, a repository of acme/tide, and cove, one in a folder that nobody may enter,',
        () {
          late ProjectService projects;
          late int tide;
          late int cove;

          setUp(() async {
            final locked = await scratchFolder('locked');
            final repository = await gitRepository(name: 'cove');
            await Directory(repository).rename('$locked/cove');
            final open = await gitRepository(name: 'tide');
            await addRemotes(open, {'origin': 'acme/tide'});
            final before = await projectsOn();
            tide = (await before.projectFor(open))!;
            cove = (await before.projectFor('$locked/cove'))!;
            await before.close();
            await Process.run('chmod', ['000', locked]);
            addTearDown(() => Process.run('chmod', ['700', locked]));
            projects = await projectsOn();
          });

          test(
            'when the app lists the projects twice, '
            'then each list has both, tide of acme/tide and cove of nothing on GitHub.',
            () async {
              final lists = [await projects.list(), await projects.list()];

              expect(
                [
                  for (final list in lists)
                    {
                      for (final view in list)
                        if (view.id == tide || view.id == cove)
                          view.id: view.gitHub,
                    },
                ],
                [
                  {tide: 'acme/tide', cove: null},
                  {tide: 'acme/tide', cove: null},
                ],
              );
            },
          );
        },
      );

      group('Given a project of three notes, and another of none,', () {
        const plan = '3a9e8d7c-1b2a-4c3d-8e4f-5a6b7c8d9e01';
        const draft = '3a9e8d7c-1b2a-4c3d-8e4f-5a6b7c8d9e02';
        const old = '3a9e8d7c-1b2a-4c3d-8e4f-5a6b7c8d9e03';
        late ProjectService projects;
        late int atlas;
        late int harbor;

        /// How many notes each of the two has, as [projects] lists them.
        Future<(int, int)> counts() async => (
          (await listedIn(projects, atlas)).notes,
          (await listedIn(projects, harbor)).notes,
        );

        setUpAll(() async {
          projects = await projectsOn();
          atlas = (await projects.projectFor(await scratchFolder('atlas')))!;
          harbor = (await projects.projectFor(await scratchFolder('harbor')))!;
          for (final id in [plan, draft, old]) {
            await projects.save(
              NoteView(id: id, projectId: atlas, title: 'A note', text: ''),
            );
          }
        });

        group(
          'when one is saved again, another moves to the other project, and the third is deleted twice,',
          () {
            late (int, int) listed;
            late (int, int) again;

            setUpAll(() async {
              await projects.save(
                NoteView(id: plan, projectId: atlas, title: 'Plan', text: ''),
              );
              await projects.move(draft, harbor);
              await projects.delete(old);
              await projects.delete(old);
              listed = await counts();
              projects = await projectsOn();
              again = await counts();
            });

            test('then each is listed with one.', () {
              expect(listed, (1, 1));
            });

            test('then each has one once the server starts again.', () {
              expect(again, (1, 1));
            });
          },
        );
      });
    },
  );
}
