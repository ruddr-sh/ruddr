import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/chat_world.dart';

/// The server serves before hc's first snapshot reaches it (lib/server.dart):
/// the rail's rows wait for it, as the fleet does, so a chat whose agent
/// runs is never listed without it, as right after a restart.
void main() {
  withServerpod(
    'The list while the server starts',
    (sessionBuilder, _) {
      group('Given a chat whose agent runs in hc, its server restarted, '
          'hc\'s first snapshot not yet reaching it,', () {
        late AgentView agent;
        late FakeHcCore core;
        late ChatList list;
        late FakeHcClient waiting;

        setUpAll(() async {
          final earlier = await ChatWorld.start(sessionBuilder);
          agent = await earlier.launch();
          await earlier.close();
          core = earlier.core;
          core.holdSubscribeReply = true;
          final subscribing = core.nextSubscriber();
          final agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
              minBackoff: const Duration(milliseconds: 10),
              maxBackoff: const Duration(milliseconds: 40),
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(sessionBuilder.build()),
          );
          addTearDown(agents.close);
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: <T>(action) => action(sessionBuilder.build()),
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          )..start();
          addTearDown(transcripts.close);
          await agents.start();
          list = ChatList(agents: agents, transcripts: transcripts)..start();
          addTearDown(list.close);
          waiting = await subscribing;
        });

        group('when the rail watches the list before hc answers,', () {
          final events = <ChatListEvent>[];

          setUpAll(() async {
            final watch = list.watchList().listen(events.add);
            addTearDown(watch.cancel);
            await pumpEventQueue();
            core.holdSubscribeReply = false;
            waiting.drop();
            await until(() => events.isNotEmpty);
          });

          test('then its first snapshot lists the chat with its agent.', () {
            final first = events.first;
            final row = first.rows?.firstWhere(
              (row) => row.chatId == agent.chatId,
            );

            expect(
              (first.kind, row?.agentId),
              (ChatListEventKind.snapshot, agent.id),
            );
          });
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
