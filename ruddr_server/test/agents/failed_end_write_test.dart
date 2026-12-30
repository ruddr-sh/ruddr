import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';

void main() {
  withServerpod('A chat end whose write fails', (builder, _) {
    group(
      'Given a kept bring-in with no terminal and SQLite refusing its end update,',
      () {
        late Chat chat;
        late AgentService agents;
        late TranscriptService transcripts;
        late ChatList list;
        late FakeHcCore core;
        final logs = <String>[];
        final rejected = Completer<void>();

        setUpAll(() async {
          chat = await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/scratch/failed-bring-in-end',
                createdAt: DateTime.utc(2026, 11, 7),
                sessionId: '0b0e5d9c-1818-4a1a-8a1a-000000000004',
              ),
              const AgentColumns(),
            ),
          );
          await builder.build().db.unsafeExecute('''
          CREATE TRIGGER reject_chat_end
          BEFORE UPDATE OF "agentRecord" ON "chat"
          WHEN NEW.id = ${chat.id}
            AND json_extract(NEW."agentRecord", '\$.endedAt') IS NOT NULL
          BEGIN
            SELECT RAISE(FAIL, 'scratch end write failed');
          END;
        ''');
          addTearDown(
            () => builder.build().db.unsafeExecute(
              'DROP TRIGGER IF EXISTS reject_chat_end',
            ),
          );
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/scratch/hooks',
            withSession: <T>(action) => action(builder.build()),
            log: (message) {
              logs.add(message);
              if (message.startsWith('could not mark chat ${chat.id} ended:') &&
                  !rejected.isCompleted) {
                rejected.complete();
              }
            },
          );
          addTearDown(agents.close);
          transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: agents.withSession,
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          )..start();
          addTearDown(transcripts.close);
          list = ChatList(agents: agents, transcripts: transcripts);
          addTearDown(list.close);
        });

        group(
          'when the server starts and restarts after SQLite accepts writes,',
          () {
            late Chat persisted;
            late AgentColumns remembered;
            late ChatEvent reopened;
            late ChatListRow rail;
            late List<String> failureLogs;
            late Chat afterRestart;
            late AgentColumns rememberedAfterRestart;

            setUpAll(() async {
              final shown = agents.chatChanges.firstWhere(
                (change) =>
                    change.chat.id == chat.id &&
                    agents.rowOf(chat.id!)?.endedAt != null,
              );
              await agents.start();
              list.start();
              await rejected.future.timeout(hangAfter);
              await shown.timeout(hangAfter);
              persisted = (await Chat.db.findById(builder.build(), chat.id!))!;
              remembered = agents.rowOf(chat.id!)!;
              failureLogs = List.of(logs);
              reopened = await untilDone(
                ChatStreams(
                  agents: agents,
                  transcripts: transcripts,
                ).watch(chat.id!).first,
                'the reopened chat\'s first event',
              );
              final snapshot = await untilDone(
                list.watchList().first,
                'the list after the restart',
              );
              rail = snapshot.rows!.singleWhere((row) => row.chatId == chat.id);

              await list.close();
              await transcripts.close();
              await agents.close();
              await builder.build().db.unsafeExecute(
                'DROP TRIGGER reject_chat_end',
              );
              final restarted = AgentService(
                gateway: HcGateway(
                  socketPath: core.socketPath,
                  filter: ServerHc.filter,
                  requiredFeatures: ServerHc.requiredFeatures,
                ),
                hooksDirectory: '/scratch/hooks',
                withSession: <T>(action) => action(builder.build()),
              );
              addTearDown(restarted.close);
              final written = restarted.chatChanges.firstWhere(
                (change) =>
                    change.chat.id == chat.id &&
                    restarted.rowOf(chat.id!)?.endedAt != null,
              );
              await restarted.start();
              await written.timeout(hangAfter);
              afterRestart = (await Chat.db.findById(
                builder.build(),
                chat.id!,
              ))!;
              rememberedAfterRestart = restarted.rowOf(chat.id!)!;
            });

            test(
              'then storage keeps its unset end after the failed write.',
              () {
                expect(persisted.id, chat.id);
                expect(persisted.agentState.endedAt, isNull);
              },
            );

            test('then the log identifies the chat and its failed write.', () {
              expect(
                failureLogs,
                contains(
                  allOf(
                    startsWith('could not mark chat ${chat.id} ended:'),
                    contains('scratch end write failed'),
                  ),
                ),
              );
            });

            test(
              'then memory shows that the chat has ended.',
              () {
                expect(remembered.endedAt, isNotNull);
              },
            );

            test(
              'then reopening the chat announces that the bring-in ended.',
              () {
                expect(reopened.kind, ChatEventKind.resync);
                expect(reopened.items, hasLength(1));
                expect(reopened.items!.single.kind, ChatItemKind.notice);
                expect(
                  reopened.items!.single.text,
                  'Bringing this session in didn\'t finish: it can be brought in again',
                );
              },
            );

            test('then the rail also shows that the chat has stopped.', () {
              expect(rail.stopped, AgentStop.noStatus);
            });

            test(
              'then the next start writes the end into the existing row.',
              () {
                expect(afterRestart.id, chat.id);
                expect(afterRestart.sessionId, chat.sessionId);
                expect(afterRestart.agentState.endedAt, isNotNull);
                expect(
                  afterRestart.agentState.endedAt!.millisecondsSinceEpoch,
                  rememberedAfterRestart.endedAt!.millisecondsSinceEpoch,
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
