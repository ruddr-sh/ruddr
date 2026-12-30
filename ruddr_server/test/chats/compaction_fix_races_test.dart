import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/compactions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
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
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == at,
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
          world = await CompactionWorld.start(
            builder,
            pasteHold: const Duration(seconds: 1),
          );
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
              throw FakeHcError('finished', 'Not typed.');
            }
            if (method == 'terminal.send' && params['text'] == 'Second') {
              await secondReply.future;
              throw FakeHcError('finished', 'Not typed.');
            }
            return answer(method, params);
          };
          first = world.agents
              .sendToChat(agent.chatId, 'First')
              .then<Object?>(
                (_) => null,
                onError: (Object error) => error,
              );
          await until(() => world.typedInto(agent.id).contains('First'));
          second = world.agents
              .sendToChat(agent.chatId, 'Second')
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

      // The idle rule waits within its stretch, never dropped, and a
      // restart reads its record as it was (compaction.md, Each compactor
      // and One path).
      group(
        'Given an idle rule\'s compaction owed while the agent still reports working,',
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
                (it) =>
                    it.phase == m.CompactionPhase.owed &&
                    it.asked(m.CompactionFor.idle),
              ),
            );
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
                  () => after.typedInto(agent.id).contains('/compact'),
                );
                calls = after.typedInto(agent.id);
              });

              test(
                'then its /compact goes in, once, in that stretch.',
                () {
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
