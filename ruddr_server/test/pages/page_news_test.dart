import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

/// A chat's pages are news for its row (S89; ChatListRow.newsAt): one
/// opened on it, its own or moved to it, published as a new version or
/// brought back, and its agent's reply to your note. Your note leaves it.
void main() {
  withServerpod(
    'A chat\'s pages as its news',
    (sessionBuilder, _) {
      /// [caller]'s chat's row in [world] now.
      ChatListRow rowOf(DecisionWorld world, Teammate caller) =>
          world.chats.list.rowOf(caller.chatId)!;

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
            'then its row says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await openPage(
                world,
                repository,
                coordinator,
                topic: 'picker-r2',
                title: 'Picker, round 2',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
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
          });

          test(
            'when its agent publishes v2 at 09:10, '
            'then its row says it last had something for you at 09:10.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.publish(coordinator.token, topic: 'picker-r2');

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 10),
              );
            },
          );

          test(
            'when its agent drops it at 09:10, and opens it again at 09:20, '
            'then its row says it last had something for you at 09:20.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.drop(coordinator.token, topic: 'picker-r2');
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.pages.open(
                coordinator.token,
                file: '$repository/design/picker-r2.html',
                topic: 'picker-r2',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 20),
              );
            },
          );

          test(
            'when you write the note n1 "Isn\'t this picker\'s page again?" at 09:10, '
            'then its row still says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.note(
                pageId,
                version: 1,
                path: 'h1',
                element: 'Picker, round 2',
                text: 'Isn\'t this picker\'s page again?',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when you write the note n1 "Isn\'t this picker\'s page again?" at 09:10, '
            'and its agent replies to it at 09:20, '
            'then its row says it last had something for you at 09:20.',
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

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 20),
              );
            },
          );

          test(
            'when a second coordinator in the repository, made at 09:05, opens it at 09:10, '
            'then the second\'s row says it last had something for you at 09:10.',
            () async {
              final second = await world.coordinatorBeside(coordinator);
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.pages.open(
                second.token,
                file: '$repository/design/picker-r2.html',
                topic: 'picker-r2',
              );

              expect(
                rowOf(world, second).newsAt,
                DateTime.utc(2026, 11, 12, 9, 10),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
