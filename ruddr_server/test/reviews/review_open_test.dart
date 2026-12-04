import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// `ruddr review open` (S115; review.md, Built in Ruddr): an agent opens
/// the review of its work on its own chat, as `ruddr page open` opens a
/// page and prints its topic; opening it again brings it back. Each chat's
/// work is its own review (S130): another chat in the same folder opens
/// its own, under the next free topic. A review is a page with no file:
/// it takes no publish, and its topic no page of a file.
void main() {
  withServerpod('A review opened by its agent', (sessionBuilder, _) {
    group(
      'Given a coordinator "first" on the branch "picker", one commit beyond main, "feat: Draw the picker",',
      () {
        late DecisionWorld world;
        late String repository;
        late Teammate first;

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
          first = await world.coordinatorInRepository(repository);
        });

        test(
          'when its agent runs `ruddr review open`, '
          'then it prints the review\'s topic, and its chat holds the review.',
          () async {
            final line = await world.reviews.openFor(first.token, null);
            final pages = await world.pageRowsOf(first);

            expect(
              [
                line,
                [
                  for (final page in pages)
                    (page.topic, page.kind, page.chatId),
                ],
              ],
              [
                'review-picker · review · close it with ruddr review close review-picker once its work is done',
                [('review-picker', PageKind.review, first.chatId)],
              ],
            );
          },
        );

        group('and its review open on its chat,', () {
          setUp(() async {
            await world.reviews.openFor(first.token, null);
          });

          test(
            'when its agent runs `ruddr review open` again, '
            'then it prints the same topic, and its chat still holds the one review.',
            () async {
              final line = await world.reviews.openFor(first.token, null);
              final pages = await world.pageRowsOf(first);

              expect(
                [
                  line,
                  [for (final page in pages) page.chatId],
                ],
                [
                  'review-picker · review · close it with ruddr review close review-picker once its work is done',
                  [first.chatId],
                ],
              );
            },
          );

          test(
            'when a second coordinator in its folder runs `ruddr review open`, '
            'then it prints a review of its own, review-picker-2, and each chat holds its own.',
            () async {
              final second = await world.coordinatorBeside(first);
              final line = await world.reviews.openFor(second.token, null);
              final pages = await world.pageRowsOf(first);

              expect(
                [
                  line,
                  [for (final page in pages) (page.topic, page.chatId)],
                ],
                [
                  'review-picker-2 · review · close it with ruddr review close review-picker-2 once its work is done',
                  [
                    ('review-picker', first.chatId),
                    ('review-picker-2', second.chatId),
                  ],
                ],
              );
            },
          );

          test(
            'when its agent runs `ruddr page publish review-picker`, '
            'then it is refused: a review has no versions.',
            () async {
              final refused = await failureOf(
                () => world.pages.publish(first.token, topic: 'review-picker'),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'review-picker is a review: it has no versions to publish; '
                  'answer its notes with `ruddr note reply`',
                ),
              );
            },
          );

          test(
            'when its agent runs `ruddr page open` of a file on the topic "review-picker", '
            'then it is refused: the topic is the review\'s.',
            () async {
              await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
              final refused = await failureOf(
                () => world.pages.open(
                  first.token,
                  file: '$repository/design/index.html',
                  topic: 'review-picker',
                ),
              );

              expect(
                refused,
                agentError(
                  AgentErrorKind.invalid,
                  'review-picker\'s page is a review: one topic has one page',
                ),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
