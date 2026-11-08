import 'dart:async';

import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'What a refused send and a dropped idle attempt leave',
    (builder, _) {
      /// Launches Claude in [world] with a transcript of one reply read at
      /// [tokens] and its turn's end at [at], reported [state] by hc.
      Future<(AgentView, String)> chatOf(
        CompactionWorld world, {
        required int tokens,
        required DateTime at,
        required String state,
      }) async {
        final agent = await world.launch();
        await world.status(agent.id, state);
        final path = '${(await scratchFolder()).path}/chat.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: tokens),
          claudeTurnEnd('end', at),
        ]);
        await world.labelSession(agent.id, path);
        await until(
          () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at,
        );
        return (agent, path);
      }

      group(
        'Given an idle Claude chat, a send hc took whose turn has not ended yet, and a later send hc refused,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;
          Object? refusal;

          setUpAll(() async {
            world = await CompactionWorld.start(builder);
            (agent, path) = await chatOf(
              world,
              tokens: 40000,
              at: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
              state: 'idle',
            );
            await world.agents.send(agent.id, 'Taken.');
            world.terminals.refuseSend = 'blocked';
            try {
              await world.agents.send(agent.id, 'Refused.');
            } on Object catch (error) {
              refusal = error;
            }
            world.terminals.refuseSend = null;
          });

          group('when you compact it, and the taken send\'s turn then ends,', () {
            late DateTime turnEnd;
            late List<Compaction> records;

            setUpAll(() async {
              await world.compactor.compact(agent.chatId);
              turnEnd = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('taken', 'Took it.', turnEnd, tokens: 41000),
                claudeTurnEnd('taken-end', turnEnd),
              ]);
              await until(() => world.typedInto(agent.id).contains('/compact'));
              records = await Compaction.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              );
            });

            test(
              'then its /compact waited for that turn\'s end, recorded no sooner.',
              () {
                expect(refusal, isA<AgentException>());
                expect(records, hasLength(1));
                expect(records.single.at.isBefore(turnEnd), isFalse);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat at 160000 tokens whose turn ended 51 minutes ago, its idle compaction dropped as hc still tells it working,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;
          late DateTime ended;

          setUpAll(() async {
            world = await CompactionWorld.start(builder);
            ended = DateTime.now().toUtc().subtract(
              const Duration(minutes: 51),
            );
            (agent, path) = await chatOf(
              world,
              tokens: 160000,
              at: ended,
              state: 'working',
            );
            await until(
              () => world.logLines.contains(
                'chat ${agent.chatId} was not idle at its idle compaction: '
                'dropped',
              ),
            );
          });

          group(
            'when a compaction you typed in its terminal comes 5 minutes after that turn\'s end,',
            () {
              late List<ChatItem> lines;

              setUpAll(() async {
                await appendLines(path, [
                  claudeCompaction(
                    'typed',
                    ended.add(const Duration(minutes: 5)),
                    trigger: 'manual',
                    before: 160000,
                    after: 12000,
                  ),
                ]);
                await until(
                  () => world.list.rowOf(agent.chatId)?.contextTokens == 12000,
                );
                lines = [
                  for (final item in (await world.streams.page(
                    agent.chatId,
                  )).items)
                    if (item.kind == ChatItemKind.compaction) item,
                ];
              });

              test(
                'then its line is yours: the dropped attempt names none.',
                () {
                  expect(
                    [for (final line in lines) (line.id, line.compactionCause)],
                    [('typed', CompactionCause.you)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            (agent, _) = await chatOf(
              world,
              tokens: 160000,
              at: DateTime.now().toUtc().subtract(const Duration(minutes: 51)),
              state: 'idle',
            );
          });

          group(
            'when the idle rule\'s /compact is refused by hc as blocked,',
            () {
              late List<Compaction> records;

              setUpAll(() async {
                await world.compactor.close();
                world.terminals.refuseSend = 'blocked';
                final due = Compactor(
                  agents: world.agents,
                  transcripts: world.transcripts,
                  list: world.list,
                  log: world.log,
                  logLine: world.logLines.add,
                );
                addTearDown(due.close);
                due.start();
                try {
                  await until(
                    () => world.logLines.contains(
                      'chat ${agent.chatId} was not idle at its idle compaction: '
                      'dropped',
                    ),
                  );
                } on TimeoutException {
                  // Capture a refusal whose dropped attempt was not kept.
                }
                records = await Compaction.db.find(
                  builder.build(),
                  where: (t) => t.chatId.equals(agent.chatId),
                );
              });

              test(
                'then the server keeps its stretch dropped on disk, with no record of a /compact that went in.',
                () {
                  expect(
                    [for (final row in records) (row.cause, row.dropped)],
                    [(CompactionCause.idle, true)],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
