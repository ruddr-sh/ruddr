import 'dart:async';

import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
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
        'Given the idle timer fires while your requested Compact is writing its record,',
        () {
          late CompactionWorld before;
          late AgentView agent;
          late List<Compaction> records;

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
            await until(
              () => before.list.rowOf(agent.chatId)?.lastTurnEndedAt == ended,
            );
            await before.compactor.close();

            final writing = Completer<void>();
            final release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            // Your Compact's ask writes its row first (S165); the write of
            // its frozen record waits.
            var writes = 0;
            final log = CompactionLog(
              withSession: <T>(Future<T> Function(Session) action) async {
                if (++writes == 2 && !writing.isCompleted) {
                  writing.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            final due = Compactor(
              agents: before.agents,
              transcripts: before.transcripts,
              list: before.list,
              log: log,
            );
            addTearDown(due.close);
            due.start();
            final asked = due.compact(agent.chatId);
            await writing.future;
            // The overdue timer runs while the requested Compact's write waits.
            await pumpEventQueue();
            release.complete();
            await asked;
            await until(() => before.typedInto(agent.id).contains('/compact'));
            await until(() => before.agents.unansweredIn(agent.id) == 0);
            await pumpEventQueue();
            records = await Compaction.db.find(
              builder.build(),
              where: (t) => t.chatId.equals(agent.chatId),
            );
            await due.close();
            await before.close();
          });

          group('when the server restarts before a new turn ends,', () {
            late List<String> calls;

            setUpAll(() async {
              final after = await CompactionWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(
                () => after.list.rowOf(agent.chatId)?.lastTurnEndedAt != null,
              );
              try {
                await until(
                  () => after.typedInto(agent.id).length > 1,
                  within: absentFor,
                );
              } on TimeoutException {
                // The timer already had its attempt in this idle stretch.
              }
              calls = after.typedInto(agent.id);
            });

            test('then the idle attempt was kept as dropped on disk.', () {
              expect(
                [
                  for (final row in records)
                    if (row.cause == CompactionCause.idle) row.dropped,
                ],
                [true],
              );
            });

            test('then only your requested Compact was typed.', () {
              expect(calls, ['/compact']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
