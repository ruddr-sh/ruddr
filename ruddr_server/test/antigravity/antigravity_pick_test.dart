import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

/// Antigravity's Flash and Hydrogen, at low, medium and high.
const listed = '''
antigravity:
  models:
    Flash: gemini-3.8-flash
    Hydrogen: gemini-4-hydrogen
  efforts: [low, medium, high]
''';

/// An Antigravity chat's pick (L274, L330; AgentProgram.picksByRelaunch):
/// its launch names the model with its effort, so a pick relaunches it at
/// its rest, its conversation resumed on the pick. Its resumed
/// conversation's earlier steps name what it ran on before, and the pick
/// stands until a step written after the relaunch names otherwise.
void main() {
  withServerpod('An Antigravity chat\'s pick', (builder, _) {
    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000330, whose steps name it ran on gemini-3.8-flash-low, idle, picked to run on Hydrogen at medium and relaunched there, resuming its conversation, ready,',
      () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            world,
            session: 'c0ffee00-0000-4000-8000-000000000330',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
          final path = transcriptOf(world, agent);
          await world.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
          await until(() => world.runsOf(agent.chatId).length == 2);
          await until(
            () =>
                (world.agents.agentOf(agent.chatId)?.id ?? agent.id) !=
                agent.id,
          );
          // Its launch labels the conversation it resumes.
          await world.labelSession(
            world.agents.agentOf(agent.chatId)!.id,
            sessionId: 'c0ffee00-0000-4000-8000-000000000330',
            path: path,
            source: 'resume',
          );
          await world.status(world.agents.agentOf(agent.chatId)!.id, 'idle');
          await until(() => world.agents.pickLinesOf(agent.chatId).isNotEmpty);
        });

        test(
          'when it\'s paused, before its agent wrote a step since its relaunch, '
          'then it still runs on Hydrogen · medium, never the Flash · low its earlier step names.',
          () async {
            await world.pauses.pause(agent.chatId);

            final runsOn = world.agents.runsOnOf(agent.chatId);
            expect((runsOn?.model, runsOn?.effort), ('Hydrogen', 'medium'));
          },
        );
      },
    );

    group(
      'Given an Antigravity chat on Flash · low, reporting conversation c0ffee00-0000-4000-8000-000000000331, whose steps name it ran on gemini-3.8-flash-low, idle, picked to run on Hydrogen at medium and relaunched there, resuming its conversation, ready, and the server restarted before its agent wrote a step,',
      () {
        late PauseWorld after;
        late AgentView agent;

        setUpAll(() async {
          final before = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
          );
          agent = await antigravityIn(
            before,
            session: 'c0ffee00-0000-4000-8000-000000000331',
            model: 'gemini-3.8-flash',
            effort: 'low',
            state: 'idle',
          );
          final path = transcriptOf(before, agent);
          await before.picks!.pick(
            agent.chatId,
            model: 'Hydrogen',
            effort: 'medium',
          );
          await until(() => before.runsOf(agent.chatId).length == 2);
          await until(
            () =>
                (before.agents.agentOf(agent.chatId)?.id ?? agent.id) !=
                agent.id,
          );
          // Its launch labels the conversation it resumes.
          await before.labelSession(
            before.agents.agentOf(agent.chatId)!.id,
            sessionId: 'c0ffee00-0000-4000-8000-000000000331',
            path: path,
            source: 'resume',
          );
          await before.status(before.agents.agentOf(agent.chatId)!.id, 'idle');
          await until(
            () => before.agents.pickLinesOf(agent.chatId).isNotEmpty,
          );
          await before.close();
          after = await PauseWorld.start(
            builder,
            models: await listing(listed),
            picking: picking,
            core: before.core,
            terminals: before.terminals,
          );
          await until(() => after.agents.agentOf(agent.chatId) != null);
        });

        test(
          'when it\'s paused, '
          'then it still runs on Hydrogen · medium, never the Flash · low its earlier step names.',
          () async {
            await after.pauses.pause(agent.chatId);

            final runsOn = after.agents.runsOnOf(agent.chatId);
            expect((runsOn?.model, runsOn?.effort), ('Hydrogen', 'medium'));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
