import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// A compaction across a restart (compaction.md, One path): a restart reads
/// its record as it was, and none is done without its proof, its line
/// written while the server was down too; a rest the server didn't see
/// is none, and what comes for its agent waits behind its coordinator's.
void main() {
  withServerpod('A compaction across a restart', (sessionBuilder, _) {
    /// Launches Claude in [world] on a transcript whose turn ended at
    /// 40,000 tokens, idle; returns it and the transcript's path
    /// (mechanics only).
    Future<(AgentView, String)> idleClaude(CompactionWorld world) async {
      final agent = await world.launch();
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      final end = DateTime.now().toUtc();
      await writeLines(path, [
        claudePrompt('p1', 'Write it.', end),
        claudeReply('r1', 'Written.', end, tokens: 40000),
        claudeTurnEnd('e1', end),
      ]);
      await world.labelSession(agent.id, path);
      await world.status(agent.id, 'idle');
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt != null,
      );
      return (agent, path);
    }

    /// [agent]'s compaction line at [at], from 40,000 to 8,000 tokens.
    String lineAt(DateTime at) => claudeCompaction(
      'c${at.microsecondsSinceEpoch}',
      at,
      trigger: 'manual',
      before: 40000,
      after: 8000,
    );

    /// Writes [agent]'s compaction line at [at] and waits for its row to
    /// read it (mechanics only).
    Future<void> compactionLineOf(
      CompactionWorld world,
      AgentView agent,
      String path, {
      required DateTime at,
    }) async {
      await appendLines(path, [lineAt(at)]);
      await until(() => world.list.rowOf(agent.chatId)?.contextTokens == 8000);
    }

    /// Starts the server again after [before], on its core and terminals,
    /// lost answers settling after [settleAfter], and waits until [agent]'s
    /// row is back (mechanics only).
    Future<CompactionWorld> startAgain(
      CompactionWorld before,
      AgentView agent, {
      Duration settleAfter = const Duration(seconds: 10),
    }) async {
      final after = await CompactionWorld.start(
        sessionBuilder,
        core: before.core,
        terminals: before.terminals,
        settleAfter: settleAfter,
      );
      await until(() => after.agents.agentOf(agent.chatId) != null);
      return after;
    }

    group(
      'Given a Claude chat its coordinator asked to compact, its /compact taken by hc, the agent working on it, and mailed "Mail.",',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;
        late int typedBefore;
        late AgentView other;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          other = await before.launch();
          await before.compactor.compactMember(agent.chatId);
          await until(() => before.typedInto(agent.id).isNotEmpty);
          await until(() => before.agents.unansweredIn(agent.id) == 0);
          await before.status(agent.id, 'working');
          await before.agents.sendToChat(
            agent.chatId,
            'Mail.',
            caller: other.id,
          );
          typedBefore = before.typedInto(agent.id).length;
          await before.close();
        });

        group(
          'when the server starts again with hc saying the agent rests, with no evidence of it,',
          () {
            late bool held;
            late m.AgentPhase? phase;

            setUp(() async {
              // At rest in hc's snapshot, as the server finds it.
              before.terminals.status(agent.id, 'idle');
              final after = await startAgain(before, agent);
              await after.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.status == AgentState.idle,
              );
              held = await after.compactor.holds(agent.chatId);
              phase = after.agents.recordOf(agent.chatId)?.phase;
            });

            test(
              'then it is still compacting, and the mail waits behind it.',
              () {
                expect([phase, held], [m.AgentPhase.compacting, isTrue]);
              },
            );
          },
        );

        group(
          'when the server starts again with hc saying the agent rests, and its compaction line comes,',
          () {
            late List<String> typed;

            setUp(() async {
              before.terminals.status(agent.id, 'idle');
              final after = await startAgain(before, agent);
              await after.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.status == AgentState.idle,
              );
              await after.untilTailReads(agent.chatId, path);
              await compactionLineOf(
                after,
                agent,
                path,
                at: DateTime.now().toUtc(),
              );
              await until(
                () => after.typedInto(agent.id).length > typedBefore,
              );
              typed = after.typedInto(agent.id).skip(typedBefore).toList();
            });

            test('then the mail goes in, and no /compact again.', () {
              expect(typed, ['<hc from="${other.id}">Mail.</hc>']);
            });
          },
        );

        group(
          'when its compaction line is written while the server is down, and the server starts again with hc saying the agent rests,',
          () {
            late List<String> typed;

            setUp(() async {
              await appendLines(path, [lineAt(DateTime.now().toUtc())]);
              before.terminals.status(agent.id, 'idle');
              final after = await startAgain(before, agent);
              await until(
                () => after.typedInto(agent.id).length > typedBefore,
              );
              typed = after.typedInto(agent.id).skip(typedBefore).toList();
            });

            test(
              'then its line completes it: the mail goes in, and no /compact again.',
              () {
                expect(typed, ['<hc from="${other.id}">Mail.</hc>']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose /compact you asked for went in with a limit of 8 seconds, and the server stopped before it,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUp(() async {
          before = await CompactionWorld.start(
            sessionBuilder,
            compactionLimit: const Duration(seconds: 8),
          );
          (agent, _) = await idleClaude(before);
          await before.compactor.compact(agent.chatId);
          await until(() => before.typedInto(agent.id).contains('/compact'));
          await until(() => before.agents.unansweredIn(agent.id) == 0);
          await before.close();
        });

        test(
          'when the server starts again, with hc saying the agent rests, and its limit then passes with no proof, '
          'then it is open after the restart, and ends not seen at its limit, no /compact again.',
          () async {
            final after = await startAgain(before, agent);
            final open = after.agents
                .recordOf(agent.chatId)!
                .compactions
                .single
                .open;
            final ended = await after.agents.until(
              agent.chatId,
              (record) => !record.compactions.single.open,
            );

            expect(
              [
                open,
                ended?.compactions.single.phase,
                after.typedInto(agent.id),
              ],
              [
                isTrue,
                m.CompactionPhase.notSeen,
                ['/compact'],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
