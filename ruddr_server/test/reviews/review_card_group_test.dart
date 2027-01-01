import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart' hide rowsHeld;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/mooring_review.dart' show mooringOpened, mooringUpdated;
import 'support/pull_cards.dart';
import 'support/review_repos.dart' show numberedLines;
import 'support/work_events.dart';

/// A PR's card says where its review's row stands in Work, and how much it
/// changes (S1022; review.md, *A PR's card in the chat says how it stands*: Open
/// review is gold until you've read its changes): the same as its row, as your
/// marks, your open and a new commit move it. On a fake GitHub with a made-up PR
/// of a made-up harbor.
void main() {
  withServerpod(
    'Where a review\'s row stands, on its card',
    (sessionBuilder, _) {
      /// harbor's open PR #11 by tove, whose one commit writes [writes]
      /// (mechanics only).
      HarborPull mooring(Map<String, String> writes) => HarborPull(
        11,
        title: 'Moor the ferry',
        author: 'tove',
        association: 'CONTRIBUTOR',
        at: mooringOpened,
        writes: writes,
      );

      group(
        'Given tove\'s open PR #11, which writes lib/dock.dart\'s one line anew and adds a generated file, its review opened with `ruddr review open`, and its project\'s Work open on a device,',
        () {
          late HarborPulls harbor;
          late PullCards cards;
          late List<WorkEvent> work;

          /// Where the card and the row say it stands, once both say [group].
          Future<List<ReviewGroup?>> bothSay(ReviewGroup group) async {
            var said = const <ReviewGroup?>[];
            await until(() async {
              said = [
                (await cards.card()).group,
                rowsHeld(work)['pr:${cards.pageId}']?.group,
              ];
              return said.every((each) => each == group);
            }, what: 'the card and the row to say ${group.name}');
            return said;
          }

          setUp(() async {
            harbor = await harborPulls(
              sessionBuilder,
              pullEvery: const Duration(milliseconds: 200),
            );
            await harbor.put([
              mooring({
                'lib/dock.dart': 'moor\n',
                'lib/dock.g.dart': numberedLines(40),
              }),
            ], updated: mooringUpdated);
            cards = await PullCards.open(harbor);
            work = await followingWork(
              harbor.world.reviews.work(harbor.world.projectOf(cards.chat)),
            );
          });

          test(
            'when its card is read, '
            'then it waits on you, as its row does, and counts the one file and its lines as its row does, the generated one left out.',
            () async {
              final said = await bothSay(ReviewGroup.waitingOnYou);
              final size = (await cards.card()).size!;
              final row = rowsHeld(work)['pr:${cards.pageId}']!;

              expect(
                [
                  ...said,
                  (size.files, size.added, size.removed),
                  (row.files, row.added, row.removed),
                ],
                [
                  ReviewGroup.waitingOnYou,
                  ReviewGroup.waitingOnYou,
                  (1, 1, 1),
                  (1, 1, 1),
                ],
              );
            },
          );

          test(
            'when you open it, '
            'then its card stands under To review, as its row does.',
            () async {
              await harbor.world.reviews.opened(cards.pageId);

              expect(
                await bothSay(ReviewGroup.toReview),
                [ReviewGroup.toReview, ReviewGroup.toReview],
              );
            },
          );

          test(
            'when you open it and mark its file, '
            'then its card stands under Reviewed, as its row does.',
            () async {
              await harbor.world.reviews.opened(cards.pageId);
              await harbor.world.reviews.markFile(
                cards.pageId,
                'lib/dock.dart',
                marked: true,
              );

              expect(
                await bothSay(ReviewGroup.reviewed),
                [ReviewGroup.reviewed, ReviewGroup.reviewed],
              );
            },
          );

          test(
            'when you open it and mark its file, and tove pushes a commit that adds lib/steer.dart, '
            'then its card stands under To review again, as its row does.',
            () async {
              await harbor.world.reviews.opened(cards.pageId);
              await harbor.world.reviews.markFile(
                cards.pageId,
                'lib/dock.dart',
                marked: true,
              );
              await bothSay(ReviewGroup.reviewed);
              await harbor.put([
                mooring({
                  'lib/dock.dart': 'moor\n',
                  'lib/dock.g.dart': numberedLines(40),
                  'lib/steer.dart': numberedLines(2),
                }),
              ], updated: mooringUpdated.add(const Duration(hours: 1)));

              expect(
                await bothSay(ReviewGroup.toReview),
                [ReviewGroup.toReview, ReviewGroup.toReview],
              );
            },
          );
        },
      );

      group(
        'Given tove\'s open PR #11, which writes lib/dock.dart\'s one line anew, its review opened with `ruddr review open`, its card waiting on you, '
        'and the server started again since,',
        () {
          late HarborPulls harbor;
          late PullCards cards;

          setUp(() async {
            harbor = await harborPulls(sessionBuilder);
            await harbor.put([
              mooring({'lib/dock.dart': 'moor\n'}),
            ], updated: mooringUpdated);
            cards = await PullCards.open(harbor);
            await until(
              () async =>
                  (await Review.db.findFirstRow(
                    sessionBuilder.build(),
                    where: (t) => t.pageId.equals(cards.pageId),
                  ))?.card?.group ==
                  ReviewGroup.waitingOnYou,
              what: 'the card kept as it waits on you',
            );
            await harbor.restart();
          });

          test(
            'when you open it, '
            'then its card stands under To review.',
            () async {
              await harbor.world.reviews.opened(cards.pageId);
              await cards.says(
                (card) => card.group != ReviewGroup.waitingOnYou,
                what: 'the card to wait on you no longer',
              );
              final card = await cards.card();

              expect(card.group, ReviewGroup.toReview);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
