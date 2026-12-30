import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/noted_reads.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review reads the force pushes of the folders it shows alone (S859): a
/// team's keeps those of each unit it ever had, by the thousand, and shows
/// the open ones'.
void main() {
  final reads = NotedReads();

  withServerpod(
    'A review\'s force pushes',
    (sessionBuilder, _) {
      group(
        'Given the review of the branch "picker", twenty force pushes kept of folders that left it, and the server started again,',
        () {
          late DecisionWorld world;
          late String repository;
          late int pageId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => DateTime.utc(2026, 11, 25, 10),
            );
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw the picker',
              branch: 'picker',
              at: '2026-11-25T09:00:00Z',
              files: {'lib/picker.dart': numberedLines(2)},
            );
            final chat = await world.coordinatorInRepository(repository);
            pageId = (await world.reviews.openForChat(chat.chatId)).id!;
            await ReviewPush.db.insert(sessionBuilder.build(), [
              for (var n = 1; n <= 20; n++)
                ReviewPush(
                  pageId: pageId,
                  folder: 'S$n',
                  at: DateTime.utc(2026, 11, 24, 10, n),
                  was: 'a' * 40,
                  head: 'b' * 40,
                  replaced: const [],
                ),
            ]);
            await world.restart();
          });

          group(
            'when the app opens it, and its branch is then moved to another commit over main,',
            () {
              late List<ReviewEvent> events;
              late String moved;
              late int read;

              setUpAll(() async {
                reads.clear();
                events = await world.reviewViewing(pageId);
                await until(
                  () => events.any((event) => event.view != null),
                  what: 'the review\'s view',
                );
                moved = await gitIn(repository, [
                  'commit-tree',
                  'picker^{tree}',
                  '-p',
                  'main',
                  '-m',
                  'feat: Draw the picker again',
                ], at: '2026-11-25T09:30:00Z');
                await gitIn(repository, ['reset', '-q', '--hard', moved]);
                await until(
                  () => events.any((event) => event.view?.head == moved),
                  what: 'the review at its new head',
                );
                read = reads.of<ReviewPush>();
              });

              test('then its History holds that push alone.', () {
                final view = events
                    .lastWhere((event) => event.view?.head == moved)
                    .view!;

                expect(view.pushes!.map((push) => push.head), [moved]);
              });

              test('then none of the others\' was read.', () {
                expect(read, 0);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
    databaseInterceptor: (_, database) => reads.under(database),
  );
}
