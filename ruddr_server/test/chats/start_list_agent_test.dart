import 'dart:async';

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
import 'support/compaction_world.dart' show claudePrompt;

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

      group(
        'Given a Claude chat whose record holds your message "Plan the parser.", its server stopped, '
        'then started again with its transcripts\' catch-up held,',
        () {
          late ChatWorld after;
          late int chatId;
          final letGo = Completer<void>();

          setUpAll(() async {
            addTearDown(() {
              if (!letGo.isCompleted) letGo.complete();
            });
            final before = await ChatWorld.start(sessionBuilder);
            final agent = await before.launch();
            chatId = agent.chatId;
            await before.recordFor(agent, [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 12, 11, 9),
              ),
            ], session: 's427-held');
            await before.close();
            final reading = Completer<void>();
            after = await ChatWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
              beforeRows: (world) async {
                world.list.catchUp = (_, _) {
                  if (!reading.isCompleted) reading.complete();
                  return letGo.future;
                };
              },
            );
            await untilDone(reading.future, 'its transcripts\' catch-up');
          });

          group(
            'when the rail watches the list, a chat is launched, '
            'and the catch-up is then let go,',
            () {
              final events = <ChatListEvent>[];
              late List<ChatListEvent> toldWhileHeld;
              late AgentView launched;

              setUpAll(() async {
                final watch = after.list.watchList().listen(events.add);
                addTearDown(watch.cancel);
                await until(
                  () => events.isNotEmpty,
                  what: 'the rail\'s first snapshot',
                );
                toldWhileHeld = [...events];
                launched = await after.launch();
                await until(
                  () => events.any(
                    (event) => event.row?.chatId == launched.chatId,
                  ),
                  what: 'the launched chat told',
                );
                letGo.complete();
                await untilDone(
                  after.list.summarized,
                  'every chat\'s transcripts read',
                );
              });

              test(
                'then its first event is the snapshot, holding the chat before its transcripts are read (S840).',
                () {
                  final first = toldWhileHeld.first;

                  expect(
                    (
                      first.kind,
                      first.rows?.any((row) => row.chatId == chatId),
                    ),
                    (ChatListEventKind.snapshot, true),
                  );
                },
              );

              test('then the launched chat is added once (S427).', () {
                expect(
                  [
                    for (final event in events)
                      if (event.kind == ChatListEventKind.added)
                        event.row?.chatId,
                  ],
                  [launched.chatId],
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
