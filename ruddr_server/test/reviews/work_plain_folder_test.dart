import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart' show gitIn;
import 'support/work_events.dart';

/// Work reads a project's repository as Files does (S212): a folder in no
/// repository that has become one's top is adopted as Work reads it, so
/// the app is told it's a repository, and Work's line goes, even before
/// Files read it.
void main() {
  withServerpod(
    'Work on a folder in no repository',
    rollbackDatabase: RollbackDatabase.disabled,
    (sessionBuilder, _) {
      group(
        'Given a project made of sled, a folder in no repository, with a chat started there, its projects watched, '
        'then made a repository by git init, no commit yet,',
        () {
          late DecisionWorld world;
          late int projectId;
          late List<ProjectEvent> events;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final sled = await scratchFolder('sled');
            projectId = world.projectOf(
              await coordinatorIn(world.chats, cwd: sled),
            );
            events = <ProjectEvent>[];
            final watching = world.projects.watch().listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
            await gitIn(sled, ['init', '-q', '-b', 'main']);
          });

          group('when the app follows its work,', () {
            setUpAll(() async {
              await followingWork(world.reviews.work(projectId));
              await until(
                () => events.any((event) => event.project?.id == projectId),
              );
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
