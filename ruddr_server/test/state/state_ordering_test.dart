import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/held_folders.dart';
import 'support/state_world.dart';

void main() {
  /// [event]'s kind, then each line of the blocks it carries, its version
  /// and its text.
  List<Object?> linesOf(StateEvent event) => [
    event.kind,
    for (final block in [...?event.blocks, ?event.block])
      for (final line in block.lines) ...[line.version, line.text],
  ];

  withServerpod('State ordering', (builder, _) {
    group(
      'Given a chat whose plan is at v1 and whose v2 pointer write is held,',
      () {
        late StateWorld world;
        late Teammate caller;
        late Completer<void> writing;
        late Completer<void> release;
        late Future<String> second;
        var armed = false;

        setUpAll(() async {
          writing = Completer<void>();
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          world = await StateWorld.start(
            builder,
            clock: DateTime(2026, 11, 9, 12),
            stateSessions: <T>(action) async {
              if (armed && T == StateBlock) {
                armed = false;
                writing.complete();
                await release.future;
              }
              return action(builder.build());
            },
          );
          caller = await world.coordinatorOf('example');
          await world.state.set(
            caller.token,
            'plan',
            title: 'Parser work',
            markdown: 'Planned',
          );
          armed = true;
          world.clock = DateTime(2026, 11, 9, 12, 1);
          second = world.state.set(
            caller.token,
            'plan',
            markdown: 'Implemented',
          );
          await untilDone(writing.future, 'v2\'s write begun');
        });

        group(
          'when a watch joins and its snapshot comes while the write is held, '
          'and v3 is queued, and the write finishes,',
          () {
            late List<StateEvent> events;
            late List<StateEvent> whileHeld;
            late int pointedAtBefore;
            late List<String> replies;

            setUpAll(() async {
              events = [];
              final subscription = world.state
                  .watch(caller.chatId)
                  .listen(events.add);
              addTearDown(subscription.cancel);
              await until(() => events.isNotEmpty, what: 'the snapshot');
              whileHeld = [...events];
              final third = world.state.set(
                caller.token,
                'plan',
                markdown: 'Reviewed',
              );
              pointedAtBefore = (await world.rowsOf(
                caller,
              )).single.latestVersion;
              release.complete();
              replies = await Future.wait([second, third]);
              await until(
                () => events.any(
                  (event) => event.block?.lines.first.version == 3,
                ),
              );
            });

            test(
              'then the held write and the next write retain their receipt order.',
              () {
                expect(pointedAtBefore, 1);
                expect(replies, ['plan · v2', 'plan · v3']);
              },
            );

            test(
              'then the snapshot comes with v1 while the write is held.',
              () {
                expect(
                  [for (final event in whileHeld) linesOf(event)],
                  [
                    [StateEventKind.snapshot, 1, 'Planned'],
                  ],
                );
              },
            );

            test('then v2 then v3 arrive once each after the snapshot.', () {
              expect(
                [for (final event in events.skip(1)) linesOf(event)],
                [
                  [StateEventKind.changed, 2, 'Implemented'],
                  [StateEventKind.changed, 3, 'Reviewed'],
                ],
              );
            });
          },
        );
      },
    );

    group(
      'Given a chat whose plan is at v1, '
      'and a watch whose snapshot\'s look at plan\'s folder waits while a gate is shut,',
      () {
        late StateWorld world;
        late Teammate caller;
        late HeldFolders held;
        late List<StateEvent> events;

        setUpAll(() async {
          world = await StateWorld.start(
            builder,
            clock: DateTime(2026, 11, 9, 12),
          );
          caller = await world.coordinatorOf('example');
          await world.state.set(
            caller.token,
            'plan',
            title: 'Parser work',
            markdown: 'Planned',
          );
          final plan = world.folderOf(caller, 'plan');
          held = HeldFolders((path) => path == plan);
          addTearDown(held.open);
          events = [];
          final subscription = held.run(
            () => world.state.watch(caller.chatId).listen(events.add),
          );
          addTearDown(subscription.cancel);
          await held.reached;
        });

        group(
          'when plan\'s v2 is written as it waits, and the gate opens,',
          () {
            late List<StateEvent> whileWaiting;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 9, 12, 1);
              await world.state.set(
                caller.token,
                'plan',
                markdown: 'Implemented',
              );
              whileWaiting = [...events];
              held.open();
              await until(
                () => events.any(
                  (event) => event.block?.lines.first.version == 2,
                ),
                what: 'plan\'s v2',
              );
            });

            test('then the watch tells nothing while its snapshot waits.', () {
              expect(whileWaiting, isEmpty);
            });

            test(
              'then the snapshot holds v1, and v2 arrives once after it.',
              () {
                expect(
                  [for (final event in events) linesOf(event)],
                  [
                    [StateEventKind.snapshot, 1, 'Planned'],
                    [StateEventKind.changed, 2, 'Implemented'],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a device shown plan v1 and closed before its first seen call reaches the server, while plan v2 is written,',
      () {
        late StateWorld world;
        late Teammate caller;
        late DateTime shownAt;

        setUpAll(() async {
          world = await StateWorld.start(
            builder,
            clock: DateTime(2026, 11, 9, 12),
          );
          caller = await world.coordinatorOf('example');
          await world.state.set(
            caller.token,
            'plan',
            title: 'Parser work',
            markdown: 'Planned',
          );
          final shown = await untilDone(
            world.state.watch(caller.chatId).first,
            'the device\'s read of its state',
          );
          shownAt = shown.blocks!.single.changedAt;
          world.clock = DateTime(2026, 11, 9, 12, 1);
          await world.state.set(
            caller.token,
            'plan',
            markdown: 'Implemented',
          );
        });

        group(
          'when the delayed seen call arrives and the server restarts,',
          () {
            late StateEvent before;
            late StateEvent after;

            setUpAll(() async {
              await world.state.seen(caller.chatId, shownAt);
              before = await untilDone(
                world.state.watch(caller.chatId).first,
                'its state read before the restart',
              );
              await world.restart(at: DateTime(2026, 11, 9, 12, 2));
              after = await untilDone(
                world.state.watch(caller.chatId).first,
                'its state read after the restart',
              );
            });

            test('then v2 stays changed when the delayed call lands.', () {
              expect(before.seenAt, shownAt);
              expect(before.blocks!.single.lines.first.version, 2);
              expect(
                before.blocks!.single.changedAt.isAfter(before.seenAt!),
                isTrue,
              );
            });

            test('then v2 still counts as changed after the restart.', () {
              expect(after.seenAt, shownAt);
              expect(after.blocks!.single.lines.first.version, 2);
              expect(
                after.blocks!.single.changedAt.isAfter(after.seenAt!),
                isTrue,
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
