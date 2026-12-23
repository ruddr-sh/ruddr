import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../roles/support/held_role_read.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// Two members renamed at once (S599): the units' lock holds their rows'
/// writes alone, so neither waits for the other's read of a role, and the
/// team's settings take each rename after the one whose rows came first,
/// their pins read from the names as those renames left them.
void main() {
  withServerpod(
    'Two members renamed at once',
    (sessionBuilder, _) {
      group(
        'Given a team whose implementer, server-implementer, has a role naming server-reviewer its reviewer, and the reviewer server-reviewer, the team\'s settings naming neither,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;

          setUpAll(() async {
            world = await UnitWorld.start(
              sessionBuilder,
              team: 'members:\n  light-implementer: { lane: light }\n',
              roleKeys: {
                'implementer': 'lane: standard\nreviewer: server-reviewer\n',
              },
            );
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          group(
            'when the coordinator renames server-reviewer app-reviewer, its read of the implementer\'s role held, '
            'and meanwhile renames server-implementer app-builder, then lets the read go on, and adds S1 for app-builder,',
            () {
              late String? reviewer;

              setUpAll(() async {
                final house = world.house();
                final role = HeldRoleRead()
                  ..arm('${world.roles}/implementer.md');
                final Future<String> reviewerRenamed;
                Future<String>? implementerRenamed;
                reviewerRenamed = role.run(
                  () => house.renameChat(
                    coordinator.token,
                    'server-reviewer',
                    'app-reviewer',
                  ),
                );
                try {
                  await until(
                    () => role.reached,
                    what: 'the reviewer\'s rename reading the role',
                  );
                  implementerRenamed = house.renameChat(
                    coordinator.token,
                    'server-implementer',
                    'app-builder',
                  );
                  await until(
                    () => world.memberNameOf(implementer) == 'app-builder',
                    what: 'server-implementer named app-builder',
                  );
                } finally {
                  role.release();
                }
                await reviewerRenamed.timeout(hangAfter);
                await implementerRenamed.timeout(hangAfter);
                final refused = await failureOf(
                  () => world.units.add(
                    coordinator.token,
                    member: 'app-builder',
                    brief: briefOf('S1', 'New work'),
                    hold: true,
                  ),
                );
                reviewer = switch (refused) {
                  final AgentException refused => refused.message,
                  _ => (await world.unitOf(coordinator, 'S1')).reviewer,
                };
              });

              test(
                'then S1 is reviewed by app-reviewer, as app-builder\'s role names its reviewer (S599).',
                () {
                  expect(reviewer, 'app-reviewer');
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
