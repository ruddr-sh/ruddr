import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The rail's row carries its chat's headline (quiet.md, The row shows the
/// headline): its state's `now` block's latest line, and when that was
/// written, for the app to show whenever it's newer than the last bubble.
/// It moves no row on the rail.
void main() {
  withServerpod('The headline on the rail', (sessionBuilder, _) {
    group('Given a coordinator with no state, its row followed on the rail,', () {
      late StateWorld world;
      late Teammate coordinator;
      late ChatList rail;
      late List<ChatListRow> told;

      setUpAll(() async {
        world = await StateWorld.start(
          sessionBuilder,
          clock: DateTime(2026, 11, 9, 17, 5),
        );
        coordinator = await world.coordinatorOf('app');
        rail = world.rail();
        told = [];
        final changes = rail.changes.listen((event) {
          if (event.row case final row? when row.chatId == coordinator.chatId) {
            told.add(row);
          }
        });
        addTearDown(changes.cancel);
      });

      group(
        'when its agent sets its headline "Landing round 2", with a detail, at 17:05,',
        () {
          setUpAll(() async {
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Landing round 2\nS25 next.',
            );
          });

          test(
            'then its row carries the headline and when it was written.',
            () {
              final row = rail.rowOf(coordinator.chatId)!;
              expect(
                [row.headline, row.headlineAt],
                ['Landing round 2', DateTime(2026, 11, 9, 17, 5).toUtc()],
              );
            },
          );

          test('then the rail is told its row with the headline.', () {
            expect(
              [told.lastOrNull?.headline, told.lastOrNull?.headlineAt],
              ['Landing round 2', DateTime(2026, 11, 9, 17, 5).toUtc()],
            );
          });
        },
      );
    });

    group(
      'Given a coordinator whose headline was "Landing round 2" at 17:05, its row on the rail,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late ChatList rail;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 5),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            'now',
            markdown: 'Landing round 2',
          );
          rail = world.rail();
        });

        test(
          'when its agent sets its headline "Review round 3" at 17:20, '
          'then its row carries the new headline and when it was written.',
          () async {
            world.clock = DateTime(2026, 11, 9, 17, 20);
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Review round 3',
            );

            final row = rail.rowOf(coordinator.chatId)!;
            expect(
              [row.headline, row.headlineAt],
              ['Review round 3', DateTime(2026, 11, 9, 17, 20).toUtc()],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose s24 "S24 · Pause one agent" is at v1, and no headline, its row on the rail,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late ChatList rail;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 15, 20),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          rail = world.rail();
        });

        test(
          'when its agent sets s24 "Review round 3", '
          'then its row carries no headline.',
          () async {
            await world.state.set(
              coordinator.token,
              's24',
              markdown: 'Review round 3',
            );

            final row = rail.rowOf(coordinator.chatId)!;
            expect([row.headline, row.headlineAt], [null, null]);
          },
        );
      },
    );

    group(
      'Given a coordinator whose headline was "Landing round 2" at 17:05, then "Review round 3" at 17:20,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 5),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            'now',
            markdown: 'Landing round 2',
          );
          world.clock = DateTime(2026, 11, 9, 17, 20);
          await world.state.set(
            coordinator.token,
            'now',
            markdown: 'Review round 3',
          );
        });

        group('when the server starts again, and the rail builds its rows,', () {
          late ChatListRow row;

          setUpAll(() async {
            await world.restart(at: DateTime(2026, 11, 9, 18));
            row = world.rail().rowOf(coordinator.chatId)!;
          });

          test(
            'then its row carries the latest headline and when it was written.',
            () {
              expect(
                [row.headline, row.headlineAt],
                ['Review round 3', DateTime(2026, 11, 9, 17, 20).toUtc()],
              );
            },
          );
        });
      },
    );

    group(
      'Given the coordinators of "app", then of "web", with no messages, the newer first on the rail,',
      () {
        late StateWorld world;
        late Teammate app;
        late Teammate web;
        late ChatList rail;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 5),
          );
          app = await world.coordinatorOf('app');
          final appCreated = world.chats.agents.chat(app.chatId)!.createdAt;
          // Started a millisecond apart at least, as the rows keep it.
          await until(
            () =>
                DateTime.now().millisecondsSinceEpoch >
                appCreated.millisecondsSinceEpoch,
          );
          web = await world.coordinatorOf('web');
          rail = world.rail();
        });

        test(
          'when the agent of "app" sets its headline "Landing round 2", an hour after both started, '
          'then "web" stays first on the rail.',
          () async {
            world.clock = DateTime.now().add(const Duration(hours: 1));
            await world.state.set(
              app.token,
              'now',
              markdown: 'Landing round 2',
            );

            expect(
              [
                for (final row in rail.rows)
                  if (row.chatId == app.chatId || row.chatId == web.chatId)
                    row.chatId,
              ],
              [web.chatId, app.chatId],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
