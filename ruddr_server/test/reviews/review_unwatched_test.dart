import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/file_watchers.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review whose folder can't be watched, with no file watcher left on the
/// machine, is still told its branch's commits, late (S601).
void main() {
  withServerpod(
    'A review with no file watcher left',
    (sessionBuilder, _) {
      group(
        'Given no file watcher left on the machine, '
        'and a coordinator in "app" on the branch "picker", its one commit "feat: Draw the picker" beyond main, whose review you opened from its chat, on a server that reads what it can\'t watch every 50 ms, '
        'and a device following it,',
        () {
          late String repository;
          late List<ReviewEvent> following;

          setUpAll(() async {
            FileWatchers.allTaken();
            final world = await DecisionWorld.start(
              sessionBuilder,
              mainEvery: const Duration(milliseconds: 50),
            );
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            final coordinator = await world.coordinatorInRepository(repository);
            final review = await world.reviews.openForChat(coordinator.chatId);
            following = await world.reviewViewing(review.id!);
          });

          group('when "fix: Name the picker" is committed on picker,', () {
            late String fix;

            setUpAll(() async {
              fix = await commitChanges(
                repository,
                'fix: Name the picker',
                branch: 'picker',
                at: '2026-11-15T09:30:00Z',
                files: {
                  'lib/picker.dart': numberedLines(3, replaced: {2: 'name'}),
                },
              );
              await until(
                () => following.any((event) => event.view?.head == fix),
                what: 'the review at the new commit',
              );
            });

            test('then the device is told the review at that commit.', () {
              expect(
                following.lastWhere((event) => event.view != null).view!.head,
                fix,
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
