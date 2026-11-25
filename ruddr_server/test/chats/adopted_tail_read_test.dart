import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod(
    'What the rail reads as its tail starts',
    (builder, _) {
      group(
        'Given a brought-in chat whose finished terminal is still in hc, '
        'and a late live terminal on it that hc reports after its row was read,',
        () {
          const session = '22000000-0000-4000-8000-000000000002';
          late Chat chat;
          late String path;
          late ChatWorld world;

          ChatListRow row() =>
              world.list.rows.singleWhere((row) => row.chatId == chat.id);

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final cwd = await homes.folder('late-writer');
            path = await homes.claudeSession(session, cwd: cwd);
            chat = await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: cwd,
                  createdAt: DateTime.utc(2026, 11, 8),
                  sessionId: session,
                ),
                AgentColumns(
                  endedAt: DateTime.utc(2026, 11, 8, 1),
                  hcAddress: 't1',
                ),
              ),
            );
            world = await ChatWorld.start(
              builder,
              outside: homes.sessions,
              hcTerminals: [
                terminalRecord(
                  't1',
                  state: 'finished',
                  labels: _labels(chat.id!, session, path),
                ),
              ],
            );
            await until(() => row().latestMessage == 'Done.');
            final lateAgent = terminalRecord(
              't2',
              labels: _labels(chat.id!, session, path),
              status: {'state': 'working'},
            );
            world.terminals.records['t2'] = lateAgent;
            world.core.terminals = world.terminals.records.values.toList();
            world.terminals.push('t2', 'created', lateAgent);
            await until(() => world.agents.agents.containsKey('t2'));
          });

          group(
            'when the late terminal writes a line before another bring-in adopts it,',
            () {
              late String? latest;

              setUpAll(() async {
                await appendLines(path, [
                  jsonEncode({
                    'type': 'user',
                    'uuid': 'before-adoption',
                    'timestamp': '2026-11-08T14:00:00Z',
                    'message': {'content': 'Before the adoption'},
                  }),
                ]);
                await world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: chat.cwd,
                    session: session,
                  ),
                );
                await until(() => row().latestMessage != 'Done.');
                latest = row().latestMessage;
              });

              test(
                'then the rail\'s row shows that line once it follows the late terminal.',
                () {
                  expect(latest, 'Before the adoption');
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

Map<String, String> _labels(int chat, String session, String path) => {
  'app': 'ruddr',
  'ruddr.agent': 'claude',
  'ruddr.chat': '$chat',
  'ruddr.session': session,
  'ruddr.transcript': path,
  'ruddr.s.$session': jsonEncode({
    'path': path,
    'source': 'resume',
    'at': 1794146400000,
  }),
};
