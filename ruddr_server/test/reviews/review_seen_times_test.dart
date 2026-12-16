import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_records.dart';

/// A chat's work's review keeps when you last looked on each folder's line
/// (S459), as its History's flag says it: a folder seen before S459, with
/// no time of its own, stands at the review's time, and keeps that time
/// once a Seen while it's away moves the review's.
void main() {
  withServerpod(
    'A chat\'s work\'s review\'s seen times',
    (sessionBuilder, _) {
      final nine = DateTime.utc(2026, 12, 14, 9);
      final ten = DateTime.utc(2026, 12, 14, 10);

      /// The latest view [events] told.
      ReviewView viewOf(List<ReviewEvent> events) =>
          events.lastWhere((event) => event.view != null).view!;

      /// Where and when [state] says you last looked on the line of the
      /// folder keyed [folder], as History reads it: at the line's own time,
      /// else the review's.
      (String, DateTime?) seenOn(ReviewState state, String folder) {
        final seen = state.seen!.singleWhere((each) => each.folder == folder);
        return (seen.head, seen.at ?? state.seenAt);
      }

      group(
        'Given the review of a coordinator\'s work in "app" on the branch "picker", with its commit "feat: Draw the picker", '
        'and in its worktree app-sled on the branch "sled", with its commit "feat: Steer the sled", seen whole at 09:00 by a server before S459, which kept no time of a folder\'s own, '
        'then app-sled\'s branch reset to main, so it leaves the review, and picker taking "feat: Label the picker", its clock at 10:00,',
        () {
          late DecisionWorld world;
          late String sled;
          late String steer;
          late String label;
          late int pageId;

          setUpAll(() async {
            var now = nine;
            world = await DecisionWorld.start(sessionBuilder, now: () => now);
            final repository = await gitRepository(name: 'app');
            sled = '${Directory(repository).parent.path}/app-sled';
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-12-14T08:00:00Z',
              files: {'lib/picker.dart': numberedLines(3)},
            );
            await gitIn(repository, [
              'worktree',
              'add',
              '-q',
              '-b',
              'sled',
              sled,
              'main',
            ]);
            steer = await commitChanges(
              sled,
              'feat: Steer the sled',
              branch: 'sled',
              at: '2026-12-14T08:30:00Z',
              files: {'lib/sled.dart': numberedLines(2)},
            );
            final coordinator = await world.coordinatorInRepository(repository);
            await world.recordFor(coordinator, [
              claudeWrite(
                '$repository/lib/picker.dart',
                cwd: repository,
                at: DateTime.utc(2026, 12, 14, 8),
              ),
              claudeWrite(
                '$sled/lib/sled.dart',
                cwd: repository,
                at: DateTime.utc(2026, 12, 14, 8, 20),
              ),
            ], session: 'work');
            pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
            await world.reviewViewing(pageId);
            await world.reviews.seen(pageId);
            await world.decisions.close();
            await world.chats.withSession((session) async {
              final folders = await ReviewFolder.db.find(
                session,
                where: (t) => t.pageId.equals(pageId),
              );
              await ReviewFolder.db.update(
                session,
                [for (final folder in folders) folder.copyWith(seenAt: null)],
                columns: (t) => [t.seenAt],
              );
            });
            await world.restart();
            final events = await world.reviewViewing(pageId);
            final main = await gitIn(repository, ['rev-parse', 'main']);
            await gitIn(sled, ['reset', '-q', '--hard', main]);
            await until(
              () => viewOf(events).folders!.length == 1,
              within: const Duration(seconds: 30),
              what: 'the review down to one folder, app-sled away',
            );
            label = await commitChanges(
              repository,
              'feat: Label the picker',
              branch: 'picker',
              at: '2026-12-14T09:30:00Z',
              files: {
                'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
              },
            );
            await until(
              () => viewOf(events).head == label,
              what: 'the review told "feat: Label the picker"',
            );
            now = ten;
          });

          group(
            'when you see the whole review, the server starts again on the same rows, and app-sled\'s branch comes back to "feat: Steer the sled",',
            () {
              late ReviewState state;

              setUpAll(() async {
                await world.reviews.seen(pageId);
                await world.restart();
                final events = await world.reviewViewing(pageId);
                await gitIn(sled, ['reset', '-q', '--hard', steer]);
                await until(
                  () => viewOf(events).folders!.length == 2,
                  within: const Duration(seconds: 30),
                  what: 'app-sled back among the review\'s folders',
                );
                state = (await world.reviewViewing(pageId)).first.state!;
              });

              test(
                'then app-sled\'s line stands where and when you last looked, at "feat: Steer the sled", at 09:00.',
                () {
                  expect(seenOn(state, '../app-sled'), (steer, nine));
                },
              );

              test(
                'then the review\'s own line stands at "feat: Label the picker", at 10:00.',
                () {
                  expect(seenOn(state, ''), (label, ten));
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
