import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeDequeue, claudeEnqueue, claudePrompt, claudeReply;
import 'support/pause_world.dart';

/// What Claude's queue took outlasts a restart (SPEC §21): the line its
/// dequeue records lets no other message go, even when the server was down
/// in between.
void main() {
  withServerpod('A dequeue across a restart', (builder, _) {
    group(
      'Given two typed messages "Same", the first enqueued by Claude as the server stopped,',
      () {
        late PauseWorld before;
        late AgentView resumed;
        late String path;
        late DateTime enqueued;

        setUpAll(() async {
          before = await PauseWorld.start(builder);
          final AgentView paused;
          (paused, path) = await before.pausedChat('dq-restart');
          await before.agents.sendToChat(paused.chatId, 'Same');
          await before.agents.sendToChat(paused.chatId, 'Same');
          resumed = await before.readyResumed(paused);
          await untilHeld(builder, paused.chatId, [
            ('Same', HeldState.typed),
            ('Same', HeldState.typed),
          ]);
          await before.labelSession(
            resumed.id,
            sessionId: 'dq-restart',
            path: path,
            source: 'resume',
          );
          enqueued = DateTime.now().toUtc();
          await appendLines(path, [claudeEnqueue('Same', enqueued)]);
          await untilHeld(builder, paused.chatId, [('Same', HeldState.typed)]);
          await before.close();
        });

        group(
          'when Claude dequeues it while the server is down, and the restarted server reads its transcript,',
          () {
            late List<String> remaining;

            setUpAll(() async {
              await appendLines(path, [
                claudeDequeue(enqueued.add(const Duration(milliseconds: 1))),
                claudePrompt(
                  'dequeued',
                  'Same',
                  enqueued.add(const Duration(milliseconds: 2)),
                ),
                claudeReply(
                  'dequeued-answer',
                  'Took the first.',
                  enqueued.add(const Duration(milliseconds: 3)),
                  tokens: 40000,
                ),
              ]);
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                settleAfter: const Duration(hours: 1),
              );
              await after.agents.readHeldBack(
                resumed.chatId,
                after: TranscriptPlace.start,
              );
              remaining = [
                for (final item in after.agents.heldOf(resumed.chatId))
                  item.text!,
              ];
            });

            test('then the second still waits for its own line.', () {
              expect(remaining, ['Same']);
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
