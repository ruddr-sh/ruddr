import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';

/// A thread starts from an Antigravity reply (S259, round 1; S94): its line
/// is found by what it holds of the reply's id, its step's time, as the
/// id is made of that time and the step's index, which its line writes
/// apart (TranscriptAdapter.lineMarkOf).
void main() {
  withServerpod(
    'Antigravity\'s replies as a thread\'s start',
    (builder, _) {
      group(
        'Given an Antigravity chat at rest whose conversation holds S259\'s live turn, its reply "0" among it,',
        () {
          late ThreadWorld world;
          late int chatId;
          late String replyId;

          setUpAll(() async {
            world = await ThreadWorld.start(builder);
            final agent = await world.chats.launch(
              kind: AgentKind.antigravity,
            );
            chatId = agent.chatId;
            await world.chats.report(agent.id, 'idle');
            await world.chats.recordFor(
              agent,
              Kit.named('antigravity').lines('transcripts/turn.jsonl'),
              session: 'c0ffee00-0000-4000-8000-000000000259',
            );
            final page = await world.chats.transcripts.page(chatId);
            replyId = page.items
                .singleWhere((item) => item.kind == ChatItemKind.assistantText)
                .id;
          });

          test(
            'when you start a thread from its reply, '
            'then the thread starts from that reply.',
            () async {
              final thread = await world.threads.begin(
                chatId,
                'What does that include?',
                fromItem: replyId,
              );

              expect(thread.fromItem, replyId);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
