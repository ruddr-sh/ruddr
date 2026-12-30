import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';

/// A review's row says its repository and its PR's number (L752), so that it
/// reads apart from another of the same branch and title: worked out from the
/// review itself, so one opened before says them too, and none for a chat's
/// work, which reads several folders.
void main() {
  withServerpod('What names a review', (sessionBuilder, _) {
    /// [holder]'s only page as the app lists it: its repository and its number.
    Future<(String?, int?)> namesListed(
      DecisionWorld world,
      Teammate holder,
    ) async {
      final page = (await untilDone(
        world.pages.watch().first,
        'the app\'s list of pages',
      )).pages!.singleWhere((page) => page.chatId == holder.chatId);
      return (page.reviewRepository, page.reviewPull);
    }

    group('Given the review of acme/rocket-sled#7,', () {
      late PullOnGitHub pull;

      setUpAll(() async {
        pull = await pullOnGitHub(
          sessionBuilder,
          author: 'maker',
          description: null,
          commits: const [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
          ],
        );
        await pull.open();
      });

      test(
        'when the app lists the pages, '
        'then its row says rocket-sled and 7.',
        () async {
          expect(await namesListed(pull.world, pull.first), ('rocket-sled', 7));
        },
      );

      test(
        'when the server starts again and the app lists the pages, '
        'then its row says rocket-sled and 7, kept nowhere but in the review.',
        () async {
          await pull.world.restart();

          expect(await namesListed(pull.world, pull.first), ('rocket-sled', 7));
        },
      );
    });

    group(
      'Given a repository harbor_docs, its branch picker one commit past main,',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate coordinator;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder);
          repository = await gitRepository(name: 'harbor_docs');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
        });

        test(
          'when an agent opens the review of its branch picker, '
          'then its row says harbor_docs, with no number.',
          () async {
            await world.reviews.openFor(
              coordinator.token,
              null,
              cwd: repository,
              branch: 'picker',
            );

            expect(await namesListed(world, coordinator), (
              'harbor_docs',
              null,
            ));
          },
        );

        test(
          'when an agent opens the review of its own work, '
          'then its row says neither.',
          () async {
            await world.reviews.openFor(coordinator.token, null);

            expect(await namesListed(world, coordinator), (null, null));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
