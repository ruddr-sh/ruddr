import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Clear all (design page 8, Done stays until Clear all; S75):
/// `state.clearDone(chatId)` takes every feature and fix done out of a
/// chat's state, however long ago it finished, `ruddr state set`'s
/// dropped blocks with them; what's in progress or up next, the headline,
/// the facts and the flags, out of the panel or in it, stay, and so does
/// every other chat's Done.
void main() {
  withServerpod(
    'Clearing Done',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator with conflict in progress, schema up next, retry done, the block s23 dropped, the flag ci in the panel, the flag old out of it, the fact release and the headline, a second coordinator whose fix crash is done, and the app watching both chats,',
        () {
          late StateWorld world;
          late Teammate first;
          late Teammate second;
          late List<StateEvent> firstEvents;
          late List<StateEvent> secondEvents;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17),
            );
            first = await world.coordinatorOf('sync');
            second = await world.coordinatorOf('site');
            await world.state.set(
              first.token,
              'now',
              markdown: 'Conflict resolution is in review',
            );
            await world.state.item(
              first.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Review',
              markdown: 'Moved to review',
            );
            await world.state.next(
              first.token,
              'schema',
              kind: StateItemKind.feature,
              title: 'Schema export',
              line: 'After batch uploads',
            );
            await world.state.item(
              first.token,
              'retry',
              kind: StateItemKind.fix,
              title: 'Retry backoff caps at 30 s',
              at: 'Build',
              markdown: 'Capping the backoff',
            );
            await world.state.done(first.token, 'retry', 'Merged to main');
            await world.state.set(
              first.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            await world.state.drop(first.token, 's23', 'Landed as a7e19eb');
            await world.state.flag(
              first.token,
              'ci',
              'Windows CI is twice as slow',
              "Since Monday's runner image; nothing fails",
            );
            await world.state.flag(
              first.token,
              'old',
              'Linux CI was slow',
              'Since the old runner image',
            );
            await world.state.drop(first.token, 'old', null);
            await world.state.fact(
              first.token,
              'release',
              'Released',
              '0.9.2 on pub.dev',
            );
            await world.state.item(
              second.token,
              'crash',
              kind: StateItemKind.fix,
              title: 'Crash on an empty table',
              at: 'Review',
              markdown: 'Next for the reviewer: a guard',
            );
            await world.state.done(second.token, 'crash', 'Merged to main');
            firstEvents = await world.watching(first.chatId);
            secondEvents = await world.watching(second.chatId);
          });

          group('when you clear the first chat\'s Done three days later,', () {
            late List<StateBlock> firstRows;
            late List<StateBlock> secondRows;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 12, 9);
              await world.state.clearDone(first.chatId);
              await until(() => firstEvents.length > 2);
              firstRows = await world.rowsOf(first);
              secondRows = await world.rowsOf(second);
            });

            test('then its watch is told retry and s23 gone.', () {
              expect(
                [
                  for (final event in firstEvents.skip(1))
                    (event.kind, event.gone),
                ],
                [(StateEventKind.gone, 'retry'), (StateEventKind.gone, 's23')],
              );
            });

            test(
              'then its rows are the rest: the headline, conflict, schema, ci, old and release.',
              () {
                expect(
                  [for (final row in firstRows) row.block],
                  ['now', 'conflict', 'schema', 'ci', 'old', 'release'],
                );
              },
            );

            test(
              'then the folders of retry and s23 are gone, old\'s kept.',
              () {
                expect(
                  [
                    world.filesOf(first, 'retry'),
                    world.filesOf(first, 's23'),
                    world.filesOf(first, 'old'),
                  ],
                  [
                    isEmpty,
                    isEmpty,
                    ['v1.json', 'v1.md', 'v2.json', 'v2.md'],
                  ],
                );
              },
            );

            test(
              'then the second chat keeps crash done, and its watch is told nothing.',
              () {
                expect(
                  [
                    for (final row in secondRows)
                      (row.block, row.droppedAt != null),
                    for (final event in secondEvents) event.kind,
                  ],
                  [('crash', true), StateEventKind.snapshot],
                );
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
