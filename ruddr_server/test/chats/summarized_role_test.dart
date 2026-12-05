import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart';

/// A summary sends a chat's role again only to an agent that takes its
/// role as text (other-agents/p8 B; S259): the server labels its terminal
/// summarized (LaunchRecipe.summarizedLabel) as its transcript tells a
/// compaction. An agent whose launch gives it its role, as Claude's, keeps
/// it through a summary, so nothing labels it.
void main() {
  withServerpod('A summary and the role', (sessionBuilder, _) {
    group('Given a Claude chat at work, whose launch gives it its role,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        await world.report(agent.id, 'working');
      });

      group(
        'when its transcript tells a compaction at 09:00, then its reply "Compacted." at 09:01, and the chat list reads them,',
        () {
          setUpAll(() async {
            await world.recordFor(agent, [
              claudeCompaction(
                'summarized-compaction',
                DateTime.utc(2026, 12, 3, 9),
                trigger: 'auto',
                before: 150000,
                after: 20000,
              ),
              claudeReply(
                'summarized-reply',
                'Compacted.',
                DateTime.utc(2026, 12, 3, 9, 1),
                tokens: 20000,
              ),
            ], session: 'c0ffee00-0000-4000-8000-000000000316');
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage == 'Compacted.',
            );
            // Each hc call the server made as it read them, answered.
            await world.agents.gateway.read(agent.id);
          });

          test('then its terminal is labelled with no summary.', () {
            expect(
              (world.terminals.records[agent.id]!['labels']! as Map).keys,
              isNot(contains(LaunchRecipe.summarizedLabel)),
            );
          });
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
