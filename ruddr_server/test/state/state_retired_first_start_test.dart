import 'dart:io';

import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// The first start after round 3 clears a team's hand-written blocks
/// (S367; state-r3/p1 A) whatever the agents' directory holds then: `run`
/// starts the state before it loads the chats, so the start's pass reads
/// which chats are a team's from their rows.
void main() {
  withServerpod(
    'The first start after round 3',
    (sessionBuilder, _) {
      group(
        'Given a coordinator with a member, server-implementer, and its hand-written item old-work, on a server stopped before its start cleared what round 3 retired,',
        () {
          late StateWorld world;
          late Teammate coordinator;
          late File cleared;

          setUpAll(() async {
            world = await StateWorld.start(
              sessionBuilder,
              clock: DateTime.utc(2026, 12, 7, 12),
            );
            coordinator = await world.coordinatorOf('review');
            await world.state.item(
              coordinator.token,
              'old-work',
              kind: StateItemKind.feature,
              title: 'Old work',
              markdown: 'Before the upgrade',
            );
            await world.memberOf(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            cleared = File('${world.directory}/state/.retired-cleared');
            await world.state.close();
            await cleared.delete();
          });

          group(
            'when the server starts its state before its agents load their chats, as run does, and loads them once the start cleared what round 3 retired,',
            () {
              late List<String> blocks;

              setUpAll(() async {
                final agents = AgentService(
                  gateway: world.chats.agents.gateway,
                  hooksDirectory: world.chats.agents.hooksDirectory,
                  withSession: <T>(action) => action(sessionBuilder.build()),
                );
                addTearDown(agents.close);
                final state = StateService(
                  directory: world.directory,
                  withSession: <T>(action) => action(sessionBuilder.build()),
                  team: TeamService(agents: agents),
                  agents: agents,
                );
                addTearDown(state.close);
                await state.start();
                await until(
                  cleared.existsSync,
                  what: 'what round 3 retired cleared',
                );
                await agents.load();
                final (state: model, told: _) = await state.stateOf(
                  coordinator.chatId,
                );
                blocks = [for (final view in model.blocks) view.block];
              });

              test(
                'then the coordinator\'s state holds no item (state-r3/p1 A).',
                () {
                  expect(blocks, isEmpty);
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
