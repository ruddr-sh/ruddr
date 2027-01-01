import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../github/support/harbor_pulls.dart';
import '../github/support/pull_shapes.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/mooring_review.dart' show mooringOpened, mooringUpdated;
import 'support/pull_cards.dart';

/// Three ask GitHub how a PR stands, a review open on a device, a list open on
/// one, and the reviews' cards, and their answers cross: what the card and the
/// list say is what was asked for last, never what came last (S1022). On a fake
/// GitHub with a made-up PR of a made-up harbor.
void main() {
  withServerpod(
    'GitHub\'s answers of one PR cross',
    (sessionBuilder, _) {
      /// PR #11's one check, "test", as it runs and once it passed.
      final running = checkRunShape('test', status: 'in_progress');
      final passed = checkRunShape(
        'test',
        conclusion: 'success',
        completed: DateTime.utc(2026, 12, 10, 9),
      );

      /// tove's open PR #11, whose one check is [check], under review in a chat,
      /// each PR read again every 200 ms (mechanics only).
      Future<PullCards> reviewed(Map<String, Object?> check) async {
        final harbor = await harborPulls(
          sessionBuilder,
          pullEvery: const Duration(milliseconds: 200),
        );
        await harbor.put([
          HarborPull(
            11,
            title: 'Moor the ferry',
            author: 'tove',
            association: 'CONTRIBUTOR',
            at: mooringOpened,
            runs: [check],
          ),
        ], updated: mooringUpdated);
        return PullCards.open(harbor);
      }

      /// What the card of [cards] says from now on, each time it's told, in
      /// order (mechanics only).
      List<String> saidBy(PullCards cards) {
        final said = <String>[];
        final told = cards.harbor.world.pages.moved.listen((pageId) async {
          if (pageId == cards.pageId) {
            said.add(standsLine((await cards.card()).pull));
          }
        });
        addTearDown(told.cancel);
        return said;
      }

      test(
        'Given PR #11 under review in a chat that a device shows, asked of GitHub for its card as its check ran, the answer on its way, '
        'when the check passes, a device opens the review and is told so, and the answer for the card comes after, '
        'then the card never says again that the check runs.',
        () async {
          final cards = await reviewed(running);
          final github = cards.harbor.github;
          final held = cards.harbor.holdGitHub();
          github
            ..holdsOnly = ((path) => path == '/graphql#PullCards')
            ..answersAsAsked = true;
          await cards.shows();
          await until(
            () => cards.questions.isNotEmpty,
            what: 'the card\'s question',
          );

          cards.harbor.putRuns(11, [
            passed,
          ], updated: DateTime.utc(2026, 12, 10, 9));
          final review = <ReviewEvent>[];
          final viewing = cards.harbor.world.reviews
              .get(cards.pageId)
              .listen(review.add);
          await until(
            () => review.any((event) => event.checks?.runningChecks == 0),
            what: 'the review\'s check passed',
          );
          await cards.says(
            (card) => card.pull?.move != null,
            what: 'whose move it is, by the review',
          );
          final said = saidBy(cards);
          held.complete();
          // The next of the card's questions comes once that answer was taken.
          await viewing.cancel();
          await cards.asked(1);
          said.add(standsLine((await cards.card()).pull));

          expect(
            said,
            everyElement('open · 1 of 1 checks done, 0 failed · No reviewer'),
          );
        },
      );

      test(
        'Given PR #11 under review in a chat, its repository\'s PRs asked of GitHub by a device as its check ran, the answer on its way as the device left them, '
        'when the check passes, a device that shows the chat is told so, and the list\'s answer comes after, '
        'then neither the card nor the list says again that the check runs.',
        () async {
          final cards = await reviewed(running);
          final harbor = cards.harbor;
          await harbor.readOnce();
          final held = harbor.holdGitHub();
          harbor.github
            ..holdsOnly = ((path) => path == '/graphql#PullChecks')
            ..answersAsAsked = true;
          final leaving = harbor.world.reviews
              .pullRequests(harbor.projectId)
              .listen((_) {});
          await until(
            () => harbor.github.questions('PullChecks').isNotEmpty,
            what: 'the list\'s question',
          );
          await leaving.cancel();

          harbor.putRuns(11, [passed], updated: DateTime.utc(2026, 12, 10, 9));
          await cards.shows();
          await cards.says(
            (card) => card.pull?.runningChecks == 0,
            what: 'the card\'s check passed',
          );
          final said = saidBy(cards);
          held.complete();
          // Read again after that answer was taken.
          final list = await harbor.watch();
          said.add(standsLine((await cards.card()).pull));

          expect(
            [
              ...said,
              for (final row in rowsTold(list))
                '${row.checks - row.runningChecks} of ${row.checks}',
            ],
            everyElement(contains('1 of 1')),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Each row that [events] told, in order, the snapshots' first to last.
List<PullRequestRow> rowsTold(List<PullRequestEvent> events) => [
  for (final event in events) ...[...?event.rows, ?event.row],
];
