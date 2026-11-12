import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The question to settle the batch size on.
const batchSize =
    '# 500 or 1000 per batch?\n'
    '## A. 500 {rec}\n'
    '## B. 1000';

/// `ruddr state show` with the items (S75): the headline, then what's in
/// progress, each feature or staged fix saying what it is and where it
/// stands, and the decision it waits on while it waits; then what's up
/// next, what's done, the flags and the facts, none out of the panel.
void main() {
  withServerpod(
    'Showing the state with its items',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator with its member reviewer whose decision sync/p1 waits on you, and whose state holds, in the order first written: its headline; conflict, the feature at Review with the reviewer on it and a detail; batch, the feature at Build waiting on sync/p1; crash, the fix at Review; s24, a block of state set; schema up next; retry done; the flag ci; the fact release; and the flag web, dropped,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 40),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.memberOf(coordinator, 'reviewer', name: 'reviewer');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            final state = world.state;
            final token = coordinator.token;
            await state.set(
              token,
              'now',
              markdown: 'Conflict resolution is in re-review',
            );
            await state.item(
              token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Review',
              who: ['reviewer'],
              markdown:
                  'The reviewer is re-reviewing the two fixes\n'
                  'Both fixes are in.',
            );
            await state.item(
              token,
              'batch',
              kind: StateItemKind.feature,
              title: 'Batch uploads',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Build',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
            await state.item(
              token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              at: 'Review',
              markdown: 'Next for the reviewer: a guard',
            );
            await state.set(
              token,
              's24',
              title: 'S24 · Pause one agent',
              markdown: 'Through the gate, in review',
            );
            await state.next(
              token,
              'schema',
              kind: StateItemKind.feature,
              title: 'Schema export',
              line: 'After batch uploads',
            );
            await state.item(
              token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              at: 'Build',
              markdown: 'Capped, with its test',
            );
            await state.done(token, 'retry', 'Merged to main');
            await state.flag(
              token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            await state.fact(token, 'release', 'Released', '0.9.2 on pub.dev');
            await state.flag(
              token,
              'web',
              'The web example caches for a day',
              "Its service worker's default",
            );
            await state.drop(token, 'web', null);
          });

          test(
            'when it shows its state, '
            'then it prints the headline, what\'s in progress, up next, done, the flag ci and the fact.',
            () async {
              expect(
                await world.state.show(coordinator.token),
                'now · Conflict resolution is in re-review\n'
                'conflict · Conflict resolution · feature at Review of '
                'Design,Build,Review,Ship · reviewer · The reviewer is '
                're-reviewing the two fixes\n'
                'Both fixes are in.\n'
                'batch · Batch uploads · feature at Build of '
                'Design,Build,Review,Ship · waits on sync/p1 · Server half '
                'built\n'
                'crash · Crash on an empty table · fix at Review · Next for '
                'the reviewer: a guard\n'
                's24 · S24 · Pause one agent · Through the gate, in review\n'
                'up next: schema · Schema export · feature · After batch '
                'uploads\n'
                'done today: retry · Merged to main\n'
                "flag: ci · Windows CI is twice as slow · Since Monday's "
                'runner image; nothing fails\n'
                'fact: release · Released · 0.9.2 on pub.dev',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose batch waits on sync/p1, settled since on A,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 40),
              withDecisions: true,
            );
            coordinator = await world.coordinatorOf('sync');
            await world.decisions!.open(
              coordinator.token,
              topic: 'sync',
              kind: DecisionKind.one,
              waits: true,
              markdown: batchSize,
            );
            await world.state.item(
              coordinator.token,
              'batch',
              kind: StateItemKind.fix,
              title: 'Batch uploads',
              at: 'Build',
              waits: 'sync/p1',
              markdown: 'Server half built',
            );
            await world.decisions!.settle(coordinator.token, 'sync/p1', ['A']);
          });

          test(
            'when it shows its state, '
            'then batch waits on nothing.',
            () async {
              expect(
                await world.state.show(coordinator.token),
                'batch · Batch uploads · fix at Build · Server half built',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
