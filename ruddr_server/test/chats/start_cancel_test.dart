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
  withServerpod(
    'Cancelling watches during startup',
    (builder, _) {
      group(
        'Given a chat and list watch waiting for the startup database read,',
        () {
          late StreamSubscription<ChatEvent> chatWatch;
          late StreamSubscription<ChatListEvent> listWatch;
          late Completer<void> release;
          late Future<void> starting;

          setUpAll(() async {
            final chat = await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/scratch/cancelled-start',
                  createdAt: DateTime.utc(2026, 11, 7),
                ),
                const AgentColumns(),
              ),
            );
            final core = await FakeHcCore.start();
            addTearDown(core.stop);
            final reading = Completer<void>();
            release = Completer<void>();
            final agents = AgentService(
              gateway: HcGateway(
                socketPath: core.socketPath,
                filter: ServerHc.filter,
                requiredFeatures: ServerHc.requiredFeatures,
              ),
              hooksDirectory: '/scratch/hooks',
              withSession: <T>(action) async {
                final result = await action(builder.build());
                if (result is List<Chat>) {
                  reading.complete();
                  await release.future;
                }
                return result;
              },
            );
            final transcripts = TranscriptService(
              gateway: agents.gateway,
              withSession: <T>(action) => action(builder.build()),
              chatOf: agents.chat,
              addressOf: agents.addressOf,
            )..start();
            final list = ChatList(agents: agents, transcripts: transcripts);
            final streams = ChatStreams(
              agents: agents,
              transcripts: transcripts,
            );
            starting = agents.start();
            addTearDown(() async {
              if (!release.isCompleted) release.complete();
              await starting;
              await list.close();
              await transcripts.close();
              await agents.close();
            });
            await untilDone(reading.future, 'the start\'s read of its chats');
            chatWatch = streams.watch(chat.id!).listen((_) {});
            listWatch = list.watchList().listen((_) {});
            // Let both listeners reach their startup wait before cancelling.
            await Future<void>.delayed(Duration.zero);
          });

          group('when the client cancels both before that read finishes,', () {
            late bool chatCancelled;
            late bool listCancelled;

            setUpAll(() async {
              final cancellingChat = chatWatch.cancel().then((_) => true);
              final cancellingList = listWatch.cancel().then((_) => true);
              chatCancelled = await cancellingChat.timeout(
                hangAfter,
                onTimeout: () => false,
              );
              listCancelled = await cancellingList.timeout(
                hangAfter,
                onTimeout: () => false,
              );
              // A slow startup cannot hold a disconnected client's cancellation.
              // Release it afterwards so even the failing implementation cleans up.
              release.complete();
              await starting;
              await cancellingChat;
              await cancellingList;
            });

            test(
              'then the list cancellation completes without the database read.',
              () {
                expect(listCancelled, isTrue);
              },
            );

            test(
              'then the chat cancellation completes without the database read.',
              () {
                expect(chatCancelled, isTrue);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
