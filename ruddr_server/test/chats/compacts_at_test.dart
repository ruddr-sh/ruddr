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
      await until(() => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == end);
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
            await until(
              () => world.rowOf(agent.chatId).lastTurnEndedAt == next,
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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
