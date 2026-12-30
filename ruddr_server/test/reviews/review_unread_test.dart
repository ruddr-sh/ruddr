import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/refusals.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/traced_reviews.dart';

/// A review whose code git can't read now is refused as what a second try may
/// read (A684): `unavailable`, which the app offers Try again for, as its
/// words say, and never `invalid`, a request that's wrong however often it's
/// asked.
void main() {
  withServerpod('A review git can\'t read now', (sessionBuilder, _) {
    group(
      'Given the review of the branch "stage", whose "feat: Add the brakes" makes line 2 of lib/a.txt "brake 1", and "chore: Regenerate the sled" the first line of lib/generated/sled.txt "made", its git the test\'s own,',
      () {
        late String repository;
        late String laid;
        late String added;
        late String regenerated;
        late DecisionWorld world;
        late HeldGit git;
        late int pageId;

        setUp(() async {
          repository = await gitRepository(name: 'stage');
          laid = await commitChanges(
            repository,
            'chore: Lay the brakes out',
            branch: 'main',
            at: '2026-11-27T08:00:00Z',
            files: {
              'lib/a.txt': numberedLines(5),
              'lib/generated/sled.txt': numberedLines(2),
            },
          );
          added = await commitChanges(
            repository,
            'feat: Add the brakes',
            branch: 'stage',
            at: '2026-11-27T09:00:00Z',
            files: {
              'lib/a.txt': numberedLines(5, replaced: {2: 'brake 1'}),
            },
          );
          regenerated = await commitChanges(
            repository,
            'chore: Regenerate the sled',
            branch: 'stage',
            at: '2026-11-27T10:00:00Z',
            files: {
              'lib/generated/sled.txt': numberedLines(2, replaced: {1: 'made'}),
            },
          );
          (:world, :pageId, topic: _, chat: _, :git) = await tracedReviewOn(
            sessionBuilder,
            repository,
          );
          await world.reviewViewing(pageId);
        });

        test(
          'when git can\'t read lib/generated/sled.txt as its fold opens, '
          'then its lines are refused as what a second try may read.',
          () async {
            await git.fail(':(top,literal)lib/generated/sled.txt');

            final refused = await refusalOf(
              world.reviews.changes(
                pageId,
                'lib/generated/sled.txt',
                bare: true,
              ),
            );

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'lib/generated/sled.txt couldn\'t be read. Try again.',
              ),
            );
          },
        );

        test(
          'when git can\'t read "feat: Add the brakes" as History opens it, '
          'then it\'s refused as what a second try may read.',
          () async {
            // git diff … its parent and it
            await git.fail(added);

            final refused = await refusalOf(
              world.reviews.commitDiff(pageId, added),
            );

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'This commit couldn\'t be read. Try again.',
              ),
            );
          },
        );

        test(
          'when the server starts again, git unable to list its commits, and the app asks lib/a.txt\'s changes, '
          'then the review is refused as what a second try may read.',
          () async {
            // git log … main..stage
            await git.fail('$laid..$regenerated');
            await world.restart();

            final refused = await refusalOf(
              world.reviews.changes(pageId, 'lib/a.txt'),
            );

            expect(
              (refused?.kind, refused?.says),
              (
                AgentErrorKind.unavailable,
                'This review\'s code couldn\'t be read. Try again.',
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
