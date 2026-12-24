import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// `ruddr review open` answers as the review is written (S606): it waits for
/// none of the review's reads, a new review's first, one brought back's, or
/// one already under way when it's asked again; its ask is written all the
/// same, and Code's Work counts it from what they read.
void main() {
  withServerpod(
    'A review opened by its agent, as it\'s read',
    (
      sessionBuilder,
      _,
    ) {
      /// How long an open may take before it's taken as waiting for the read
      /// held: far longer than one that doesn't.
      const answersWithin = Duration(seconds: 30);

      /// The files of a review's view as [events] told it last, the
      /// state told after it aside.
      List<ReviewFile>? filesIn(List<ReviewEvent> events) =>
          events.lastWhere((event) => event.view != null).view?.files;

      group(
        'Given a coordinator in the repository "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main and no review yet, '
        'and git\'s list of the review\'s diff held before it answers,',
        () {
          late DecisionWorld world;
          late HeldGit git;
          late Teammate coordinator;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
            );
            final repository = await gitRepository(name: 'app');
            final head = await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            coordinator = await world.coordinatorInRepository(repository);
            await git.holdAnswer(head, command: '--raw');
          });

          group('when its agent runs `ruddr review open`,', () {
            late String line;
            late List<ReviewFile> files;

            setUpAll(() async {
              line = await world.reviews
                  .openFor(coordinator.token, null)
                  .timeout(answersWithin);
              // Its read once git answers, so none is left as the world stops.
              await until(
                () => git.held,
                what: 'git\'s list of the review\'s diff held',
              );
              await git.release();
              final pageId = (await world.pageRowsOf(coordinator)).single.id!;
              final events = await world.reviewViewing(pageId);
              await until(
                () => filesIn(events)?.isNotEmpty ?? false,
                what: 'the review read with its file',
              );
              files = filesIn(events)!;
            });

            test(
              'then it prints review-picker\'s line while git\'s list of its diff still waits.',
              () {
                expect(
                  line,
                  'review-picker · review · close it with ruddr review close review-picker once its work is done',
                );
              },
            );

            test(
              'then the review, read once git answers, holds lib/picker.dart.',
              () {
                expect(
                  [for (final file in files) file.path],
                  [
                    'lib/picker.dart',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the repository "app" on the branch "picker", whose review of "feat: Draw the picker" its agent opened and closed with `ruddr review close review-picker`, '
        'then "feat: Tint the picker" committed on picker, adding lib/tint.dart, and git\'s list of the review\'s diff to it held before it answers,',
        () {
          late DecisionWorld world;
          late HeldGit git;
          late Teammate coordinator;

          setUpAll(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
            );
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(coordinator.token, null);
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.reviewViewing(pageId);
            await world.reviews.closeFor(coordinator.token, 'review-picker');
            final head = await commitChanges(
              repository,
              'feat: Tint the picker',
              branch: 'picker',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/tint.dart': numberedLines(2)},
            );
            await git.holdAnswer(head, command: '--raw');
          });

          group('when its agent runs `ruddr review open` again,', () {
            late String line;
            late List<ReviewFile> files;

            setUpAll(() async {
              line = await world.reviews
                  .openFor(coordinator.token, null)
                  .timeout(answersWithin);
              // Its read once git answers, so none is left as the world stops.
              await until(
                () => git.held,
                what: 'git\'s list of the review\'s diff held',
              );
              await git.release();
              final pageId = (await world.pageRowsOf(coordinator)).single.id!;
              final events = await world.reviewViewing(pageId);
              await until(
                () => filesIn(events)?.length == 2,
                what: 'the review read with both files',
              );
              files = filesIn(events)!;
            });

            test(
              'then it prints review-picker\'s line, brought back, while git\'s list of its diff still waits.',
              () {
                expect(
                  line,
                  'review-picker · review · back · close it with ruddr review close review-picker once its work is done',
                );
              },
            );

            test(
              'then the review, read once git answers, holds lib/picker.dart and lib/tint.dart.',
              () {
                expect(
                  [for (final file in files) file.path],
                  [
                    'lib/picker.dart',
                    'lib/tint.dart',
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the repository "app" on the branch "picker", whose review of "feat: Draw the picker" its agent opened and closed with `ruddr review close review-picker`, '
        'then "feat: Tint the picker" committed on picker, adding lib/tint.dart, and git\'s list of the review\'s diff to it held before it answers,',
        () {
          late DecisionWorld world;
          late HeldGit git;
          late Teammate coordinator;
          late int pageId;

          /// The review's files once git answers, the review read with
          /// [count] of them.
          Future<List<String>> filesOnceRead(int count) async {
            await until(
              () => git.held,
              what: 'git\'s list of the review\'s diff held',
            );
            await git.release();
            final events = await world.reviewViewing(pageId);
            await until(
              () => filesIn(events)?.length == count,
              what: 'the review read with $count files',
            );
            return [for (final file in filesIn(events)!) file.path];
          }

          setUp(() async {
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
            );
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(coordinator.token, null);
            pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.reviewViewing(pageId);
            await world.reviews.closeFor(coordinator.token, 'review-picker');
            final head = await commitChanges(
              repository,
              'feat: Tint the picker',
              branch: 'picker',
              at: '2026-11-15T10:00:00Z',
              files: {'lib/tint.dart': numberedLines(2)},
            );
            await git.holdAnswer(head, command: '--raw');
          });

          group('when you Reopen it in the app,', () {
            late Page page;
            late List<String> files;

            setUp(() async {
              page = await world.reviews.reopen(pageId).timeout(answersWithin);
              files = await filesOnceRead(2);
            });

            test(
              'then it gives the review\'s page back while git\'s list of its diff still waits.',
              () {
                expect(page.id, pageId);
              },
            );

            test(
              'then the review, read once git answers, holds lib/picker.dart and lib/tint.dart.',
              () {
                expect(files, ['lib/picker.dart', 'lib/tint.dart']);
              },
            );
          });

          group('when the app opens the review of its chat\'s work,', () {
            late Page page;
            late List<String> files;

            setUp(() async {
              page = await world.reviews
                  .openForChat(coordinator.chatId)
                  .timeout(answersWithin);
              files = await filesOnceRead(2);
            });

            test(
              'then it gives the review\'s page back while git\'s list of its diff still waits.',
              () {
                expect(page.id, pageId);
              },
            );

            test(
              'then the review, read once git answers, holds lib/picker.dart and lib/tint.dart.',
              () {
                expect(files, ['lib/picker.dart', 'lib/tint.dart']);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the repository "app" on the branch "picker", whose agent opened its review of "feat: Draw the picker" at 10:00, the review open in the app and Work followed, '
        'then "feat: Tint the picker" committed on picker at 10:05, adding lib/tint.dart, the review\'s read of it held at git\'s list of its diff,',
        () {
          late DecisionWorld world;
          late HeldGit git;
          late Teammate coordinator;
          late List<WorkEvent> work;
          late DateTime clock;

          setUpAll(() async {
            clock = DateTime.utc(2026, 11, 15, 10);
            git = await HeldGit.make();
            world = await DecisionWorld.start(
              sessionBuilder,
              git: git.git,
              gitEnvironment: git.environment,
              // Its chats as the server keeps them, which Work lists.
              typesNotes: true,
              now: () => clock,
            );
            final repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            coordinator = await world.coordinatorInRepository(repository);
            await world.reviews.openFor(coordinator.token, null);
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.reviewViewing(pageId);
            work = await followingWork(
              world.reviews.work(world.projectOf(coordinator)),
            );
            await git.holdAnswer(
              await commitChanges(
                repository,
                'feat: Tint the picker',
                branch: 'picker',
                at: '2026-11-15T10:05:00Z',
                files: {'lib/tint.dart': numberedLines(2)},
              ),
              command: '--raw',
            );
            // The review's read of its new head, as its follow sees it move.
            await until(
              () => git.held,
              what: 'git\'s list of the review\'s diff held',
            );
          });

          group('when its agent runs `ruddr review open` again at 10:10,', () {
            late String line;
            late WorkRow row;

            setUpAll(() async {
              clock = DateTime.utc(2026, 11, 15, 10, 10);
              line = await world.reviews
                  .openFor(coordinator.token, null)
                  .timeout(answersWithin);
              await git.release();
              // Its chat's row, which its open review counts.
              WorkRow? rowNow() => rowsHeld(work)['chat:${coordinator.chatId}'];
              await until(
                () => rowNow()?.at?.toUtc() == clock && rowNow()?.files == 2,
                what: 'its row in Work counting both files, from 10:10',
              );
              row = rowNow()!;
            });

            test(
              'then it prints review-picker\'s line while the review\'s read still waits.',
              () {
                expect(
                  line,
                  'review-picker · review · close it with ruddr review close review-picker once its work is done',
                );
              },
            );

            test(
              'then its row in Work counts both files, from its agent\'s ask at 10:10.',
              () {
                expect(
                  (row.files, row.at?.toUtc()),
                  (2, DateTime.utc(2026, 11, 15, 10, 10)),
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
