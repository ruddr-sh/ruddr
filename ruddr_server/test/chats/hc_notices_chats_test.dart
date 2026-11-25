import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;

/// hc's own notice is never the row's latest line (SPEC §9.4): the row
/// keeps the message before it.
void main() {
  withServerpod(
    'hc\'s own notices in the chat list',
    (sessionBuilder, _) {
      const notice =
          '<hc>t4 app-implementer hit an error: Rate limit reached · resets '
          '9am (UTC). See: hc read t4</hc>';

      group(
        'Given an ended Claude chat whose transcript ends with hc\'s notice after the agent\'s reply,',
        () {
          late Chat chat;

          setUpAll(() async {
            final folder = (await scratchFolder()).path;
            await writeLines('$folder/s-notice-ended.jsonl', [
              claudeReply(
                'notice-ended-reply',
                'Looking into it.',
                DateTime.utc(2026, 11, 9, 14),
                tokens: 1000,
              ),
              claudePrompt(
                'notice-ended-notice',
                notice,
                DateTime.utc(2026, 11, 9, 14, 1),
              ),
            ]);
            final session = sessionBuilder.build();
            chat = await Chat.db.insertRow(
              session,
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/work/demo',
                  createdAt: DateTime.utc(2026, 11, 9, 13),
                ),
                AgentColumns(
                  hcAddress: 't92',
                  endedAt: DateTime.utc(2026, 11, 9, 15),
                ),
              ),
            );
            await ChatTranscript.db.insertRow(
              session,
              ChatTranscript(
                chatId: chat.id!,
                sessionId: 's-notice-ended',
                path: '$folder/s-notice-ended.jsonl',
                source: 'startup',
                at: DateTime.utc(2026, 11, 9, 13),
              ),
            );
          });

          group('when the server starts and reads its transcript,', () {
            late ChatListRow row;

            setUpAll(() async {
              final world = await ChatWorld.start(sessionBuilder);
              await until(
                () => world.list.rowOf(chat.id!)?.latestMessage != null,
              );
              row = world.list.rowOf(chat.id!)!.copyWith();
            });

            test(
              'then the row\'s latest message is the agent\'s reply before it.',
              () {
                expect(
                  (row.latestMessage, row.latestMessageAt),
                  ('Looking into it.', DateTime.utc(2026, 11, 9, 14)),
                );
              },
            );
          });
        },
      );

      group(
        'Given a live Claude agent whose row shows its reply as the latest message,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            path = '${(await scratchFolder()).path}/s-notice-live.jsonl';
            await world.labelSession(
              agent.id,
              sessionId: 's-notice-live',
              path: path,
            );
            await writeLines(path, [
              claudeReply(
                'notice-live-reply',
                'Looking into it.',
                DateTime.utc(2026, 11, 9, 14),
                tokens: 1000,
              ),
            ]);
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.latestMessage ==
                  'Looking into it.',
            );
          });

          group('when its transcript gets hc\'s notice,', () {
            late String? latestMessage;

            setUpAll(() async {
              // The title after it tells the tail has read past the notice.
              await appendLines(path, [
                claudePrompt(
                  'notice-live-notice',
                  notice,
                  DateTime.utc(2026, 11, 9, 14, 1),
                ),
                jsonEncode({'type': 'ai-title', 'aiTitle': 'Read past it'}),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.name == 'Read past it',
              );
              latestMessage = world.list.rowOf(agent.chatId)!.latestMessage;
            });

            test(
              'then the row\'s latest message stays the agent\'s reply before it.',
              () {
                expect(latestMessage, 'Looking into it.');
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
