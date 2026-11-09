import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

void main() {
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
          await writing.future;
        });

        group(
          'when a watch joins before v3 is queued and the write finishes,',
          () {
            late List<StateEvent> events;
            late int pointedAtBefore;
            late List<String> replies;

            setUpAll(() async {
              events = [];
              final subscription = world.state
                  .watch(caller.chatId)
                  .listen(events.add);
              addTearDown(subscription.cancel);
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
              'then v2 is in the snapshot and v3 arrives once after it.',
              () {
                expect(events.map((event) => event.kind).toList(), [
                  StateEventKind.snapshot,
                  StateEventKind.changed,
                ]);
                expect(
                  events.first.blocks!.single.lines
                      .map((line) => (line.version, line.text))
                      .toList(),
                  [(2, 'Implemented'), (1, 'Planned')],
                );
                expect(
                  events.last.block!.lines
                      .map((line) => (line.version, line.text))
                      .toList(),
                  [(3, 'Reviewed'), (2, 'Implemented'), (1, 'Planned')],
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
          final shown = await world.state.watch(caller.chatId).first;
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
              before = await world.state.watch(caller.chatId).first;
              await world.restart(at: DateTime(2026, 11, 9, 12, 2));
              after = await world.state.watch(caller.chatId).first;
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
