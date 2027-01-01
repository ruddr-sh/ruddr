import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/pull_cards.dart' show onWire;
import 'support/pull_on_github.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';

/// A PR's review that closes with its PR keeps, on its card in the chat and on
/// its row in Work, the commits, the files and the lines it had as it closed,
/// though it reads no code any more (S1022; review-card/p1 A); open again, it
/// reads them anew. On a fake GitHub with a made-up PR.
void main() {
  withServerpod(
    'A closed PR\'s card',
    (sessionBuilder, _) {
      /// PR acme/rocket-sled#7 by sled-maker, whose two commits change two of
      /// lib/sled.dart's lines, read again every 200 ms, under review in a
      /// coordinator's chat, its card in (mechanics only).
      Future<PullOnGitHub> brakesReviewed() async {
        final pull = await pullOnGitHub(
          sessionBuilder,
          author: 'sled-maker',
          description: 'Softer brakes for the hill.',
          commits: [
            (message: 'feat: Tune the brakes', lines: {2: 'brakes 2'}),
            (message: 'feat: Tune them again', lines: {4: 'brakes 4'}),
          ],
          pullEvery: const Duration(milliseconds: 200),
          typesNotes: true,
        );
        await pull.open();
        await until(
          () async =>
              (await pull.world.reviews.cardOf(pull.pageId))?.size != null,
          what: 'its card',
        );
        return pull;
      }

      /// The card of [pull]'s review, once it says that the PR [state].
      Future<ChatReview> cardOnce(
        PullOnGitHub pull,
        PullRequestState state,
      ) async {
        ChatReview? card;
        await until(() async {
          card = await pull.world.reviews.cardOf(pull.pageId);
          return card?.pull?.state == state;
        }, what: 'the card to say ${state.name}');
        return card!;
      }

      /// What [card] says of the code, and of the PR.
      List<Object?> saidOn(ChatReview card) => [
        card.pull?.state,
        card.commits,
        card.files,
        (card.size?.files, card.size?.added, card.size?.removed),
      ];

      group(
        'Given PR #7\'s review, of two commits that change two lines of one file, your note on its first line answered, its project\'s Work open on a device, '
        'and the PR merged on GitHub,',
        () {
          late PullOnGitHub pull;
          late List<WorkEvent> work;
          late ChatReview card;

          setUp(() async {
            pull = await brakesReviewed();
            final pages = pull.world.pages;
            await pages.note(
              pull.pageId,
              version: 0,
              path: 'lib/sled.dart:1',
              element: '',
              address: pull.head,
              text: 'Why not here?',
            );
            await pages.sendNotes(pull.pageId);
            await pages.reply(
              pull.first.token,
              '${PullOnGitHub.topic}/n1',
              'It holds the runners.',
            );
            work = await followingWork(
              pull.world.reviews.work(pull.world.projectOf(pull.first)),
            );
            pull.closeOnGitHub(at: DateTime.utc(2026, 12, 30, 9), merged: true);
            card = await cardOnce(pull, PullRequestState.merged);
            await until(
              () => rowsHeld(work)['pr:${pull.pageId}']?.closed != null,
              what: 'its row closed',
            );
          });

          test(
            'when its card is read, '
            'then it says merged, with its two commits, its file and its lines.',
            () {
              expect(saidOn(card), [
                PullRequestState.merged,
                2,
                1,
                (1, 2, 2),
              ]);
            },
          );

          test(
            'when its row in Work is read, '
            'then it stands under Reviewed, merged, with its file and its lines.',
            () {
              final row = rowsHeld(work)['pr:${pull.pageId}']!;

              expect(
                [
                  row.group,
                  row.closed,
                  row.pull?.state,
                  (row.files, row.added, row.removed),
                ],
                [
                  ReviewGroup.reviewed,
                  ReviewClose.merged,
                  PullRequestState.merged,
                  (1, 2, 2),
                ],
              );
            },
          );

          test(
            'when the server starts again, and a device opens the review, '
            'then its card says what it said.',
            () async {
              await pull.world.restart();
              final started = await pull.world.reviews.cardOf(pull.pageId);
              await untilDone(
                pull.world.reviews.get(pull.pageId).first,
                'the review opened',
              );
              final opened = await pull.world.reviews.cardOf(pull.pageId);

              expect(
                [onWire(started), onWire(opened)],
                everyElement(onWire(card)),
              );
            },
          );

          test(
            'when its agent opens it again, a third commit pushed to the PR\'s branch since, '
            'then its card reads them anew, three commits and three lines of its file, and still says merged.',
            () async {
              final third = await commitChanges(
                pull.checkout,
                'feat: Tune them once more',
                branch: 'brakes',
                at: '2026-12-30T10:00:00Z',
                files: {
                  'lib/sled.dart': numberedLines(
                    5,
                    replaced: {2: 'brakes 2', 4: 'brakes 4', 5: 'brakes 5'},
                  ),
                },
              );
              await pushTo(
                pull.checkout,
                pull.bare,
                third,
                'refs/pull/7/head',
              );
              pull.closeOnGitHub(
                at: DateTime.utc(2026, 12, 30, 9),
                merged: true,
                head: third,
              );
              await pull.world.reviews.openFor(
                pull.first.token,
                PullOnGitHub.url,
              );
              await until(
                () async =>
                    (await pull.world.reviews.cardOf(pull.pageId))?.commits ==
                    3,
                what: 'the third commit on the card',
              );
              final again = (await pull.world.reviews.cardOf(pull.pageId))!;

              expect(saidOn(again), [
                PullRequestState.merged,
                3,
                1,
                (1, 3, 3),
              ]);
            },
          );
        },
      );

      test(
        'Given PR #7\'s review, with no note of yours, '
        'when the PR closes on GitHub, unmerged, its page dropped from its chat, '
        'then its card says closed, with its two commits, its file and its lines.',
        () async {
          final pull = await brakesReviewed();

          pull.closeOnGitHub(at: DateTime.utc(2026, 12, 30, 9), merged: false);
          final card = await cardOnce(pull, PullRequestState.closed);

          expect(saidOn(card), [
            PullRequestState.closed,
            2,
            1,
            (1, 2, 2),
          ]);
        },
      );

      test(
        'Given PR #7\'s review, closed by a version before S1022, which kept no commit, no file and nothing of the PR on its card, '
        'when its card is read, '
        'then it says merged, and nothing of its size.',
        () async {
          final pull = await brakesReviewed();
          await pull.world.stopDecisions();
          final session = sessionBuilder.build();
          final row = (await Review.db.findFirstRow(
            session,
            where: (t) => t.pageId.equals(pull.pageId),
          ))!;
          await Review.db.updateRow(
            session,
            row.copyWith(
              closed: ReviewClose.merged,
              card: ChatReview(
                source: ReviewSource.pr,
                title: row.title,
                branch: row.branch,
                baseBranch: row.baseBranch,
                head: row.head,
                folders: 0,
                files: 0,
                units: 0,
                commits: 0,
              ),
              cardEnds: '',
            ),
          );
          await pull.world.restart();

          final card = (await pull.world.reviews.cardOf(pull.pageId))!;

          expect(
            [card.pull?.state, card.commits, card.size],
            [PullRequestState.merged, 0, null],
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
