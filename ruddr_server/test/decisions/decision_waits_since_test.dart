import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Since when a decision waits on you (S82; A67b's Needs you, each
/// question with its age): as it opened, or as its agent's reply put it
/// back to you; none while it waits on its agent, or once it's settled.
/// Read from its thread, as whom it waits on is, so a restart keeps it.
void main() {
  withServerpod(
    'Since when a decision waits on you',
    (sessionBuilder, _) {
      /// What an app watching [world]'s decisions gets, as it comes, its
      /// snapshot waited for. Followed until the test ends.
      Future<List<DecisionEvent>> watching(DecisionWorld world) async {
        final events = <DecisionEvent>[];
        final subscription = world.decisions.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

      /// Decision [decisionId]'s rows told in [events] after the snapshot,
      /// in order.
      List<Decision> toldOf(List<DecisionEvent> events, int decisionId) => [
        for (final event in events.skip(1))
          if (event.decision case final row? when row.id == decisionId) row,
      ];

      /// Decision [decisionId]'s row as an app watching [world]'s decisions
      /// gets it now, in its snapshot.
      Future<Decision> watchedRow(DecisionWorld world, int decisionId) async {
        final snapshot = await world.decisions.watch().first;
        return snapshot.decisions!.singleWhere((row) => row.id == decisionId);
      }

      /// Whom [row] waits on, and since when it waits on you.
      List<Object?> turnOf(Decision row) => [row.waitsOn, row.waitsSince];

      group(
        'Given shell/p1 "Where does the live app\'s window go?", waiting, opened at 09:00,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(sessionBuilder, now: () => clock);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when the app watches the decisions at 09:30, '
            'then shell/p1 waits on you since 09:00.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 30);

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.you,
                DateTime.utc(2026, 11, 12, 9),
              ]);
            },
          );

          test(
            'when you answer A at 09:05 as the app watches, '
            'then it is told shell/p1 waits on its agent, with no waitsSince.',
            () async {
              final app = await watching(world);
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await until(() => toldOf(app, decisionId).isNotEmpty);

              expect(turnOf(toldOf(app, decisionId).last), [
                DecisionWaitsOn.agent,
                null,
              ]);
            },
          );

          test(
            'when you answer A at 09:05, and its agent replies at 09:10 as the app watches, '
            'then it is told shell/p1 waits on you since 09:10.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              final answer = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              final app = await watching(world);
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                answer.id!,
                'Docked it is. Should Pop out keep its size?',
              );
              await until(() => toldOf(app, decisionId).isNotEmpty);

              expect(turnOf(toldOf(app, decisionId).last), [
                DecisionWaitsOn.you,
                DateTime.utc(2026, 11, 12, 9, 10),
              ]);
            },
          );

          test(
            'when you write a note at 09:05, its agent replies at 09:10 and again at 09:20, '
            'then shell/p1 waits on you since 09:10.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              final note = await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Does Pop out remember its size?',
              );
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                note.id!,
                'It does, per project.',
              );
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                note.id!,
                'And per monitor.',
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.you,
                DateTime.utc(2026, 11, 12, 9, 10),
              ]);
            },
          );

          test(
            'when you answer A at 09:05, and its agent settles on A at 09:10, '
            'then shell/p1 waits on no one, with no waitsSince.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 5);
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.settle(coordinator.token, 'shell/p1', [
                'A',
              ]);

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [null, null]);
            },
          );
        },
      );

      group(
        'Given shell/p1, opened at 09:00, that you answered at 09:05 and its agent replied to at 09:10,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, now: () => clock);
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            final answer = await world.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
            );
            clock = DateTime.utc(2026, 11, 12, 9, 10);
            await world.decisions.reply(
              coordinator.token,
              'shell/p1',
              answer.id!,
              'Docked it is.',
            );
          });

          test(
            'when the server starts again, '
            'then shell/p1 waits on you since 09:10.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 30);
              await world.restart();

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.you,
                DateTime.utc(2026, 11, 12, 9, 10),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
