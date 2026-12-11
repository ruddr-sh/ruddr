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
        'then started again with its transcripts\' catch-up held, so the rail\'s rows wait for it,',
        () {
          late ChatWorld after;
          final reading = Completer<void>();
          final letGo = Completer<void>();

          setUpAll(() async {
            addTearDown(() {
              if (!letGo.isCompleted) letGo.complete();
            });
            final before = await ChatWorld.start(sessionBuilder);
            final agent = await before.launch();
            await before.recordFor(agent, [
              claudePrompt(
                'p1',
                'Plan the parser.',
                DateTime.utc(2026, 12, 11, 9),
              ),
            ], session: 's427-held');
            await before.close();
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
            'when the rail watches the list, a chat is launched as its rows wait, '
            'and the catch-up is let go,',
            () {
              final events = <ChatListEvent>[];
              late List<ChatListEvent> toldAsLaunched;
              late AgentView launched;
              late bool addedAfter;

              setUpAll(() async {
                final watch = after.list.watchList().listen(events.add);
                addTearDown(watch.cancel);
                launched = await after.launch();
                await until(
                  () => after.list.rowOf(launched.chatId) != null,
                  what: 'the rail\'s rows to hold the launched chat',
                );
                toldAsLaunched = [...events];
                letGo.complete();
                await until(
                  () => events.isNotEmpty,
                  what: 'the rail\'s first snapshot',
                );
                // What must not come: the launched chat added again.
                try {
                  await until(
                    () => events.any(
                      (event) =>
                          event.kind == ChatListEventKind.added &&
                          event.row?.chatId == launched.chatId,
                    ),
                    within: absentFor,
                    what: 'the launched chat added after the snapshot',
                  );
                  addedAfter = true;
                } on TimeoutException {
                  addedAfter = false;
                }
              });

              test('then the rail is told nothing as the chat comes.', () {
                expect(toldAsLaunched, isEmpty);
              });

              test(
                'then its first event is the snapshot, holding the launched chat (S427).',
                () {
                  expect(
                    (
                      events.first.kind,
                      events.first.rows?.any(
                        (row) => row.chatId == launched.chatId,
                      ),
                    ),
                    (ChatListEventKind.snapshot, true),
                  );
                },
              );

              test(
                'then the launched chat is never added after the snapshot that holds it.',
                () {
                  expect(addedAfter, isFalse);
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
