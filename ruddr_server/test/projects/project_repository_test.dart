import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import 'support/folders.dart';

/// A project says whether its folder is a git repository's (S212), as the
/// app's Files and Work read it; one made of a folder in no repository is
/// told again as one once its folder is a repository's top, at the first
/// read of it that finds it so (S106), Files' as any.
void main() {
  withServerpod(
    'A project\'s repository',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      /// The projects, started.
      Future<ProjectService> projectsOn() async {
        final projects = ProjectService(
          withSession: <T>(action) => action(builder.build()),
          environment: scratchGit,
        );
        await projects.start();
        return projects;
      }

      test(
        'Given a project made of a folder in no repository, '
        'when the app reads it, '
        'then it is no repository (S212).',
        () async {
          final projects = await projectsOn();
          final projectId = (await projects.projectFor(
            await scratchFolder('sled'),
          ))!;

          final view = await projects.view(projectId);

          expect(view.repository, isFalse);
        },
      );

      group(
        'Given a project made of a folder in no repository, its projects watched, then made a repository by git init, no commit yet,',
        () {
          late ProjectService projects;
          late int projectId;
          late List<ProjectEvent> events;

          setUpAll(() async {
            projects = await projectsOn();
            final folder = await scratchFolder('sled');
            projectId = (await projects.projectFor(folder))!;
            events = <ProjectEvent>[];
            final watching = projects.watch().listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
            await gitIn(folder, ['init', '-q', '-b', 'main']);
          });

          group('when Files reads the project,', () {
            late Project read;

            setUpAll(() async {
              read = await projects.project(projectId);
              await until(
                () => events.any((event) => event.project?.id == projectId),
              );
            });

            test('then it reads it as a repository (S212).', () {
              expect(read.gitDir, isNotNull);
            });

            test(
              'then the projects\' stream tells it changed, a repository (S212).',
              () {
                expect(
                  [
                    for (final event in events)
                      if (event.project?.id == projectId)
                        (event.kind, event.project!.repository),
                  ],
                  [(ProjectEventKind.changed, true)],
                );
              },
            );
          });
        },
      );
    },
  );
}
