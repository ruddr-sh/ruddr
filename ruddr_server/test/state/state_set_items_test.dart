import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// `ruddr state set` among the items (S75): it keeps working for the agents
/// already running, its blocks fixes with no stage, in progress, its drops
/// done, and its headline the headline; a block takes a stage from
/// `ruddr state item`, and a set keeps what an item is.
void main() {
  withServerpod(
    'The blocks of state set as items',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose s24 was set with its title and its member, whose s23 was set then dropped, and whose headline was set,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              who: ['server-implementer'],
              markdown: 'Through the gate, in review',
            );
            await world.state.set(
              coordinator.token,
              's23',
              title: 'S23 and A23',
              markdown: 'Through the gate, in review',
            );
            await world.state.drop(
              coordinator.token,
              's23',
              'S23 and A23 · landed as a7e19eb',
            );
            await world.state.set(
              coordinator.token,
              'now',
              markdown: 'Landing round 2',
            );
          });

          group('when the app watches its chat,', () {
            late List<StateBlockView> views;

            setUpAll(() async {
              views =
                  (await world.state.watch(coordinator.chatId).first).blocks!;
            });

            test(
              'then s24 is a fix in progress, with no stage or steps.',
              () {
                final view = views.singleWhere((view) => view.block == 's24');

                expect(
                  [
                    view.kind,
                    view.step,
                    view.steps,
                    view.upNext,
                    view.droppedAt,
                  ],
                  [StateItemKind.fix, null, null, false, null],
                );
              },
            );

            test('then s23 is a fix done, with no stage.', () {
              final view = views.singleWhere((view) => view.block == 's23');

              expect(
                [view.kind, view.step, view.droppedAt],
                [StateItemKind.fix, null, DateTime(2026, 11, 9, 17, 2).toUtc()],
              );
            });

            test('then now is the headline.', () {
              expect(
                views.singleWhere((view) => view.block == 'now').kind,
                StateItemKind.headline,
              );
            });
          });
        },
      );

      group(
        'Given a coordinator whose s24 was set with its title and its member server-implementer,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 17, 2),
            );
            coordinator = await world.coordinatorOf('app');
            implementer = await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.state.set(
              coordinator.token,
              's24',
              title: 'S24 · Pause one agent',
              who: ['server-implementer'],
              markdown: 'Through the gate, in review',
            );
          });

          group('when it puts s24 at the stage Review, from "Round 3",', () {
            late String line;
            late StateBlockView view;

            setUpAll(() async {
              line = await world.state.item(
                coordinator.token,
                's24',
                at: 'Review',
                markdown: 'Round 3',
              );
              view = await world.viewOf(coordinator, 's24');
            });

            test('then it prints "s24 · Review · v2".', () {
              expect(line, 's24 · Review · v2');
            });

            test(
              'then s24 is a fix at Review, keeping its title and its member.',
              () {
                expect(
                  [
                    view.kind,
                    view.step,
                    view.title,
                    for (final member in view.members)
                      (member.name, member.chatId),
                  ],
                  [
                    StateItemKind.fix,
                    'Review',
                    'S24 · Pause one agent',
                    ('server-implementer', implementer.chatId),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator whose conflict is the feature "Conflict resolution" at Review of Design, Build, Review and Ship,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 11, 18, 2),
            );
            coordinator = await world.coordinatorOf('sync');
            await world.state.item(
              coordinator.token,
              'conflict',
              kind: StateItemKind.feature,
              title: 'Conflict resolution',
              steps: ['Design', 'Build', 'Review', 'Ship'],
              at: 'Review',
              markdown: 'Review asked for two fixes',
            );
          });

          group('when it sets conflict with "Re-review running",', () {
            late String line;
            late StateBlockView view;

            setUpAll(() async {
              line = await world.state.set(
                coordinator.token,
                'conflict',
                markdown: 'Re-review running',
              );
              view = await world.viewOf(coordinator, 'conflict');
            });

            test('then it prints "conflict · v2".', () {
              expect(line, 'conflict · v2');
            });

            test(
              'then conflict stays the feature at Review, its new line on top.',
              () {
                expect(
                  [
                    view.kind,
                    view.steps,
                    view.step,
                    view.lines.first.text,
                    view.lines.first.step,
                  ],
                  [
                    StateItemKind.feature,
                    ['Design', 'Build', 'Review', 'Ship'],
                    'Review',
                    'Re-review running',
                    'Review',
                  ],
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
