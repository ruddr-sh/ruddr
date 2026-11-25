import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod('Senders in saved history', (builder, _) {
    group(
      'Given two saved chats used the same terminal on different dates and neither terminal remains in hc,',
      () {
        late Chat earlier;
        late Chat later;
        late ChatWorld world;
        late AgentView receiver;

        setUpAll(() async {
          earlier = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/earlier',
                createdAt: DateTime.utc(2026, 11, 1),
              ),
              AgentColumns(
                hcAddress: 't71',
                endedAt: DateTime.utc(2026, 11, 4),
              ),
            ),
          );
          later = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.codex,
                cwd: '/work/later',
                createdAt: DateTime.utc(2026, 11, 5),
              ),
              AgentColumns(
                hcAddress: 't71',
                endedAt: DateTime.utc(2026, 11, 6),
              ),
            ),
          );
          world = await ChatWorld.start(builder);
          receiver = await world.launch(kind: AgentKind.codex);
          final path = '${(await scratchFolder()).path}/receiver.jsonl';
          await writeLines(path, [
            codexMessage('before-either', DateTime.utc(2026, 10, 31)),
            codexMessage('from-earlier', DateTime.utc(2026, 11, 3)),
            codexMessage('at-later-creation', DateTime.utc(2026, 11, 5)),
            codexMessage('from-later', DateTime.utc(2026, 11, 6)),
          ]);
          await world.labelSession(
            receiver.id,
            sessionId: 'receiver',
            path: path,
          );
        });

        group(
          'when the receiver pages the messages after the server starts,',
          () {
            late Map<String, ChatItem> items;

            setUpAll(() async {
              final page = await world.transcripts.page(receiver.chatId);
              items = {for (final item in page.items) item.id: item};
            });

            test('then the older message names the earlier saved chat.', () {
              expect(items['from-earlier']!.fromChatId, earlier.id);
            });

            test(
              'then a message at the later chat\'s creation names that chat.',
              () {
                expect(items['at-later-creation']!.fromChatId, later.id);
              },
            );

            test('then the newer message names the later saved chat.', () {
              expect(items['from-later']!.fromChatId, later.id);
            });

            test('then a message before both chats names no chat.', () {
              final item = items['before-either']!;

              expect(
                (item.kind, item.fromTerminal, item.fromName, item.fromChatId),
                (ChatItemKind.fromAgent, 't71', null, null),
              );
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

String codexMessage(String id, DateTime at) => jsonEncode({
  'type': 'event_msg',
  'timestamp': at.toIso8601String(),
  'payload': {
    'type': 'item_completed',
    'item': {
      'type': 'UserMessage',
      'id': id,
      'content': [
        {'text': '<hc from="t71">The result is ready.</hc>'},
      ],
    },
  },
});
