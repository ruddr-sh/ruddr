import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';

void main() {
  withServerpod('Sends answered out of order', (builder, _) {
    group(
      'Given an idle chat with an earlier send awaiting hc and a later send already accepted,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;
        late Completer<void> refuseFirst;
        late Future<Object?> first;

        setUpAll(() async {
          world = await CompactionWorld.start(
            builder,
            pasteHold: const Duration(seconds: 1),
          );
          agent = await world.launch();
          final ended = DateTime.now().toUtc().subtract(
            const Duration(seconds: 5),
          );
          path = '${(await scratchFolder()).path}/idle.jsonl';
          await writeLines(path, [
            claudeReply('reply', 'Ready.', ended, tokens: 40000),
            claudeTurnEnd('end', ended),
          ]);
          await world.labelSession(agent.id, path);
          await world.status(agent.id, 'idle');
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == ended,
          );

          refuseFirst = Completer<void>();
          addTearDown(() {
            if (!refuseFirst.isCompleted) refuseFirst.complete();
          });
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && params['text'] == 'First') {
              await refuseFirst.future;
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
          await world.agents.sendToChat(agent.chatId, 'Second');
        });

        group(
          'when hc refuses the earlier send and you request Compact before the later turn ends,',
          () {
            late Object? refusal;
            late List<String> beforeEnd;
            late List<String> afterEnd;

            setUpAll(() async {
              refuseFirst.complete();
              refusal = await first;
              await until(() => world.agents.unansweredIn(agent.id) == 0);
              await world.compactor.compact(agent.chatId);
              try {
                await until(
                  () => world.typedInto(agent.id).contains('/compact'),
                  within: absentFor,
                );
              } on TimeoutException {
                // The accepted second send still needs its turn to end.
              }
              beforeEnd = world.typedInto(agent.id);

              final ended = DateTime.now().toUtc();
              await appendLines(path, [
                claudePrompt('second-prompt', 'Second', ended),
                claudeReply('second-reply', 'Done.', ended, tokens: 41000),
                claudeTurnEnd('second-end', ended),
              ]);
              await until(() => world.typedInto(agent.id).contains('/compact'));
              afterEnd = world.typedInto(agent.id);
            });

            test(
              'then that refusal cannot release Compact ahead of the accepted send.',
              () {
                expect(refusal, isA<AgentException>());
                expect(beforeEnd, ['First', 'Second']);
              },
            );

            test(
              'then Compact goes in once the accepted send has finished.',
              () {
                expect(afterEnd, ['First', 'Second', '/compact']);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
