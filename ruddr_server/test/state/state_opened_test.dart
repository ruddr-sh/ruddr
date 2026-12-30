import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Opening the state reads nothing (S102; state.md, Reading what's new,
/// P2 A): the app says `state.opened` as the panel opens, which logs an
/// open (S87; `ruddr savings`) and moves no mark, so every item stays new
/// until you read it, by its ✓, a rest, a click or Mark all read; what you
/// read then counts in that open.
void main() {
  withServerpod('The state opened', (sessionBuilder, endpoints) {
    /// [opens] as (chat, when, items).
    List<(int, DateTime, int)> counted(List<StateOpen> opens) => [
      for (final open in opens) (open.chatId, open.at, open.items),
    ];

    group(
      'Given a coordinator in sync, its feature conflict written at 13:30 and its fix retry at 14:00, neither read,',
      () {
        late StateWorld world;
        late Teammate sync;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 12, 13, 30),
          );
          sync = await world.coordinatorOf('sync');
          await world.state.item(
            sync.token,
            'conflict',
            kind: StateItemKind.feature,
            title: 'Conflict resolution',
            markdown: 'Built: last-writer-wins per field',
          );
          world.clock = DateTime(2026, 11, 12, 14);
          await world.state.item(
            sync.token,
            'retry',
            kind: StateItemKind.fix,
            title: 'Retry backoff',
            markdown: 'Caps at 30 s',
          );
        });

        group('when you open its state at 15:00,', () {
          late List<StateOpen> opens;
          late StateEvent snapshot;

          setUpAll(() async {
            world.clock = DateTime(2026, 11, 12, 15);
            await world.state.opened(sync.chatId);
            opens = await world.opens();
            snapshot = await untilDone(
              world.state.watch(sync.chatId).first,
              'the read of its state',
            );
          });

          test('then one open is logged, at 15:00, with no item read.', () {
            expect(counted(opens), [
              (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 0),
            ]);
          });

          test('then conflict and retry are both still new.', () {
            expect(
              [
                for (final view in snapshot.blocks!)
                  if (view.news != null) view.block,
              ],
              unorderedEquals(['conflict', 'retry']),
            );
          });

          test('then its state has no read mark.', () {
            expect(snapshot.seenAt, isNull);
          });
        });
      },
    );

    group(
      'Given a coordinator in sync, its feature conflict written at 13:30 and its fix retry at 14:00, neither read, and its state opened at 15:00,',
      () {
        late StateWorld world;
        late Teammate sync;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 12, 13, 30),
          );
          sync = await world.coordinatorOf('sync');
          await world.state.item(
            sync.token,
            'conflict',
            kind: StateItemKind.feature,
            title: 'Conflict resolution',
            markdown: 'Built: last-writer-wins per field',
          );
          world.clock = DateTime(2026, 11, 12, 14);
          await world.state.item(
            sync.token,
            'retry',
            kind: StateItemKind.fix,
            title: 'Retry backoff',
            markdown: 'Caps at 30 s',
          );
          world.clock = DateTime(2026, 11, 12, 15);
          await world.state.opened(sync.chatId);
        });

        test(
          'when you read conflict by its ✓ at 15:00:20, '
          'then the open at 15:00 counts 1 item read.',
          () async {
            world.clock = DateTime(2026, 11, 12, 15, 0, 20);
            await world.state.read(sync.chatId, 'conflict', 1);

            expect(counted(await world.opens()), [
              (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 1),
            ]);
          },
        );

        test(
          'when you read conflict by its ✓ at 15:00:20, then Mark all read at 15:00:30, shown up to 14:00, '
          'then the open at 15:00 counts 2 items read.',
          () async {
            world.clock = DateTime(2026, 11, 12, 15, 0, 20);
            await world.state.read(sync.chatId, 'conflict', 1);
            world.clock = DateTime(2026, 11, 12, 15, 0, 30);
            await world.state.seen(sync.chatId, DateTime(2026, 11, 12, 14));

            expect(counted(await world.opens()), [
              (sync.chatId, DateTime(2026, 11, 12, 15).toUtc(), 2),
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
