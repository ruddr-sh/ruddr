import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// `ruddr state show` (quiet.md, The CLI; state.md, Answer 5): the
/// caller's chat's state printed back for its agent after a compaction, the
/// headline first, then each open block in the order first written, its
/// latest line and that version's detail, then Done today.
void main() {
  withServerpod(
    'Showing the state',
    (sessionBuilder, endpoints) {
      group(
        'Given a coordinator whose state holds, in the order first written, s23 dropped, s24 at v2 naming its members, its headline with a detail, and a24 naming none,',
        () {
          late StateWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 7),
            );
            coordinator = await world.coordinatorOf('app');
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.memberOf(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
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
              's24',
              title: 'S24 · Pause one agent',
              who: ['server-implementer', 'server-reviewer'],
              markdown: 'Through the gate, in review\nThe first round.',
            );
            await world.state.set(
              coordinator.token,
              's24',
              markdown:
                  'Review round 3 · server-reviewer\n'
                  '\n'
                  'Fixes four, accepts three in SPEC §21.\n',
            );
            await world.state.set(
              coordinator.token,
              'now',
              markdown:
                  'Landing round 2: S24 and A24 in their last review, S25 '
                  'next\n'
                  'A25 waits for the reset.',
            );
            await world.state.set(
              coordinator.token,
              'a24',
              title: 'A24 · Pause, in the app',
              markdown: 'Approved · lands with S24',
            );
          });

          group('when it shows its state,', () {
            late String shown;

            setUpAll(() async {
              shown = await world.state.show(coordinator.token);
            });

            test(
              'then it prints the headline and its detail, then s24 and a24 with their latest lines, s24\'s detail under its line, then s23 under Done today.',
              () {
                expect(
                  shown,
                  'now · Landing round 2: S24 and A24 in their last review, '
                  'S25 next\n'
                  'A25 waits for the reset.\n'
                  's24 · S24 · Pause one agent · server-implementer, '
                  'server-reviewer · Review round 3 · server-reviewer\n'
                  'Fixes four, accepts three in SPEC §21.\n'
                  'a24 · A24 · Pause, in the app · Approved · lands with S24\n'
                  'done today: s23 · S23 and A23 · landed as a7e19eb',
                );
              },
            );
          });
        },
      );

      group(
        'Given two coordinators, the first with its headline set,',
        () {
          late StateWorld world;
          late Teammate second;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime(2026, 11, 9, 15, 7),
            );
            final first = await world.coordinatorOf('app');
            second = await world.coordinatorOf('site');
            await world.state.set(
              first.token,
              'now',
              markdown: 'Landing round 2',
            );
          });

          test(
            'when the second shows its state, '
            'then it prints "no state".',
            () async {
              expect(await world.state.show(second.token), 'no state');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
