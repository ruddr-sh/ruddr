import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod('A Compact you asked for', (builder, _) {
    /// Launches Claude in [world], idle, its last turn ended 5 seconds ago
    /// at [tokens].
    Future<AgentView> idleChat(
      CompactionWorld world, {
      required int tokens,
    }) async {
      final agent = await world.launch();
      final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
      final path = '${(await scratchFolder()).path}/idle.jsonl';
      await writeLines(path, [
        claudeReply(
          'reply',
          'Ready.',
          at.subtract(const Duration(seconds: 1)),
          tokens: tokens,
        ),
        claudeTurnEnd('end', at),
      ]);
      await world.labelSession(agent.id, path);
      await world.status(agent.id, 'idle');
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == at,
      );
      return agent;
    }

    group(
      'Given an idle Claude chat whose /compact you asked for went in,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          agent = await idleChat(world, tokens: 40000);
          await world.compactor.compact(agent.chatId);
          await until(() => world.typedInto(agent.id).contains('/compact'));
        });

        group('when its agent then stops,', () {
          setUpAll(() async {
            await world.agents.stop(agent.id);
            await until(
              () => world.agents.rowOf(agent.chatId)?.endedAt != null,
            );
          });

          test(
            'then the server says nothing of a /compact left waiting for it.',
            () {
              expect(
                world.logLines,
                isNot(
                  contains(
                    'chat ${agent.chatId}\'s agent ended before its /compact '
                    'went in',
                  ),
                ),
              );
            },
          );
        });
      },
    );

    group(
      'Given an idle Claude chat whose /compact hc refuses as blocked,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          agent = await idleChat(world, tokens: 40000);
          world.terminals.refuseSend = 'blocked';
        });

        group('when you compact it,', () {
          late List<Compaction> records;
          late m.CompactionPhase? phase;

          setUpAll(() async {
            await world.compactor.compact(agent.chatId);
            // hc refused its `/compact`: owed again, for a later ready.
            final record = await world.agents.until(
              agent.chatId,
              (record) => record.compactions.any(
                (it) => it.phase == m.CompactionPhase.owed && it.waitsAfter > 0,
              ),
            );
            phase = record?.compactions.last.phase;
            records = await world.historyOf(agent.chatId);
          });

          test(
            'then no history row names it, to claim a later compaction line.',
            () {
              expect(records, isEmpty);
            },
          );

          test('then its record owes it again.', () {
            expect(phase, m.CompactionPhase.owed);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
