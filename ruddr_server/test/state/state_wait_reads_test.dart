import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'state_waits_test.dart' show batchSize;
import 'support/held_folders.dart';
import 'support/state_world.dart';

/// An item's wait as a read of the state shows it (S349): as the state's
/// changes told it, so two reads at the same count of changes show the
/// same wait, and a decision settled as a write is held, or the decisions
/// read at a start, are told once the writes before are done, whatever was
/// read meanwhile.
void main() {
  withServerpod(
    'A wait as the state\'s reads show it',
    (sessionBuilder, _) {
      group(
        'Given a coordinator whose feature batch waits on sync/p1, '
        'and a device whose model holds its state, '
        'and a write of its block status "Checked" held once its version is written,',
        () {
          late StateWorld world;
          late Teammate chat;
          late HeldFolders held;
          late Future<String> writing;
          late ({ChatState state, int told}) before;
          final batchTold = <StateBlockView>[];

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 6, 9),
              withDecisions: true,
            );
            chat = await world.coordinatorOf('sync');
            await world.decisions!.open(
              chat.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              chat.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
            await world.state.set(
              chat.token,
              'status',
              title: 'Status',
              markdown: 'Checking',
            );
            final subscription = world.state.changes.listen((change) {
              if (change.event.block case final block?
                  when change.chatId == chat.chatId && block.block == 'batch') {
                batchTold.add(block);
              }
            });
            addTearDown(subscription.cancel);
            before = await world.state.stateOf(chat.chatId);
            final status = world.folderOf(chat, 'status');
            held = HeldFolders(
              (path) => path == status && File('$status/v2.md').existsSync(),
            );
            addTearDown(held.open);
            writing = held.run(
              () => world.state.set(chat.token, 'status', markdown: 'Checked'),
            );
            await held.reached;
          });

          group(
            'when sync/p1 is settled on A, '
            'and another device reads the state while the write is held, '
            'and status is written "Ready" once the write is done,',
            () {
              late ({ChatState state, int told}) during;

              setUpAll(() async {
                await world.decisions!.settle(chat.token, 'sync/p1', ['A']);
                during = await world.state.stateOf(chat.chatId);
                held.open();
                await writing;
                await world.state.set(chat.token, 'status', markdown: 'Ready');
              });

              test(
                'then both reads, at the same count of changes, show batch waiting on sync/p1.',
                () {
                  StateBlockView batchIn(ChatState state) => state.blocks
                      .singleWhere((block) => block.block == 'batch');

                  expect(
                    [
                      during.told,
                      batchIn(before.state).waits?.decision,
                      batchIn(during.state).waits?.decision,
                    ],
                    [before.told, 'sync/p1', 'sync/p1'],
                  );
                },
              );

              test(
                'then the device\'s model is told once that batch no longer waits.',
                () {
                  expect([for (final block in batchTold) block.waits], [null]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose feature batch waits on sync/p1,',
        () {
          late StateWorld world;
          late Teammate chat;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 12, 6, 9),
              withDecisions: true,
            );
            chat = await world.coordinatorOf('sync');
            await world.decisions!.open(
              chat.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              chat.token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
          });

          group(
            'when the server restarts, the state starting before the decisions, '
            'and its state is read before the decisions, '
            'and again once they are, while the telling of batch\'s wait waits at batch\'s folder, '
            'and that telling goes on,',
            () {
              late ({ChatState state, int told}) before;
              late ({ChatState state, int told}) during;
              final batchTold = <({int told, String? wait})>[];

              setUpAll(() async {
                final batch = world.folderOf(chat, 'batch');
                var holding = false;
                final held = HeldFolders((path) => holding && path == batch);
                addTearDown(held.open);
                await held.run(
                  () => world.restart(
                    beforeDecisions: () async {
                      before = await world.state.stateOf(chat.chatId);
                      final subscription = world.state.changes.listen((change) {
                        if (change.event.block case final block?
                            when change.chatId == chat.chatId &&
                                block.block == 'batch') {
                          batchTold.add((
                            told: change.told,
                            wait: block.waits?.decision,
                          ));
                        }
                      });
                      addTearDown(subscription.cancel);
                      holding = true;
                    },
                  ),
                );
                await held.reached;
                during = await world.state.stateOf(chat.chatId);
                held.open();
                await until(
                  () => batchTold.isNotEmpty,
                  what: 'batch\'s wait told',
                );
              });

              test(
                'then both reads, at the same count of changes, show batch waiting on nothing.',
                () {
                  StateBlockView batchIn(ChatState state) => state.blocks
                      .singleWhere((block) => block.block == 'batch');

                  expect(
                    [
                      during.told,
                      batchIn(before.state).waits,
                      batchIn(during.state).waits,
                    ],
                    [before.told, null, null],
                  );
                },
              );

              test(
                'then batch\'s wait on sync/p1 is told once, after both.',
                () {
                  expect(
                    [
                      for (final (:told, :wait) in batchTold) [told, wait],
                    ],
                    [
                      [before.told + 1, 'sync/p1'],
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
