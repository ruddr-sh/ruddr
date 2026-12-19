import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// Since your review (S115; review.md, Built in Ruddr): the commits since
/// the head you last looked at, none before your first Seen; Seen moves it
/// to the head.
void main() {
  withServerpod('Since your review', (sessionBuilder, _) {
    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", read by the app,',
      () {
        late DecisionWorld world;
        late String repository;
        late int pageId;
        late List<ReviewEvent> events;

        /// Lands a commit of [message] on the branch, changing a line of
        /// lib/picker.dart, and waits for the app to be told the review at
        /// its new head; returns its hash.
        Future<String> landCommit(String message) async {
          final fix = await commitChanges(
            repository,
            message,
            branch: 'picker',
            at: '2026-11-15T10:00:00Z',
            files: {
              'lib/picker.dart': numberedLines(3, replaced: {2: 'named 2'}),
            },
          );
          await until(
            () => events.any(
              (event) =>
                  event.kind == ReviewEventKind.head && event.view!.head == fix,
            ),
          );
          return fix;
        }

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
          );
          repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final first = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(first.chatId)).id!;
          events = await world.reviewViewing(pageId);
        });

        test(
          'when a commit "fix: Name the picker" lands before your first Seen, '
          'then nothing is since your review.',
          () async {
            await landCommit('fix: Name the picker');

            expect(events.last.state!.since, isEmpty);
          },
        );

        group(
          'and your Seen at its head, then a commit "fix: Name the picker" since,',
          () {
            late String fix;

            setUp(() async {
              final told = events.length;
              await world.reviews.seen(pageId);
              await until(() => events.length > told);
              fix = await landCommit('fix: Name the picker');
            });

            test(
              'when the app reads the review again, '
              'then that commit alone is since your review.',
              () async {
                final again = await world.reviewViewing(pageId);

                expect(again.first.state!.since, [fix]);
              },
            );

            test(
              'when you say Seen, '
              'then nothing is since your review, the head the one you looked at.',
              () async {
                await world.reviews.seen(pageId);
                await until(
                  () => events.last.state?.seenHead == fix,
                  what: 'the review telling your Seen at its head',
                );
                final state = events.last.state!;

                expect([state.since, state.seenHead], [isEmpty, fix]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
