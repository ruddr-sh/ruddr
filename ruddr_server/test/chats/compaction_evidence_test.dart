import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// A coordinator's compaction of its member ends on any of a compaction's
/// proofs, as every compaction does (compaction.md, One path; S175's rule
/// gone): its transcript's compaction line, its context read lower between
/// two readings after its `/compact` went in, or its agent working on it
/// and then resting, for Claude and Codex alike.
void main() {
  withServerpod('A compaction\'s evidence', (sessionBuilder, endpoints) {
    /// Launches [kind] in [world] at a transcript of [lines], labelled as
    /// its session's, idle, and waits for its row to tell its turn's end.
    /// Returns the agent and the transcript's path.
    Future<(AgentView, String)> idleIn(
      CompactionWorld world,
      AgentKind kind,
      List<String> lines,
    ) async {
      final agent = await world.launch(kind: kind);
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt != null,
      );
      await world.status(agent.id, 'idle');
      return (agent, path);
    }

    /// Has [agent]'s coordinator compact it, and waits until hc took its
    /// `/compact`, its row dating its compaction (mechanics only).
    Future<void> compacted(CompactionWorld world, AgentView agent) async {
      await world.compactor.compactMember(agent.chatId);
      await until(() => world.typedInto(agent.id).isNotEmpty);
      await until(() => world.agents.unansweredIn(agent.id) == 0);
      await until(
        () => world.list.rowOf(agent.chatId)?.compactingSince != null,
      );
    }

    /// Has hc tell [agent] working, then idle, and waits until its record
    /// heard the rest (mechanics only).
    Future<void> worksAndRests(CompactionWorld world, AgentView agent) async {
      final before = world.agents.recordOf(agent.chatId)!.liveTerminal!;
      await world.status(agent.id, 'working');
      await world.status(agent.id, 'idle');
      await world.agents.until(agent.chatId, (record) {
        final live = record.liveTerminal;
        return live != null &&
            live.lastReady > live.lastWorking &&
            live.lastWorking > before.reports;
      });
    }

    group(
      'Given an idle Claude chat at 40,000 tokens whose coordinator\'s /compact hc took,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleIn(world, AgentKind.claude, [
            claudeReply('r1', 'Written.', at, tokens: 40000),
            claudeTurnEnd('e1', at.add(const Duration(milliseconds: 1))),
          ]);
          await compacted(world, agent);
        });

        test(
          'when its agent works on it and rests, '
          'then its row no longer says it compacts.',
          () async {
            await worksAndRests(world, agent);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );

        test(
          'when its compaction line comes, '
          'then its row no longer says it compacts.',
          () async {
            await appendLines(path, [
              claudeCompaction(
                'c1',
                DateTime.now().toUtc(),
                trigger: 'manual',
                before: 40000,
                after: 8000,
              ),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );

        test(
          'when its context is read at 40,000 tokens and then at 8,000, with no compaction line, '
          'then its row no longer says it compacts.',
          () async {
            final now = DateTime.now().toUtc();
            await appendLines(path, [
              claudeReply('r2', 'Summing up.', now, tokens: 40000),
            ]);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Summing up.',
            );
            await appendLines(path, [
              claudeReply(
                'r3',
                'Summed up.',
                now.add(const Duration(milliseconds: 1)),
                tokens: 8000,
              ),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );
      },
    );

    group(
      'Given an idle Codex chat at 40,000 tokens whose coordinator\'s /compact hc took,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleIn(world, AgentKind.codex, [
            codexSessionMeta('codex-evidence', at),
            codexPrompt('p1', 'Write it.', at),
            codexReply('r1', 'Written.', at),
            codexTokenCount(40000, at),
            codexTurnEnd(at.add(const Duration(milliseconds: 1))),
          ]);
          await compacted(world, agent);
        });

        test(
          'when its agent works on it and rests, '
          'then its row no longer says it compacts.',
          () async {
            await worksAndRests(world, agent);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );

        test(
          'when its compaction line comes, '
          'then its row no longer says it compacts.',
          () async {
            await appendLines(path, [
              codexCompaction('c1', DateTime.now().toUtc()),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );

        test(
          'when its context is read at 40,000 tokens and then at 8,000, with no compaction line, '
          'then its row no longer says it compacts.',
          () async {
            final now = DateTime.now().toUtc();
            // Read one at a time, as the tail tells the newest of a read.
            await appendLines(path, [
              codexReply('r2', 'Summing up.', now),
              codexTokenCount(40000, now),
            ]);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Summing up.',
            );
            await appendLines(path, [
              codexTokenCount(8000, now.add(const Duration(milliseconds: 1))),
            ]);
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince == null,
            );

            expect(
              world.agents.recordOf(agent.chatId)?.phase,
              isNot(m.AgentPhase.compacting),
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose coordinator compacts it, in a turn of yours,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleIn(world, AgentKind.claude, [
            claudeReply('r1', 'Written.', at, tokens: 20000),
            claudeTurnEnd('e1', at.add(const Duration(milliseconds: 1))),
          ]);
          await world.agents.sendToChat(agent.chatId, 'Go on.');
          await world.status(agent.id, 'working');
          await world.compactor.compactMember(agent.chatId);
        });

        group(
          'when its context is read at 40,000 tokens and then at 8,000 while its turn runs, and its turn then ends,',
          () {
            late List<String> typed;
            late m.AgentPhase? phase;

            setUp(() async {
              final now = DateTime.now().toUtc();
              await appendLines(path, [
                claudePrompt('p2', 'Go on.', now),
                claudeReply('r2', 'Reading.', now, tokens: 40000),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 40000,
              );
              await appendLines(path, [
                claudeReply(
                  'r3',
                  'Read.',
                  now.add(const Duration(milliseconds: 1)),
                  tokens: 8000,
                ),
                claudeTurnEnd('e2', now.add(const Duration(milliseconds: 2))),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              await world.status(agent.id, 'idle');
              // Its /compact handed to hc, or gone with none.
              await world.agents.until(agent.chatId, (record) {
                final it = record.compactions.last;
                return it.handed || !it.open;
              });
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              typed = world.typedInto(agent.id);
              phase = world.agents.recordOf(agent.chatId)?.phase;
            });

            test(
              'then its /compact goes in at its rest, the drop before it no evidence of it.',
              () {
                expect(
                  [typed, phase],
                  [
                    ['Go on.', '/compact'],
                    m.AgentPhase.compacting,
                  ],
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
