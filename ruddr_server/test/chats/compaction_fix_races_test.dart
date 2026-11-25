import 'dart:async';

import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod(
    'Compaction after concurrent changes',
    (builder, _) {
      Future<(AgentView, String)> idleChat(
        CompactionWorld world, {
        int tokens = 40000,
        Duration ago = const Duration(seconds: 5),
      }) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc().subtract(ago);
        final path = '${(await scratchFolder()).path}/idle.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: tokens),
          claudeTurnEnd('end', at),
        ]);
        await world.labelSession(agent.id, path);
        await world.status(agent.id, 'idle');
        await until(
          () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at,
        );
        return (agent, path);
      }

      group('Given two sends whose answers are still pending on an idle chat,', () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> firstReply;
        late Completer<void> secondReply;
        late Future<Object?> first;
        late Future<Object?> second;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, _) = await idleChat(world);
          firstReply = Completer<void>();
          secondReply = Completer<void>();
          addTearDown(() {
            if (!firstReply.isCompleted) firstReply.complete();
            if (!secondReply.isCompleted) secondReply.complete();
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && params['text'] == 'First') {
              await firstReply.future;
              throw FakeHcError('blocked', 'Not typed.');
            }
            if (method == 'terminal.send' && params['text'] == 'Second') {
              await secondReply.future;
              throw FakeHcError('blocked', 'Not typed.');
            }
            return answer(method, params);
          };
          first = world.agents
              .send(agent.id, 'First')
              .then<Object?>(
                (_) => null,
                onError: (Object error) => error,
              );
          await until(() => world.typedInto(agent.id).contains('First'));
          second = world.agents
              .send(agent.id, 'Second')
              .then<Object?>(
                (_) => null,
                onError: (Object error) => error,
              );
          await until(() => world.typedInto(agent.id).contains('Second'));
        });

        group('when hc refuses them in send order and you ask to compact,', () {
          late List<Object?> outcomes;
          late List<String> calls;

          setUpAll(() async {
            firstReply.complete();
            final firstOutcome = await first;
            secondReply.complete();
            final secondOutcome = await second;
            outcomes = [firstOutcome, secondOutcome];
            await until(() => world.agents.unansweredIn(agent.id) == 0);
            await world.compactor.compact(agent.chatId);
            try {
              await until(() => world.typedInto(agent.id).contains('/compact'));
            } on TimeoutException {
              // Capture a requested compaction left waiting after two refusals.
            }
            calls = world.typedInto(agent.id);
          });

          test('then both sends report their refusals.', () {
            expect(outcomes, everyElement(isA<AgentException>()));
          });

          test(
            'then neither refused send leaves a nonexistent turn blocking Compact.',
            () {
              expect(calls, ['First', 'Second', '/compact']);
            },
          );
        });
      });

      group(
        'Given an idle rule dropped while the agent still reports working,',
        () {
          late CompactionWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(hours: 1),
            );
            (agent, _) = await idleChat(
              before,
              tokens: 160000,
              ago: const Duration(minutes: 51),
            );
            await before.status(agent.id, 'working');
            await before.compactor.close();
            final dropped = Completer<void>();
            final due = Compactor(
              agents: before.agents,
              transcripts: before.transcripts,
              list: before.list,
              log: before.log,
              logLine: (line) {
                if (line.contains('dropped') && !dropped.isCompleted) {
                  dropped.complete();
                }
              },
            );
            addTearDown(due.close);
            due.start();
            await dropped.future;
            await due.close();
            await before.close();
          });

          group(
            'when the server restarts and hc reports idle without a new turn ending,',
            () {
              late List<String> calls;

              setUpAll(() async {
                before.terminals.status(agent.id, 'idle');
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
                    () => after.typedInto(agent.id).contains('/compact'),
                    within: absentFor,
                  );
                } on TimeoutException {
                  // The dropped rule waits until the next idle stretch.
                }
                calls = after.typedInto(agent.id);
              });

              test(
                'then the dropped idle compaction stays dropped for that stretch.',
                () {
                  expect(calls, isEmpty);
                },
              );
            },
          );
        },
      );

      group(
        'Given Compact waiting while a newly busy chat makes its first attempt drop,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;
          late Completer<void> removeRecord;
          late Completer<void> removed;
          late List<String> logs;

          setUpAll(() async {
            world = await CompactionWorld.start(builder);
            (agent, path) = await idleChat(world);
            await world.compactor.close();
            final writeRecord = Completer<void>();
            final writing = Completer<void>();
            final removing = Completer<void>();
            removeRecord = Completer<void>();
            removed = Completer<void>();
            addTearDown(() {
              if (!writeRecord.isCompleted) writeRecord.complete();
              if (!removeRecord.isCompleted) removeRecord.complete();
            });
            // Your Compact writes its row as its /compact is handed to hc
            // (S168), then, as it didn't go in, its row written back as
            // asked.
            var operation = 0;
            final log = CompactionLog(
              withSession: <T>(Future<T> Function(Session) action) async {
                final current = ++operation;
                if (current == 1) {
                  writing.complete();
                  await writeRecord.future;
                } else if (current == 2) {
                  removing.complete();
                  await removeRecord.future;
                }
                final result = await action(builder.build());
                if (current == 2) removed.complete();
                return result;
              },
            );
            logs = [];
            final compactor = Compactor(
              agents: world.agents,
              transcripts: world.transcripts,
              list: world.list,
              log: log,
              logLine: logs.add,
            );
            addTearDown(compactor.close);
            compactor.start();
            final asked = compactor.compact(agent.chatId);
            await writing.future;
            await world.status(agent.id, 'working');
            writeRecord.complete();
            await asked;
            await removing.future;
          });

          group(
            'when its turn ends and it becomes idle before its record is written back as frozen,',
            () {
              late List<String> calls;

              setUpAll(() async {
                final at = DateTime.now().toUtc();
                await appendLines(path, [
                  claudeReply('reply-2', 'Done.', at, tokens: 41000),
                  claudeTurnEnd('end-2', at),
                ]);
                await world.status(agent.id, 'idle');
                await until(
                  () => world.list.rowOf(agent.chatId)?.lastTurnEndedAt == at,
                );
                await pumpEventQueue();
                removeRecord.complete();
                await removed.future;
                try {
                  await until(
                    () => world.typedInto(agent.id).contains('/compact'),
                  );
                } on TimeoutException {
                  // Capture the Compact request left waiting with nothing left to wait for.
                }
                calls = world.typedInto(agent.id);
              });

              test(
                'then the requested compaction goes in without needing another event.',
                () {
                  expect(logs, isEmpty);
                  expect(calls, ['/compact']);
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
