import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fleet_shows.dart';

/// A test's wait for what the fleet shows of a terminal (L230): it counts
/// every view the fleet shows from the moment it's called, so one shown and
/// gone between two reads counts too, as a rest that relaunches the agent
/// and so ends its terminal.
void main() {
  withServerpod(
    'A wait for what the fleet shows of a terminal',
    (sessionBuilder, _) {
      group('Given an agent in the fleet, working,', () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          await statusShown(world.agents, world.terminals, agent.id, 'working');
        });

        group(
          'when hc tells it idle and, at once, removes its terminal, '
          'and the fleet is waited on to show it idle,',
          () {
            late AgentView shown;
            late AgentView? now;

            setUpAll(() async {
              shown = await fleetShows(
                world.agents,
                agent.id,
                (view) => view.status?.state == AgentState.idle,
                report: () {
                  world.terminals.status(agent.id, 'idle');
                  world.terminals.remove(agent.id);
                },
                what: 'the fleet to show ${agent.id} idle',
              );
              await until(
                () => !world.agents.agents.containsKey(agent.id),
                what: 'the fleet to drop ${agent.id}',
              );
              now = world.agents.agents[agent.id];
            });

            test('then the wait ends on its view, idle.', () {
              expect(
                (shown.id, shown.status?.state),
                (agent.id, AgentState.idle),
              );
            });

            test('then the fleet holds it no more.', () {
              expect(now, isNull);
            });
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
