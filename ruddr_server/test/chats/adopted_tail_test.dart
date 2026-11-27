import 'dart:convert';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/outside_homes.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';

void main() {
  withServerpod(
    'A replacement agent and the rail',
    (builder, _) {
      group('Given a brought-in chat whose finished terminal is still in hc,', () {
        const session = '22000000-0000-4000-8000-000000000001';
        late Chat chat;
        late String path;
        late FakeHcCore core;
        late FakeTerminals terminals;
        late AgentService agents;
        late ChatList list;
        late ChatStreams streams;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final cwd = await homes.folder('replacement');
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
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          terminals = FakeTerminals(core, outside: homes.sessions);
          terminals.records['t1'] = terminalRecord(
            't1',
            state: 'finished',
            labels: _labels(chat.id!, session, path),
          );
          core.terminals = terminals.records.values.toList();
          final gateway = HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          );
          agents = AgentService(
            gateway: gateway,
            hooksDirectory: '/scratch/hooks',
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
            withSession: <T>(action) => action(builder.build()),
          );
          addTearDown(agents.close);
          final transcripts = TranscriptService(
            gateway: gateway,
            chatOf: agents.chat,
            addressOf: agents.addressOf,
            withSession: <T>(action) => action(builder.build()),
          )..start();
          addTearDown(transcripts.close);
          streams = ChatStreams(agents: agents, transcripts: transcripts);
          await agents.start();
          list = ChatList(agents: agents, transcripts: transcripts)..start();
          addTearDown(list.close);
          await until(
            () => list.rows.any(
              (row) => row.chatId == chat.id && row.latestMessage == 'Done.',
            ),
          );
        });

        group(
          'when a late live terminal is adopted by another bring-in and keeps writing,',
          () {
            late BringInResult result;
            late Chat saved;
            late String? latest;

            setUpAll(() async {
              final lateAgent = terminalRecord(
                't2',
                labels: _labels(chat.id!, session, path),
                status: {'state': 'working'},
              );
              terminals.records['t2'] = lateAgent;
              core.terminals = terminals.records.values.toList();
              terminals.push('t2', 'created', lateAgent);
              await until(() => agents.agents.containsKey('t2'));
              await pumpEventQueue();
              result = await agents.bringIn(
                LaunchRequest(
                  kind: AgentKind.claude,
                  cwd: chat.cwd,
                  session: session,
                ),
              );
              saved = (await Chat.db.findById(builder.build(), chat.id!))!;
              final events = <ChatEvent>[];
              final watch = streams.watch(chat.id!).listen(events.add);
              addTearDown(watch.cancel);
              await until(() => events.isNotEmpty);
              await appendLines(path, [
                jsonEncode({
                  'type': 'user',
                  'uuid': 'replacement-message',
                  'timestamp': '2026-11-08T14:00:00Z',
                  'message': {'content': 'After the adoption'},
                }),
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.items?.any(
                        (item) => item.id == 'replacement-message',
                      ) ??
                      false,
                ),
              );
              String? shown() => list.rows
                  .firstWhere((row) => row.chatId == chat.id)
                  .latestMessage;
              await until(() => shown() != 'Done.');
              latest = shown();
            });

            test('then the chat has the live replacement on disk.', () {
              expect(result.outcome, BringInOutcome.alreadyIn);
              expect(result.agent.id, 't2');
              expect(saved.agentState.hcAddress, 't2');
              expect(saved.agentState.endedAt, isNull);
            });

            test(
              'then the rail follows the replacement without another hc status change.',
              () {
                expect(latest, 'After the adoption');
              },
            );
          },
        );
      });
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
