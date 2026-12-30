import 'package:ruddr_server/src/claude/claude_program.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

/// A chat's row tells when the idle rule will send its agent `/compact`
/// (SPEC §19, §22): its own answer, null whenever it won't.
void main() {
  withServerpod('The row\'s compactsAt', (builder, _) {
    /// Launches Claude in [world], idle, its transcript a scratch file whose
    /// one turn read [tokens] and ended at [end]; waits for its row to tell
    /// that end. Returns its agent and the file's path.
    Future<(AgentView, String)> idleAt(
      CompactionWorld world, {
      required int tokens,
      required DateTime end,
    }) async {
      final agent = await world.launch();
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, [
        claudeReply('reply', 'Written.', end, tokens: tokens),
        claudeTurnEnd('end', end),
      ]);
      await world.labelSession(agent.id, path);
      await world.status(agent.id, 'idle');
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.lastTurnEndedAt == end,
      );
      return (agent, path);
    }

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, and the 50-minute rule,',
      () {
        late CompactionWorld world;
        late DateTime end;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          end = DateTime.now().toUtc().subtract(const Duration(minutes: 10));
          (agent, _) = await idleAt(world, tokens: 160000, end: end);
        });

        test(
          'when you read its row, '
          'then it tells the rule\'s time: 50 minutes after the turn\'s end.',
          () {
            expect(
              world.rowOf(agent.chatId).compactsAt,
              end.add(const Duration(minutes: 50)),
            );
          },
        );
      },
    );

    test(
      'Given a Claude chat at 160000 tokens whose turn ended 10 minutes ago, and the 50-minute rule, '
      'when hc says it works beside the shell that turn left running, "1 shell still running", '
      'then its row tells the rule\'s time: 50 minutes after the turn\'s end (S896).',
      () async {
        final world = await CompactionWorld.start(builder);
        final end = DateTime.now().toUtc().subtract(
          const Duration(minutes: 10),
        );
        final agent = await world.launch();
        final path = '${(await scratchFolder()).path}/transcript.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'It runs.', end, tokens: 160000),
          claudeTurnEnd('end', end),
        ]);
        await world.labelSession(agent.id, path);

        await world.status(agent.id, 'working', msg: '1 shell still running');
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.compactsAt != null,
        );

        expect(
          world.rowOf(agent.chatId).compactsAt,
          end.add(const Duration(minutes: 50)),
        );
      },
    );

    group(
      'Given an idle Claude chat at 40000 tokens whose turn ended 10 minutes ago,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, _) = await idleAt(
            world,
            tokens: 40000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        test(
          'when you read its row, '
          'then it tells no time: the rule won\'t compact it.',
          () {
            expect(world.rowOf(agent.chatId).compactsAt, isNull);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, path) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        group('when its next turn ends,', () {
          late DateTime next;
          late DateTime? compactsAt;

          setUpAll(() async {
            next = DateTime.now().toUtc();
            await appendLines(path, [
              claudeReply('next', 'Written again.', next, tokens: 161000),
              claudeTurnEnd('next-end', next),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == next,
            );
            compactsAt = world.rowOf(agent.chatId).compactsAt;
          });

          test('then the time moves to 50 minutes after that end.', () {
            expect(compactsAt, next.add(const Duration(minutes: 50)));
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, _) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        group('when you turn its idle rule off,', () {
          late DateTime? compactsAt;

          setUpAll(() async {
            await world.agents.setAutoCompact(agent.chatId, false);
            await until(() => world.rowOf(agent.chatId).autoCompact == false);
            compactsAt = world.rowOf(agent.chatId).compactsAt;
          });

          test('then its row tells no time.', () {
            expect(compactsAt, isNull);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, _) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        group('when its agent stops and its terminal is removed,', () {
          late DateTime? compactsAt;

          setUpAll(() async {
            await world.agents.stop(agent.id);
            await until(() => world.rowOf(agent.chatId).agentId == null);
            compactsAt = world.rowOf(agent.chatId).compactsAt;
          });

          test('then its row tells no time: no agent will take it.', () {
            expect(compactsAt, isNull);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn just ended, and the idle rule timed at 300 milliseconds,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            idleAfter: const Duration(milliseconds: 300),
          );
          (agent, _) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc(),
          );
        });

        group('when the rule sends /compact,', () {
          late List<String> typed;
          late DateTime? compactsAt;

          setUpAll(() async {
            await until(() => world.typedInto(agent.id).isNotEmpty);
            typed = world.typedInto(agent.id);
            compactsAt = world.rowOf(agent.chatId).compactsAt;
          });

          test('then /compact went in.', () {
            expect(typed, ['/compact']);
          });

          test('then its row tells no time: the rule ran in this stretch.', () {
            expect(compactsAt, isNull);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time, and the 50-minute rule,',
      () {
        const idleAfter = Duration(minutes: 50);
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(builder, idleAfter: idleAfter);
          (agent, path) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        group(
          'when its turn starts again, its status working, your prompt coming 2 minutes ago and its reply at 161000 tokens a minute ago,',
          () {
            late DateTime reply;
            late ChatListRow row;

            setUpAll(() async {
              final now = DateTime.now().toUtc();
              reply = now.subtract(const Duration(minutes: 1));
              await world.status(agent.id, 'working');
              await appendLines(path, [
                claudePrompt(
                  'again',
                  'Go on.',
                  now.subtract(const Duration(minutes: 2)),
                ),
                claudeReply('working', 'Going on.', reply, tokens: 161000),
              ]);
              await until(
                () => world.rowOf(agent.chatId).contextTokens == 161000,
              );
              row = world.rowOf(agent.chatId);
            });

            test(
              'then its row keeps its cache warm until an hour after that reply, its latest request.',
              () {
                expect(
                  row.cacheWarmUntil,
                  reply.add(const ClaudeProgram().cacheLife),
                );
              },
            );

            test(
              'then its row tells no time for the rule: a turn is under way.',
              () {
                expect(row.compactsAt, isNull);
              },
            );
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time, and the 50-minute rule,',
      () {
        const idleAfter = Duration(minutes: 50);
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder, idleAfter: idleAfter);
          (agent, _) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        test(
          'when its status turns working, before its transcript tells a line, '
          'then its row tells no time for the rule.',
          () async {
            await world.status(agent.id, 'working');
            // Its row goes by its record, which hears hc's word after the
            // fleet shows it (S896).
            await world.agents.recordHeard(agent.chatId);

            expect(world.rowOf(agent.chatId).compactsAt, isNull);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, its row telling the rule\'s time, and the 50-minute rule,',
      () {
        const idleAfter = Duration(minutes: 50);
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(builder, idleAfter: idleAfter);
          (agent, path) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
        });

        test(
          'when your prompt comes after that end, while its status still tells it idle, '
          'then its row tells no time for the rule.',
          () async {
            final prompt = DateTime.now().toUtc();
            await appendLines(path, [claudePrompt('again', 'Go on.', prompt)]);
            await until(
              () => world.rowOf(agent.chatId).latestMessageAt == prompt,
            );

            expect(
              (
                world.agents.agentOf(agent.chatId)?.status?.state,
                world.rowOf(agent.chatId).compactsAt,
              ),
              (AgentState.idle, null),
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat at 160000 tokens working again since its turn ended 10 minutes ago, its status working and your prompt 2 minutes ago, and the 50-minute rule,',
      () {
        const idleAfter = Duration(minutes: 50);
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(builder, idleAfter: idleAfter);
          (agent, path) = await idleAt(
            world,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
          await world.status(agent.id, 'working');
          final prompt = DateTime.now().toUtc().subtract(
            const Duration(minutes: 2),
          );
          await appendLines(path, [claudePrompt('again', 'Go on.', prompt)]);
          await until(
            () => world.rowOf(agent.chatId).latestMessageAt == prompt,
          );
        });

        group('when its turn ends now and its status turns idle,', () {
          late DateTime next;
          late DateTime? compactsAt;

          setUpAll(() async {
            next = DateTime.now().toUtc();
            await appendLines(path, [
              claudeReply('done', 'Done.', next, tokens: 162000),
              claudeTurnEnd('done-end', next),
            ]);
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.lastTurnEndedAt == next,
            );
            await world.status(agent.id, 'idle');
            // As its record, which its row goes by, hears it too (S896).
            await world.agents.recordHeard(agent.chatId);
            compactsAt = world.rowOf(agent.chatId).compactsAt;
          });

          test('then its row tells the rule\'s time from that end.', () {
            expect(compactsAt, next.add(idleAfter));
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 10 minutes ago, your prompt after it a minute ago while its status still tells it idle, and the 50-minute rule,',
      () {
        const idleAfter = Duration(minutes: 50);
        late CompactionWorld before;
        late AgentView agent;
        late DateTime prompt;

        setUpAll(() async {
          before = await CompactionWorld.start(builder, idleAfter: idleAfter);
          final String path;
          (agent, path) = await idleAt(
            before,
            tokens: 160000,
            end: DateTime.now().toUtc().subtract(const Duration(minutes: 10)),
          );
          prompt = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
          await appendLines(path, [claudePrompt('again', 'Go on.', prompt)]);
          await until(
            () => before.rowOf(agent.chatId).latestMessageAt == prompt,
          );
          await before.close();
        });

        group('when the server starts again on the same terminals,', () {
          late CompactionWorld after;

          setUpAll(() async {
            after = await CompactionWorld.start(
              builder,
              idleAfter: idleAfter,
              core: before.core,
              terminals: before.terminals,
            );
            await after.list.summarized;
            await until(
              () =>
                  after.agents.agentOf(agent.chatId)?.status?.state ==
                  AgentState.idle,
            );
          });

          test(
            'then its row tells your prompt and still no time for the rule.',
            () {
              expect(
                (
                  after.rowOf(agent.chatId).latestMessageAt,
                  after.rowOf(agent.chatId).compactsAt,
                ),
                (prompt, null),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
