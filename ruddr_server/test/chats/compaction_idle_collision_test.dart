import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'An idle attempt meeting another Compact',
    (builder, _) {
      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, your Compact gone in,',
        () {
          late CompactionWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            agent = await before.launch();
            final ended = DateTime.now().toUtc().subtract(
              const Duration(minutes: 51),
            );
            final path = '${(await scratchFolder()).path}/idle.jsonl';
            await writeLines(path, [
              claudeReply('reply', 'Ready.', ended, tokens: 160000),
              claudeTurnEnd('end', ended),
            ]);
            await before.labelSession(agent.id, path);
            await before.status(agent.id, 'idle');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == ended,
            );
            await before.compactor.compact(agent.chatId);
            await until(() => before.typedInto(agent.id).contains('/compact'));
          });

          group(
            'when the idle rule then comes due in its stretch, and the server restarts before a new turn ends,',
            () {
              late List<m.CompactionFor> asks;
              late List<String> calls;

              setUpAll(() async {
                // The idle rule at 50 minutes, overdue in this stretch.
                await before.compactor.close();
                final due = Compactor(
                  agents: before.agents,
                  transcripts: before.transcripts,
                  list: before.list,
                  log: before.log,
                );
                addTearDown(due.close);
                due.start();
                await before.agents.until(
                  agent.chatId,
                  (record) => record.compactions.any(
                    (it) => it.open && it.asked(m.CompactionFor.idle),
                  ),
                );
                await until(() => before.agents.unansweredIn(agent.id) == 0);
                await due.close();
                await before.close();
                final after = await CompactionWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await rowRead(
                  after.list,
                  agent.chatId,
                  (row) => row.lastTurnEndedAt != null,
                );
                try {
                  await until(
                    () => after.typedInto(agent.id).length > 1,
                    within: absentFor,
                  );
                } on TimeoutException {
                  // The stretch's idle ask is in its open compaction already.
                }
                asks = [
                  for (final ask
                      in after.agents
                          .recordOf(agent.chatId)!
                          .compactions
                          .last
                          .asks)
                    ask.cause,
                ];
                calls = after.typedInto(agent.id);
              });

              test(
                'then one open compaction answers both asks, yours first.',
                () {
                  expect(asks, [m.CompactionFor.you, m.CompactionFor.idle]);
                },
              );

              test('then only one /compact was typed.', () {
                expect(calls, ['/compact']);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
