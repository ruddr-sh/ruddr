import 'dart:async';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A chat's pages are events for you on its row (S89, S211;
/// ChatListRow.newsAt and forYouAt): one opened on it, its own or moved to
/// it, published as a new version or brought back, and its agent's reply
/// to your note, each moving its news with it. Your note leaves both.
void main() {
  withServerpod(
    'A chat\'s pages as its news',
    (sessionBuilder, _) {
      /// [caller]'s chat's row in [world] now.
      ChatListRow rowOf(DecisionWorld world, Teammate caller) =>
          world.chats.list.rowOf(caller.chatId)!;

      /// Each news time and event time chat [chatId]'s row on a rail of
      /// [list] says, as that rail watches from now: the row's first, then
      /// each change of either.
      Future<List<(DateTime?, DateTime?)>> timesSeenBy(
        ChatList list,
        int chatId,
      ) async {
        final ready = Completer<void>();
        final times = <(DateTime?, DateTime?)>[];
        final watching = list.watchList().listen((event) {
          for (final row in [...?event.rows, ?event.row]) {
            if (row.chatId != chatId) continue;
            final seen = (row.newsAt, row.forYouAt);
            if (times.isEmpty || times.last != seen) times.add(seen);
            if (!ready.isCompleted) ready.complete();
          }
        });
        addTearDown(watching.cancel);
        await ready.future;
        return times;
      }

      /// Opens design/<topic>.html, in [repository], titled [title], as
      /// [caller]'s page on [topic], and returns its row's id.
      Future<int> openPage(
        DecisionWorld world,
        String repository,
        Teammate caller, {
        required String topic,
        required String title,
      }) async {
        await writeIn(
          repository,
          'design/$topic.html',
          '<title>$title</title><p>Drawn</p>',
        );
        await world.pages.open(
          caller.token,
          file: '$repository/design/$topic.html',
          topic: topic,
        );
        return (await world.pageRowsOf(caller)).single.id!;
      }

      group(
        'Given a coordinator\'s chat in the repository app, made at 09:00,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
              chatsNow: () => clock,
              typesNotes: true,
            );
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
          });

          test(
            'when its agent opens the page "Picker, round 2" on picker-r2 at 09:05, '
            'then its row says it last had something for you at 09:05, its event for you then.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await openPage(
                world,
                repository,
                coordinator,
                topic: 'picker-r2',
                title: 'Picker, round 2',
              );
              await until(() => rowOf(world, coordinator).forYouAt != null);

              final row = rowOf(world, coordinator);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 5),
                  DateTime.utc(2026, 11, 12, 9, 5),
                ),
              );
            },
          );

          test(
            'when two rails watch it, and its agent opens the page "Picker, round 2" on picker-r2 at 09:05, '
            'then each rail sees its news and its event for you move in one change, never apart (S211).',
            () async {
              final rail = world.chats.list;
              final first = await timesSeenBy(rail, coordinator.chatId);
              final second = await timesSeenBy(rail, coordinator.chatId);
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await openPage(
                world,
                repository,
                coordinator,
                topic: 'picker-r2',
                title: 'Picker, round 2',
              );
              await until(() => rowOf(world, coordinator).forYouAt != null);

              final made = DateTime.utc(2026, 11, 12, 9);
              final opened = DateTime.utc(2026, 11, 12, 9, 5);
              expect(
                [first, second],
                [
                  [(made, null), (opened, opened)],
                  [(made, null), (opened, opened)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s chat in the repository app, made at 09:00, '
        'and its page "Picker, round 2" on picker-r2, opened at 09:05,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late String repository;
          late Teammate coordinator;
          late int pageId;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
              chatsNow: () => clock,
              typesNotes: true,
            );
            repository = await gitRepository(name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            pageId = await openPage(
              world,
              repository,
              coordinator,
              topic: 'picker-r2',
              title: 'Picker, round 2',
            );
            await until(
              () =>
                  rowOf(world, coordinator).forYouAt ==
                  DateTime.utc(2026, 11, 12, 9, 5),
            );
          });

          test(
            'when its agent publishes v2 at 09:10, '
            'then its row says it last had something for you at 09:10, its event for you then.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.publish(coordinator.token, topic: 'picker-r2');
              await until(
                () =>
                    rowOf(world, coordinator).forYouAt !=
                    DateTime.utc(2026, 11, 12, 9, 5),
              );

              final row = rowOf(world, coordinator);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 10),
                  DateTime.utc(2026, 11, 12, 9, 10),
                ),
              );
            },
          );

          test(
            'when its agent drops it at 09:10, and opens it again at 09:20, '
            'then its row says it last had something for you at 09:20, its event for you then.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.drop(coordinator.token, topic: 'picker-r2');
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.pages.open(
                coordinator.token,
                file: '$repository/design/picker-r2.html',
                topic: 'picker-r2',
              );
              await until(
                () =>
                    rowOf(world, coordinator).forYouAt !=
                    DateTime.utc(2026, 11, 12, 9, 5),
              );

              final row = rowOf(world, coordinator);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 20),
                  DateTime.utc(2026, 11, 12, 9, 20),
                ),
              );
            },
          );

          test(
            'when you write the note n1 "Isn\'t this picker\'s page again?" at 09:10, '
            'then its row still says it last had something for you at 09:05, its event for you then.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );

              final row = rowOf(world, coordinator);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 5),
                  DateTime.utc(2026, 11, 12, 9, 5),
                ),
              );
            },
          );

          test(
            'when you write the note n1 "Isn\'t this picker\'s page again?" at 09:10, '
            'and its agent replies to it at 09:20, '
            'then its row says it last had something for you at 09:20, its event for you then.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.pages.reply(
                coordinator.token,
                'picker-r2/n1',
                'It is: I\'ll drop it.',
              );
              await until(
                () =>
                    rowOf(world, coordinator).forYouAt !=
                    DateTime.utc(2026, 11, 12, 9, 5),
              );

              final row = rowOf(world, coordinator);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 20),
                  DateTime.utc(2026, 11, 12, 9, 20),
                ),
              );
            },
          );

          test(
            'when a second coordinator in the repository, made at 09:05, opens it at 09:10, '
            'then the second\'s row says it last had something for you at 09:10, its event for you then.',
            () async {
              final second = await world.coordinatorBeside(coordinator);
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.open(
                second.token,
                file: '$repository/design/picker-r2.html',
                topic: 'picker-r2',
              );
              await until(() => rowOf(world, second).forYouAt != null);

              final row = rowOf(world, second);
              expect(
                (row.newsAt, row.forYouAt),
                (
                  DateTime.utc(2026, 11, 12, 9, 10),
                  DateTime.utc(2026, 11, 12, 9, 10),
                ),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
