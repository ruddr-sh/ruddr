import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart' hide rowsHeld;
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/disk_folders.dart' show scratchFolder;
import '../team/support/team_support.dart';
import 'support/review_repos.dart' show gitIn;
import 'support/work_events.dart';

/// What a pull request's row in Code's Work says besides how it stands (S1027;
/// review.md, *Its row in Work says the same*): the issues it closes, and in a
/// team's chat the member whose it is. GitHub is a stand-in signed in as sam, you,
/// with made-up issues and pull requests of harbor-dev/harbor.
void main() {
  withServerpod('A pull request\'s row in Work', (sessionBuilder, _) {
    /// The row of review [pageId] as [work] last told it; null for none.
    WorkRow? rowOf(List<WorkEvent> work, int pageId) =>
        rowsHeld(work)['pr:$pageId'];

    group(
      'Given harbor\'s open issue #5 "Dredge the channel", which no list here was read since, and tove\'s open PR #12, which closes it, under review in a chat,',
      () {
        late DateTime clock;
        late HarborPulls harbor;
        late int review;

        setUp(() async {
          clock = DateTime.utc(2026, 12, 10, 12);
          harbor = await harborPulls(
            sessionBuilder,
            typesNotes: true,
            now: () => clock,
            pullEvery: const Duration(milliseconds: 200),
          );
          harbor.putIssueWhole(
            issueShape(
              repository: HarborPulls.repository,
              number: 5,
              title: 'Dredge the channel',
              at: DateTime.utc(2026, 12, 1),
            ),
          );
          await harbor.put([
            HarborPull(
              12,
              title: 'Dredge it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              at: DateTime.utc(2026, 12, 2),
            ),
          ], updated: DateTime.utc(2026, 12, 2));
          final chat = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.recordFor(
            chat,
            const [],
            session: 's1027-row-closes',
          );
          review = (await harbor.world.reviews.openPull(
            harbor.projectId,
            12,
          )).id!;
          await harbor.world.reviews.giveTo(
            review,
            chat.chatId,
            'Review #12.',
          );
        });

        test(
          'when a device opens the project\'s Work, '
          'then #12\'s row has #5, with its title, open.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );
            await until(
              () => rowOf(work, review)?.closes?.isNotEmpty ?? false,
              what: '#5 on #12\'s row',
            );

            expect(
              [
                for (final issue in rowOf(work, review)!.closes!)
                  (issue.number, issue.title, issue.open),
              ],
              [(5, 'Dredge the channel', true)],
            );
          },
        );

        test(
          'when a device opens the project\'s Work alone, #5 closes on GitHub, and six minutes pass, '
          'then #12\'s row has it closed.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );
            await until(
              () => rowOf(work, review)?.closes?.isNotEmpty ?? false,
              what: '#5 on #12\'s row',
            );
            harbor.putIssueWhole(
              issueShape(
                repository: HarborPulls.repository,
                number: 5,
                title: 'Dredge the channel',
                state: 'closed',
                at: DateTime.utc(2026, 12, 1),
                updated: clock,
              ),
            );
            clock = clock.add(const Duration(minutes: 6));
            await until(
              () => rowOf(work, review)!.closes!.single.open == false,
              what: '#5 closed on #12\'s row',
            );

            expect(rowOf(work, review)!.closes!.single.number, 5);
          },
        );
      },
    );

    group(
      'Given harbor\'s open issues #5 "Dredge the channel" and #6 "Chart the reef", and tove\'s open PR #12 into the branch "next", whose description closes #5, and to which #6 is linked by hand on GitHub, under review in a chat,',
      () {
        late HarborPulls harbor;
        late int review;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          for (final (number, title) in const [
            (5, 'Dredge the channel'),
            (6, 'Chart the reef'),
          ]) {
            harbor.putIssueWhole(
              issueShape(
                repository: HarborPulls.repository,
                number: number,
                title: title,
                at: DateTime.utc(2026, 12, 1),
              ),
            );
          }
          await harbor.put([
            HarborPull(
              12,
              title: 'Dredge it',
              author: 'tove',
              association: 'CONTRIBUTOR',
              body: 'Closes #5.',
              into: 'next',
              linked: const ['harbor-dev/harbor#6'],
              at: DateTime.utc(2026, 12, 2),
            ),
          ], updated: DateTime.utc(2026, 12, 2));
          final chat = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.recordFor(
            chat,
            const [],
            session: 's1027-row-by-hand',
          );
          review = (await harbor.world.reviews.openPull(
            harbor.projectId,
            12,
          )).id!;
          await harbor.world.reviews.giveTo(
            review,
            chat.chatId,
            'Review #12.',
          );
        });

        test(
          'when a device opens the project\'s Work, '
          'then #12\'s row has #6 alone, as GitHub has it.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );
            await until(
              () => rowOf(work, review)?.closes?.isNotEmpty ?? false,
              what: 'what #12 closes',
            );

            expect(
              [
                for (final issue in rowOf(work, review)!.closes!)
                  (issue.number, issue.title),
              ],
              [(6, 'Chart the reef')],
            );
          },
        );
      },
    );

    group(
      'Given your open PR #11 of harbor, which closes sam/harbor\'s open issue #5 "Chart the reef", under review in a chat,',
      () {
        late HarborPulls harbor;
        late int review;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          harbor.putIssueWhole(
            issueShape(
              repository: HarborPulls.other,
              number: 5,
              title: 'Chart the reef',
              at: DateTime.utc(2026, 12, 1),
            ),
            repository: HarborPulls.other,
          );
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'sam',
              association: 'OWNER',
              body: 'Closes sam/harbor#5.',
              at: DateTime.utc(2026, 12, 2),
            ),
          ], updated: DateTime.utc(2026, 12, 2));
          final chat = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.recordFor(
            chat,
            const [],
            session: 's1027-row-elsewhere',
          );
          review = (await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          )).id!;
          await harbor.world.reviews.giveTo(
            review,
            chat.chatId,
            'Review #11.',
          );
        });

        test(
          'when a device opens the project\'s Work, '
          'then #11\'s row has that #5, by its repository.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );
            await until(
              () => rowOf(work, review)?.closes?.isNotEmpty ?? false,
              what: '#5 on #11\'s row',
            );

            expect(
              [
                for (final issue in rowOf(work, review)!.closes!)
                  (issue.repository, issue.number, issue.title),
              ],
              [('sam/harbor', 5, 'Chart the reef')],
            );
          },
        );

        test(
          'when a device looks at #11\'s review, '
          'then it has that #5 apart from its own repository\'s, which are none.',
          () async {
            final events = await harbor.world.reviewViewing(review);
            List<ReviewEvent> named() => [
              for (final event in events)
                if (event.closesElsewhere?.isNotEmpty ?? false) event,
            ];
            await until(() => named().isNotEmpty, what: '#5 in the review');

            expect(
              [
                [
                  for (final issue in named().last.closesElsewhere!)
                    (issue.repository, issue.number),
                ],
                named().last.closes,
              ],
              [
                [('sam/harbor', 5)],
                isEmpty,
              ],
            );
          },
        );
      },
    );

    group(
      'Given your open PR #11, from the branch pr-11 of sam/harbor, your fork, under review in the chat of a team\'s coordinator, whose member "dredger" works on a pr-11 in a folder of its own, and harbor\'s list of pull requests never read,',
      () {
        late HarborPulls harbor;
        late Teammate dredger;
        late int review;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'sam',
              association: 'OWNER',
              fork: 'sam/harbor',
              at: DateTime.utc(2026, 12, 2),
            ),
          ], updated: DateTime.utc(2026, 12, 2));
          await gitIn(harbor.checkout, ['checkout', '-q', 'main']);
          final coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.recordFor(
            coordinator,
            const [],
            session: 's1027-row-fork',
          );
          final folder = '${await scratchFolder('dredger')}/harbor';
          await gitIn(harbor.checkout, [
            'worktree',
            'add',
            '-q',
            folder,
            'pr-11',
          ]);
          dredger = await harbor.world.memberIn(
            coordinator,
            folder,
            name: 'dredger',
          );
          review = (await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          )).id!;
          await harbor.world.reviews.giveTo(
            review,
            coordinator.chatId,
            'Review #11.',
          );
        });

        test(
          'when the fork is no remote there, and a device opens the project\'s Work, '
          'then #11\'s row names no member, as that pr-11 is harbor\'s.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );

            expect(rowOf(work, review)!.memberChatId, isNull);
          },
        );

        test(
          'when the fork is a remote there, and a device opens the project\'s Work, '
          'then #11\'s row names dredger.',
          () async {
            await harbor.addFork(
              'sam/harbor',
              remote: 'fork',
              updated: DateTime.utc(2026, 12, 1),
            );
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );

            expect(rowOf(work, review)!.memberChatId, dredger.chatId);
          },
        );
      },
    );

    group(
      'Given your open PR #11, from the branch that the folder of a team\'s member "dredger" is on, under review in its coordinator\'s chat,',
      () {
        late HarborPulls harbor;
        late Teammate dredger;
        late int review;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          await harbor.put([
            HarborPull(
              11,
              title: 'Dredge it',
              author: 'sam',
              association: 'OWNER',
              at: DateTime.utc(2026, 12, 2),
            ),
          ], updated: DateTime.utc(2026, 12, 2));
          await gitIn(harbor.checkout, ['checkout', '-q', 'main']);
          final coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          await harbor.world.recordFor(
            coordinator,
            const [],
            session: 's1027-row-lead',
          );
          final folder = '${await scratchFolder('dredger')}/harbor';
          await gitIn(harbor.checkout, [
            'worktree',
            'add',
            '-q',
            folder,
            'pr-11',
          ]);
          dredger = await harbor.world.memberIn(
            coordinator,
            folder,
            name: 'dredger',
          );
          review = (await harbor.world.reviews.openPull(
            harbor.projectId,
            11,
          )).id!;
          await harbor.world.reviews.giveTo(
            review,
            coordinator.chatId,
            'Review #11.',
          );
        });

        test(
          'when a device opens the project\'s Work, '
          'then #11\'s row names dredger.',
          () async {
            final work = await followingWork(
              harbor.world.reviews.work(harbor.projectId),
            );

            expect(rowOf(work, review)!.memberChatId, dredger.chatId);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
