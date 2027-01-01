import 'package:hc_client/hc_client.dart' show HcGateway;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/review_repos.dart';

/// A review's page says why it waits on you, and since when (A188), as its
/// row in Code's Work does (S130): its agent asked you to look since you
/// last opened it, from its ask, or a note's answer is one you haven't
/// read, from that answer. The pages' stream tells it again as it moves, so
/// a chat's row in the app counts it, and a restart reads it back.
void main() {
  withServerpod('A review\'s page waiting on you', (sessionBuilder, _) {
    /// The latest row of page [pageId] [events] told.
    Page? latestOf(List<PageEvent> events, int pageId) => [
      for (final event in events)
        if (event.kind == PageEventKind.snapshot)
          ...event.pages!.where((page) => page.id == pageId)
        else if (event.page case final page? when page.id == pageId)
          page,
    ].lastOrNull;

    /// Follows the pages as the app does, until the test ends: what they
    /// told, their snapshot first, waited for.
    Future<List<PageEvent>> followingPages(DecisionWorld world) async {
      final events = <PageEvent>[];
      final subscription = world.pages.watch().listen(events.add);
      addTearDown(subscription.cancel);
      await until(() => events.isNotEmpty);
      return events;
    }

    /// Why page [pageId] waits on you, and since when, as [events] last
    /// told it.
    (WorkWaits?, DateTime?) waitsOf(List<PageEvent> events, int pageId) {
      final page = latestOf(events, pageId)!;
      return (page.waits, page.waitsSince?.toUtc());
    }

    /// The decisions of a server of its own on [world]'s rows, started as the
    /// server starts: before its agents read their chats, its hc out of reach,
    /// and what follows git not set off yet.
    Future<DecisionService> startedAsServer(DecisionWorld world) async {
      final gateway = HcGateway(socketPath: '${world.directory}/offline.sock');
      final agents = AgentService(
        gateway: gateway,
        hooksDirectory: '${world.directory}/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
      );
      addTearDown(gateway.stop);
      addTearDown(agents.close);
      final decisions = DecisionService(
        directory: world.directory,
        withSession: <T>(action) => action(sessionBuilder.build()),
        team: world.chats.team,
        agents: agents,
        environment: scratchGit,
      );
      addTearDown(decisions.close);
      await decisions.start();
      await agents.start();
      return decisions;
    }

    group(
      "Given a coordinator on the branch \"picker\", one commit beyond main, whose review you opened at 10:00 holding your notes \"Why a picker?\" on lib/picker.dart's line 1 and \"Why three lines?\" on its line 2, its agent's answers to them at 10:05 and 10:10, which you haven't read, "
      'and the app following the pages,',
      () {
        late DecisionWorld world;
        late int pageId;
        late String first;
        late String second;
        late List<PageEvent> events;
        late DateTime clock;
        late Teammate coordinator;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 15, 10);
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            now: () => clock,
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          coordinator = await world.coordinatorInRepository(repository);
          pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
          await world.reviewViewing(pageId);
          first = (await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:1',
            element: '',
            text: 'Why a picker?',
          )).id!;
          second = (await world.pages.note(
            pageId,
            version: 0,
            path: 'lib/picker.dart:2',
            element: '',
            text: 'Why three lines?',
          )).id!;
          clock = DateTime.utc(2026, 11, 15, 10, 5);
          await world.pages.reply(
            coordinator.token,
            'review-picker/$first',
            'It holds the choice.',
          );
          clock = DateTime.utc(2026, 11, 15, 10, 10);
          await world.pages.reply(
            coordinator.token,
            'review-picker/$second',
            'One for each choice.',
          );
          events = await followingPages(world);
          await until(
            () => latestOf(events, pageId)?.waits != null,
            within: const Duration(seconds: 30),
          );
        });

        test(
          'when you look at its page, '
          'then it waits on you for their answers, since the first, at 10:05.',
          () {
            expect(
              waitsOf(events, pageId),
              (WorkWaits.answer, DateTime.utc(2026, 11, 15, 10, 5)),
            );
          },
        );

        test(
          'when you read the first answer, '
          'then its page still waits on you for the second, since 10:10.',
          () async {
            await world.pages.read(pageId, first);
            await until(
              () =>
                  latestOf(events, pageId)?.waitsSince?.toUtc() !=
                  DateTime.utc(2026, 11, 15, 10, 5),
              within: const Duration(seconds: 30),
            );

            expect(
              waitsOf(events, pageId),
              (WorkWaits.answer, DateTime.utc(2026, 11, 15, 10, 10)),
            );
          },
        );

        test(
          'when you read both answers, '
          'then its page waits on you for nothing.',
          () async {
            await world.pages.read(pageId, first);
            await world.pages.read(pageId, second);
            await until(
              () => latestOf(events, pageId)?.waits != WorkWaits.answer,
              within: const Duration(seconds: 30),
            );

            expect(waitsOf(events, pageId), (null, null));
          },
        );

        test(
          'when you resolve both notes without reading their answers, '
          'then its page waits on you for nothing.',
          () async {
            await world.pages.resolveYours(pageId, first);
            await world.pages.resolveYours(pageId, second);
            await until(
              () => latestOf(events, pageId)?.waits != WorkWaits.answer,
              within: const Duration(seconds: 30),
            );

            expect(waitsOf(events, pageId), (null, null));
          },
        );

        test(
          'when you resolve both notes without reading their answers and the server starts again, '
          "then the app's first row of its page waits on you for nothing.",
          () async {
            await world.pages.resolveYours(pageId, first);
            await world.pages.resolveYours(pageId, second);
            await world.restart();
            final again = await followingPages(world);

            expect(waitsOf(again, pageId), (null, null));
          },
        );

        test(
          'when you resolve both notes without reading their answers and its agent answers the first again at 10:15, '
          'then its page waits on you for that answer, since 10:15.',
          () async {
            await world.pages.resolveYours(pageId, first);
            await world.pages.resolveYours(pageId, second);
            clock = DateTime.utc(2026, 11, 15, 10, 15);
            await world.pages.reply(
              coordinator.token,
              'review-picker/$first',
              'It still holds the choice.',
            );
            await until(
              () =>
                  latestOf(events, pageId)?.waitsSince?.toUtc() ==
                  DateTime.utc(2026, 11, 15, 10, 15),
              within: const Duration(seconds: 30),
            );

            expect(
              waitsOf(events, pageId),
              (WorkWaits.answer, DateTime.utc(2026, 11, 15, 10, 15)),
            );
          },
        );

        test(
          'when the server starts again, '
          "then the app's first row of its page still waits on you for their answers, since 10:05.",
          () async {
            await world.restart();
            final again = await followingPages(world);

            expect(
              waitsOf(again, pageId),
              (WorkWaits.answer, DateTime.utc(2026, 11, 15, 10, 5)),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, whose agent ran `ruddr review open` at 10:00, '
      'and the app following the pages,',
      () {
        late DecisionWorld world;
        late int pageId;
        late List<PageEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            now: () => DateTime.utc(2026, 11, 15, 10),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(coordinator.token, null);
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          events = await followingPages(world);
          await until(
            () => latestOf(events, pageId)?.waits != null,
            within: const Duration(seconds: 30),
          );
        });

        test(
          'when you look at its page, '
          'then it waits on you as its agent asked, since 10:00.',
          () {
            expect(
              waitsOf(events, pageId),
              (WorkWaits.ask, DateTime.utc(2026, 11, 15, 10)),
            );
          },
        );

        test(
          'when you open its review, '
          'then its page waits on you for nothing.',
          () async {
            await world.reviewViewing(pageId);
            await until(
              () => latestOf(events, pageId)?.waits != WorkWaits.ask,
              within: const Duration(seconds: 30),
            );

            expect(waitsOf(events, pageId), (null, null));
          },
        );
      },
    );

    test(
      'Given a coordinator on the branch "picker", one commit beyond main, with a member "implementer" in its team, whose agent ran `ruddr review open` at 10:00 on its own branch, '
      'when the server starts again, '
      "then the app's first row of the member's review waits on you for nothing, as Work lists no row of a member's.",
      () async {
        final world = await DecisionWorld.start(
          sessionBuilder,
          typesNotes: true,
          roles: await teamRoles(),
          now: () => DateTime.utc(2026, 11, 15, 10),
        );
        final repository = await gitRepository(name: 'app');
        await commitChanges(
          repository,
          'feat: Draw the picker',
          branch: 'picker',
          at: '2026-11-15T09:00:00Z',
          files: {'lib/picker.dart': numberedLines(3)},
        );
        final coordinator = await world.coordinatorInRepository(repository);
        final member = await startIn(
          world.chats,
          coordinator,
          'implementer',
          name: 'implementer',
        );
        await world.reviews.openFor(member.token, null);
        final pageId = (await world.pageRowsOf(member)).single.id!;

        await world.restart();
        final again = await followingPages(world);

        expect(waitsOf(again, pageId), (null, null));
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, whose agent ran `ruddr review open` at 10:00, its review waiting on you, '
      'and the server stopped,',
      () {
        late DecisionWorld world;
        late int pageId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            now: () => DateTime.utc(2026, 11, 15, 10),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(coordinator.token, null);
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          final events = await followingPages(world);
          await until(
            () => latestOf(events, pageId)?.waits == WorkWaits.ask,
            within: const Duration(seconds: 30),
          );
          await world.decisions.close();
        });

        test(
          'when the server starts again, its decisions before its agents read their chats, as it starts, '
          "then the app's first row of its page waits on you as its agent asked, since 10:00.",
          () async {
            final decisions = await startedAsServer(world);
            final first = await untilDone(
              decisions.pages.watch().first,
              'the app\'s first row of each page',
            );

            final page = first.pages!.singleWhere((page) => page.id == pageId);
            expect(
              (page.waits, page.waitsSince?.toUtc()),
              (WorkWaits.ask, DateTime.utc(2026, 11, 15, 10)),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, whose agent ran `ruddr review open`, its review opened by you since, its file unmarked, and its card kept as it was before that, waiting on you, as a stop between the two leaves it, '
      'and the server stopped,',
      () {
        late DecisionWorld world;
        late int pageId;

        /// The review's row as the database has it.
        Future<Review> kept() async => (await Review.db.findFirstRow(
          sessionBuilder.build(),
          where: (t) => t.pageId.equals(pageId),
        ))!;

        setUp(() async {
          world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(coordinator.token, null);
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          await world.reviews.opened(pageId);
          await until(
            () async => (await kept()).card?.group == ReviewGroup.toReview,
            what: 'the card kept as it stands',
          );
          await world.decisions.close();
          final row = await kept();
          await Review.db.updateRow(
            sessionBuilder.build(),
            row.copyWith(
              card: row.card!.copyWith(group: ReviewGroup.waitingOnYou),
            ),
            columns: (t) => [t.card],
          );
        });

        test(
          'when the server starts again, its decisions before its agents read their chats, and sets off what follows git once each page was summed with them, '
          'then the review\'s card comes to stand under To review.',
          () async {
            final decisions = await startedAsServer(world);
            await untilDone(
              decisions.pages.watch().first,
              'each page summed with the chats read',
            );
            await decisions.follow();
            Future<ReviewGroup?> stands() async =>
                (await decisions.reviews.cardOf(pageId))?.group;
            await until(
              () async => await stands() != ReviewGroup.waitingOnYou,
              what: 'the card to wait on you no longer',
            );
            final group = await stands();

            expect(group, ReviewGroup.toReview);
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, whose agent ran `ruddr review open` at 10:00, with a member "implementer" in its team since, the server started again, '
      'and the app following the pages,',
      () {
        late DecisionWorld world;
        late Teammate member;
        late int pageId;
        late List<PageEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
            now: () => DateTime.utc(2026, 11, 15, 10),
          );
          final repository = await gitRepository(name: 'app');
          await commitChanges(
            repository,
            'feat: Draw the picker',
            branch: 'picker',
            at: '2026-11-15T09:00:00Z',
            files: {'lib/picker.dart': numberedLines(3)},
          );
          final coordinator = await world.coordinatorInRepository(repository);
          await world.reviews.openFor(coordinator.token, null);
          pageId = (await world.pageRowsOf(coordinator)).single.id!;
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          await world.restart();
          events = await followingPages(world);
        });

        test(
          'when its member detaches from its team, '
          'then its review waits on you again as its agent asked, since 10:00, as Work lists its row again.',
          () async {
            await world.chats.agents.detach(member.chatId);
            await until(
              () => latestOf(events, pageId)?.waits != null,
              within: const Duration(seconds: 30),
            );

            expect(
              waitsOf(events, pageId),
              (WorkWaits.ask, DateTime.utc(2026, 11, 15, 10)),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator on the branch "picker", one commit beyond main, alone, whose agent ran `ruddr review open` at 10:00, its review waiting on you, '
      'and the app following the pages,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;
        late List<PageEvent> events;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
            now: () => DateTime.utc(2026, 11, 15, 10),
          );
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
          events = await followingPages(world);
          await until(
            () => latestOf(events, pageId)?.waits == WorkWaits.ask,
            within: const Duration(seconds: 30),
          );
        });

        test(
          'when a member "implementer" starts in its team, '
          "then its review waits on you for nothing, as Work lists its team's row in its place.",
          () async {
            await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await until(
              () => latestOf(events, pageId)?.waits != WorkWaits.ask,
              within: const Duration(seconds: 30),
            );

            expect(waitsOf(events, pageId), (null, null));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
