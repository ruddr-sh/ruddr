import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';
import 'support/work_events.dart';
import '../support/sessions.dart';

/// A review's ask waits on you until you open it (A199): the app since A199
/// follows a review telling your open apart, as its chat's preview or its
/// card reading it ahead follow it, and tells your open with
/// `reviews.opened` once its pane shows. An app before A199 sends no word
/// of it, and its follow is your open, as before (S130).
void main() {
  withServerpod('A review\'s open', (sessionBuilder, endpoints) {
    /// Follows review [pageId] through `reviews.get`, as a device does,
    /// [tellsOpened] as its app sends it, until the test ends: its snapshot
    /// waited for.
    Future<void> follow(int pageId, bool? tellsOpened) async {
      final events = <ReviewEvent>[];
      final watch = endpoints.reviews
          .get(asOwner(sessionBuilder), pageId, tellsOpened)
          .listen(events.add);
      addTearDown(watch.cancel);
      await until(() => events.isNotEmpty);
    }

    /// [chat]'s row of its project's work, as [work] told it last.
    WorkRow rowIn(List<WorkEvent> work, Teammate chat) =>
        rowsHeld(work).values.singleWhere((row) => row.chatId == chat.chatId);

    /// [chat]'s row of its project's work, as Work reads it once a device
    /// follows it, first since none did: each row read again, that reading
    /// waited for (S159).
    Future<WorkRow> workRowOf(DecisionWorld world, Teammate chat) async =>
        rowIn(
          await followingWork(world.reviews.work(world.projectOf(chat))),
          chat,
        );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, whose agent ran `ruddr review open` at 10:00,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;
        late DateTime clock;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 15, 10);
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            now: () => clock,
          );
          RuddrServices.decisions = world.decisions;
          addTearDown(() => RuddrServices.decisions = null);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(coordinator.token, null);
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
        });

        test(
          "when the app follows its review telling your open apart, as its chat's preview does, "
          'then its row in Work still waits on you as its agent asked.',
          () async {
            await follow(pageId, true);
            final row = await workRowOf(world, coordinator);

            expect(
              (group: row.group, waits: row.waits),
              (group: ReviewGroup.waitingOnYou, waits: WorkWaits.ask),
            );
          },
        );

        group('and Work followed, its row waiting on you as its agent asked,', () {
          late List<WorkEvent> work;

          setUp(() async {
            work = await followingWork(
              world.reviews.work(world.projectOf(coordinator)),
            );
          });

          test(
            'when the app follows its review telling your open apart, and tells you opened it, '
            'then its row in Work moves to To review, waiting on you for nothing.',
            () async {
              await follow(pageId, true);
              await endpoints.reviews.opened(asOwner(sessionBuilder), pageId);
              await until(
                () => rowIn(work, coordinator).waits != WorkWaits.ask,
                within: const Duration(seconds: 30),
              );
              final row = rowIn(work, coordinator);

              expect(
                (group: row.group, waits: row.waits),
                (group: ReviewGroup.toReview, waits: null),
              );
            },
          );

          test(
            'when an app before A199 follows its review, sending no word of your open, '
            'then its row in Work moves to To review, waiting on you for nothing, as before.',
            () async {
              await follow(pageId, null);
              await until(
                () => rowIn(work, coordinator).waits != WorkWaits.ask,
                within: const Duration(seconds: 30),
              );
              final row = rowIn(work, coordinator);

              expect(
                (group: row.group, waits: row.waits),
                (group: ReviewGroup.toReview, waits: null),
              );
            },
          );
        });

        group(
          'and the app following its review telling your open apart, which told you opened it at 10:00,',
          () {
            setUp(() async {
              await follow(pageId, true);
              await endpoints.reviews.opened(asOwner(sessionBuilder), pageId);
            });

            test(
              'when its agent runs `ruddr review open` again at 10:05, '
              'then its row in Work waits on you as its agent asked.',
              () async {
                clock = DateTime.utc(2026, 11, 15, 10, 5);
                await world.reviews.openFor(coordinator.token, null);
                final row = await workRowOf(world, coordinator);

                expect(
                  (group: row.group, waits: row.waits),
                  (group: ReviewGroup.waitingOnYou, waits: WorkWaits.ask),
                );
              },
            );
          },
        );

        group('and an app before A199 following its review,', () {
          setUp(() async {
            await follow(pageId, null);
          });

          test(
            'when its agent runs `ruddr review open` again at 10:05, '
            'then its row in Work waits on you for nothing, as the app holds it open, as before.',
            () async {
              clock = DateTime.utc(2026, 11, 15, 10, 5);
              await world.reviews.openFor(coordinator.token, null);
              final row = await workRowOf(world, coordinator);

              expect(
                (group: row.group, waits: row.waits),
                (group: ReviewGroup.toReview, waits: null),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
