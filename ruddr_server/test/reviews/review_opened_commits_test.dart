import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review you open from the app (S155: a call in your voice) follows its
/// branch as one opened any other way: each commit that lands comes into
/// its chat as it lands, as a reload reads it (review.md, Commits as they
/// land).
void main() {
  withServerpod(
    'A review you opened, as commits land',
    (
      sessionBuilder,
      endpoints,
    ) {
      group(
        'Given the review of the branch "picker", whose commit "feat: Draw picker" adds lib/picker.dart, opened by you on a coordinator\'s chat you watch,',
        () {
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;
          late List<ChatEvent> chatEvents;
          late List<ReviewEvent> reviewEvents;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              hold: Duration.zero,
            );
            RuddrServices.decisions = world.decisions;
            addTearDown(() => RuddrServices.decisions = null);
            repository = await gitRepository(name: 'app');
            await commitChanges(
              repository,
              'feat: Draw picker',
              branch: 'picker',
              at: '2026-11-15T09:00:00Z',
              files: {'lib/picker.dart': 'first\n'},
            );
            coordinator = await world.coordinatorInRepository(repository);
            chatEvents = [];
            final watching = world.streams
                .watch(coordinator.chatId)
                .listen(chatEvents.add);
            addTearDown(watching.cancel);
            await until(
              () =>
                  chatEvents.any((event) => event.kind == ChatEventKind.resync),
            );
            final page = await endpoints.reviews.open(
              sessionBuilder,
              coordinator.chatId,
            );
            reviewEvents = await world.reviewViewing(page.id!);
          });

          group(
            'when a commit "fix: Name picker" lands on it, and the review reports its new head,',
            () {
              late List<String?> live;
              late List<String?> reloaded;

              setUpAll(() async {
                final next = await commitChanges(
                  repository,
                  'fix: Name picker',
                  branch: 'picker',
                  at: '2026-11-15T10:00:00Z',
                  files: {'lib/picker.dart': 'renamed\n'},
                );
                await until(
                  () => reviewEvents.any(
                    (event) =>
                        event.kind == ReviewEventKind.head &&
                        event.view?.head == next,
                  ),
                );
                final page = await world.streams.page(coordinator.chatId);
                await pumpEventQueue();
                live = [
                  for (final event in chatEvents)
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.pageEntry?.kind == PageEntryKind.commit)
                        item.pageEntry!.text,
                ];
                reloaded = [
                  for (final item in page.items)
                    if (item.pageEntry?.kind == PageEntryKind.commit)
                      item.pageEntry!.text,
                ];
              });

              test(
                'then the chat you watch is told its line "fix: Name picker", as a reload reads it.',
                () {
                  expect(
                    [live, reloaded],
                    [
                      ['fix: Name picker'],
                      ['fix: Name picker'],
                    ],
                  );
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
