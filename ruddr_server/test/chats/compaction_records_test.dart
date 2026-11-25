import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// A compaction across a restart (S165's records, S168's): a server before
/// S168 kept each compaction as its row, and its record takes up each one
/// still open as it stood, its foci, its frozen command and its handoff,
/// with what it held; one handed to hc is done only on its evidence, its
/// line written while the server was down too, a restart's rest none
/// (S175), and what comes for its agent waits behind its coordinator's.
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
      await until(
        () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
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

    /// Writes [row] as a server before S168 left it as it stopped
    /// (mechanics only).
    Future<void> leftByAStop(Compaction row) async {
      await Compaction.db.insertRow(sessionBuilder.build(), row);
    }

    /// Has [other] mail [text] to [agent] in [world], working, held on disk
    /// behind a compaction as S165's hold held it (mechanics only): the
    /// compaction [keptByS165] then leaves to S165's row alone.
    Future<void> heldMail(
      CompactionWorld world,
      AgentView agent,
      AgentView other,
      String text,
    ) async {
      // At work as its record has it: the compaction waits for its turn.
      await world.agents.until(
        agent.chatId,
        (record) => record.liveTerminal?.status == AgentState.working,
      );
      await world.compactor.compactMember(agent.chatId);
      await world.agents.sendToChat(agent.chatId, text, caller: other.id);
      await until(() => world.agents.recordOf(agent.chatId)?.held == 1);
    }

    /// Leaves [agent]'s record as a server before S168 stored it: its
    /// compaction kept in S165's row alone, and what it held on disk alone,
    /// in no batch of its record (mechanics only).
    Future<void> keptByS165(AgentView agent) async {
      final session = sessionBuilder.build();
      final chat = (await Chat.db.findById(session, agent.chatId))!;
      final record = AgentRows.storedOf(
        chat,
      )!.copyWith(compactions: [], batches: []);
      await Chat.db.updateRow(
        session,
        chat.copyWith(agentRecord: jsonEncode(record.toJson())),
        columns: (t) => [t.agentRecord],
      );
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

    /// The note an agent's [foci] go in as.
    String noteOf(List<String> foci) =>
        '<ruddr-watch>\n'
        'compacted as asked, to carry on from this focus:\n'
        '${foci.join('\n')}\n'
        '</ruddr-watch>';

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left a compaction an agent asked for with the focus "Keep A.", handed to hc with its handoff time unknown, holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          await heldMail(before, agent, other, 'Mail.');
          await before.close();
          await keptByS165(agent);
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.handing,
              key: 'a1b2c3d4e5f60718',
              command: '/compact Keep A.',
              foci: ['Keep A.'],
              typed: 1,
              asks: CompactionCause.agent,
            ),
          );
        });

        group(
          'when the server starts again, its context is read at 40,000 tokens and then at 8,000 with no compaction line, and the agent rests,',
          () {
            late List<String> typed;

            setUp(() async {
              final after = await startAgain(before, agent);
              await until(
                () => after.list.rowOf(agent.chatId)?.contextTokens == 40000,
              );
              await after.untilTailReads(agent.chatId, path);
              await appendLines(path, [
                claudeReply(
                  'r2',
                  'Summed up.',
                  DateTime.now().toUtc(),
                  tokens: 8000,
                ),
              ]);
              await until(
                () => after.list.rowOf(agent.chatId)?.contextTokens == 8000,
              );
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              typed = after.typedInto(agent.id);
            });

            test(
              'then the drop, both its readings after the restart, completes it: the mail goes in, and no /compact again.',
              () {
                expect(typed, ['Mail.']);
              },
            );
          },
        );

        group(
          'when the server starts again with lost answers settling after 300 ms, and the agent rests with no evidence of it,',
          () {
            late List<String> typed;
            late bool held;

            setUp(() async {
              final after = await startAgain(
                before,
                agent,
                settleAfter: const Duration(milliseconds: 300),
              );
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              await until(() => after.agents.unansweredIn(agent.id) == 0);
              typed = after.typedInto(agent.id);
              held = after.compactor.holds(agent.chatId);
            });

            test(
              'then, the wait over, it\'s asked again and typed again, with its focus.',
              () {
                expect(typed, ['/compact Keep A.']);
              },
            );

            test('then the mail still waits behind it.', () {
              expect(held, isTrue);
            });
          },
        );

        group(
          'when its compaction line is written while the server is down, the server starts again with lost answers settling after 300 ms, and the agent rests,',
          () {
            late List<String> typed;

            setUp(() async {
              await appendLines(path, [lineAt(DateTime.now().toUtc())]);
              final after = await startAgain(
                before,
                agent,
                settleAfter: const Duration(milliseconds: 300),
              );
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              typed = after.typedInto(agent.id);
            });

            test(
              'then its line completes it: the mail goes in, and no /compact again.',
              () {
                expect(typed, ['Mail.']);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left two compactions asked by agents, with "Keep A." and then "Keep B.", the later holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          await heldMail(before, agent, other, 'Mail.');
          await before.close();
          await keptByS165(agent);
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.asked,
              key: '0a0b0c0d0e0f0102',
              foci: ['Keep A.'],
              asks: CompactionCause.agent,
            ),
          );
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.asked,
              key: '1a1b1c1d1e1f1112',
              foci: ['Keep B.'],
              asks: CompactionCause.agent,
            ),
          );
        });

        group('when the server starts again and the agent rests,', () {
          late List<String> typed;
          late bool held;

          setUp(() async {
            final after = await startAgain(before, agent);
            await after.status(agent.id, 'idle');
            await until(() => after.typedInto(agent.id).isNotEmpty);
            await until(() => after.agents.unansweredIn(agent.id) == 0);
            typed = after.typedInto(agent.id);
            held = after.compactor.holds(agent.chatId);
          });

          test(
            'then they fold into one, whose /compact takes both foci in order.',
            () {
              expect(typed, ['/compact Keep A. Keep B.']);
            },
          );

          test('then the mail still waits behind it.', () {
            expect(held, isTrue);
          });
        });
      },
    );

    group(
      'Given a working Claude chat mailed "Mail.", and a stop that left a compaction an agent asked for with "Keep F." and "Keep G.", frozen with the command "/compact Keep F.", holding the mail,',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.status(agent.id, 'working');
          await heldMail(before, agent, other, 'Mail.');
          await before.close();
          await keptByS165(agent);
          await leftByAStop(
            Compaction(
              chatId: agent.chatId,
              cause: CompactionCause.agent,
              at: DateTime.now().toUtc(),
              state: CompactionState.frozen,
              key: '2a2b2c2d2e2f2122',
              command: '/compact Keep F.',
              foci: ['Keep F.', 'Keep G.'],
              typed: 1,
              asks: CompactionCause.agent,
            ),
          );
        });

        group(
          'when the server starts again, the agent rests, and its compaction line then comes,',
          () {
            late List<String> beforeItsLine;
            late bool heldBeforeItsLine;
            late List<String> typed;

            setUp(() async {
              final after = await startAgain(before, agent);
              await after.status(agent.id, 'idle');
              await until(() => after.typedInto(agent.id).isNotEmpty);
              await until(() => after.agents.unansweredIn(agent.id) == 0);
              beforeItsLine = after.typedInto(agent.id);
              heldBeforeItsLine = after.compactor.holds(agent.chatId);
              await after.untilTailReads(agent.chatId, path);
              await compactionLineOf(
                after,
                agent,
                path,
                at: DateTime.now().toUtc(),
              );
              await until(() => after.typedInto(agent.id).length > 2);
              typed = after.typedInto(agent.id);
            });

            test(
              'then it\'s handed to hc with exactly its written command.',
              () {
                expect(beforeItsLine, ['/compact Keep F.']);
              },
            );

            test('then the mail waits behind it till its line.', () {
              expect(heldBeforeItsLine, isTrue);
            });

            test(
              'then the focus its line didn\'t take goes in as a note, then the mail.',
              () {
                expect(typed, [
                  '/compact Keep F.',
                  noteOf(['Keep G.']),
                  'Mail.',
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat its coordinator asked to compact with the focus "Keep A.", its /compact taken by hc, the agent working on it, and mailed "Mail.",',
      () {
        late CompactionWorld before;
        late AgentView agent;
        late String path;
        late int typedBefore;

        setUp(() async {
          before = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await idleClaude(before);
          final other = await before.launch();
          await before.compactor.compactMember(agent.chatId, focus: 'Keep A.');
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
              held = after.compactor.holds(agent.chatId);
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
              expect(typed, ['Mail.']);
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
                expect(typed, ['Mail.']);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
