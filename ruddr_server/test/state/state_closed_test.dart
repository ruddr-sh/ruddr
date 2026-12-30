import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// When you last closed a chat's State panel (S367; state.md, Today and
/// Next: a dashed line marks it, on either device): `state.closed` keeps
/// it for every device, never moving back, and the chat's stream carries
/// it in its snapshot and tells each move.
void main() {
  withServerpod(
    'When you last closed the State panel',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator\'s chat whose State panel you closed at 12:00 on the desktop, '
        'and its state watched on the phone,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late List<StateEvent> phone;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.closed(
              coordinator.chatId,
              DateTime.utc(2026, 12, 7, 12),
            );
            phone = await world.watching(coordinator.chatId);
          });

          group('when you close it on the desktop again at 12:30,', () {
            late StateEvent watchedAfter;

            setUpAll(() async {
              await world.state.closed(
                coordinator.chatId,
                DateTime.utc(2026, 12, 7, 12, 30),
              );
              await until(() => phone.length > 1);
              watchedAfter = await untilDone(
                world.state.watch(coordinator.chatId).first,
                'the read of its state',
              );
            });

            test(
              'then the phone, which read 12:00, is told 12:30 (state-r3/p1 A).',
              () {
                expect(
                  [
                    for (final event in phone) (event.kind, event.closedAt),
                  ],
                  [
                    (StateEventKind.snapshot, DateTime.utc(2026, 12, 7, 12)),
                    (StateEventKind.closed, DateTime.utc(2026, 12, 7, 12, 30)),
                  ],
                );
              },
            );

            test(
              'then a watch from then on starts at 12:30 (state-r3/p1 A).',
              () {
                expect(
                  watchedAfter.closedAt,
                  DateTime.utc(2026, 12, 7, 12, 30),
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator\'s chat whose State panel you closed at 12:00,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('app');
            await world.state.closed(
              coordinator.chatId,
              DateTime.utc(2026, 12, 7, 12),
            );
          });

          group(
            'when a close at 11:30 from the other device comes late, '
            'and the server restarts,',
            () {
              late ChatState model;

              setUpAll(() async {
                await world.state.closed(
                  coordinator.chatId,
                  DateTime.utc(2026, 12, 7, 11, 30),
                );
                await world.restart();
                (state: model, told: _) = await world.state.stateOf(
                  coordinator.chatId,
                );
              });

              test(
                'then the chat\'s model still says 12:00 (state-r3/p1 A).',
                () {
                  expect(model.closedAt, DateTime.utc(2026, 12, 7, 12));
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
