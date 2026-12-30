import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/approvals/approval_lines.dart';
import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod(
    'Approval backfill during startup',
    (sessions, _) {
      group(
        'Given an approval whose terminal ended while the server was down, '
        'and the restarted server awaiting hc\'s first snapshot,',
        () {
          late AgentView agent;
          late String id;
          late FakeHcCore core;
          late FakeHcClient waiting;
          late ApprovalLines lines;
          late ChatStreams streams;

          setUpAll(() async {
            final earlier = await ApprovalWorld.start(sessions);
            agent = await earlier.launch();
            earlier.block(agent.id, turn: 1);
            id = await earlier.ask(agent.id, what: 'printf ready');
            await earlier.stop();
            core = earlier.core;
            core.onCall('terminal.kill', {'terminal': agent.id});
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
              withSession: <T>(action) => action(sessions.build()),
            );
            addTearDown(agents.close);
            lines = ApprovalLines(
              agents: agents,
              withSession: <T>(action) => action(sessions.build()),
            );
            final transcripts = TranscriptService(
              gateway: agents.gateway,
              withSession: <T>(action) => action(sessions.build()),
              chatOf: agents.chat,
              addressOf: agents.addressOf,
              recordedLines: lines.linesOf,
            )..start();
            addTearDown(transcripts.close);
            addTearDown(lines.close);
            final approvals = ApprovalService(agents: agents, lines: lines)
              ..start();
            addTearDown(approvals.close);
            await lines.start();
            await agents.start();
            // Each live chat's one tail, which its streams follow (S520), as
            // `run` has it.
            final list = ChatList(agents: agents, transcripts: transcripts)
              ..start();
            addTearDown(list.close);
            streams = ChatStreams(
              agents: agents,
              transcripts: transcripts,
              approvalLines: lines,
            );
            waiting = await subscribing;
          });

          group(
            'when one app opens before hc answers and another opens after,',
            () {
              late List<(String, ApprovalEnd?)> reopened;

              setUpAll(() async {
                final events = <ChatEvent>[];
                final watch = streams.watch(agent.chatId).listen(events.add);
                addTearDown(watch.cancel);
                await pumpEventQueue();
                core.holdSubscribeReply = false;
                waiting.drop();
                await until(() => lines.wentLine(agent.chatId, id) != null);
                final secondWatch = streams.watch(agent.chatId);
                final resync = await untilDone(
                  secondWatch.first,
                  'the second app\'s first event',
                );
                reopened = [
                  for (final item in resync.approvalLines ?? <ChatItem>[])
                    (item.id, item.approvalEnd),
                ];
                await until(() => events.isNotEmpty);
                await pumpEventQueue();
              });

              test(
                'then the later stream brings the recovered approval line.',
                () {
                  expect(reopened, [('approval:$id', ApprovalEnd.noAnswer)]);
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
