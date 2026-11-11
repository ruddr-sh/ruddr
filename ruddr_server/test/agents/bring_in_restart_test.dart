import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/hc/gateway.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';
import 'support/timer_gate.dart';

/// A restart while a session waits to stop outside loses the request (SPEC
/// §8.5): the chat ends saying the session can be brought in again, and it
/// can.
void main() {
  withServerpod('A bring-in across a restart', (sessionBuilder, endpoints) {
    Future<AgentService> start(
      OutsideHomes homes,
      FakeHcCore core, {
      Duration sessionPoll = const Duration(milliseconds: 20),
    }) async {
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        outside: OutsideSessions(
          claudeHome: homes.claude,
          codexHome: homes.codex,
        ),
        sessionPoll: sessionPoll,
      );
      addTearDown(agents.close);
      await agents.start();
      await until(() => agents.gateway.connected);
      return agents;
    }

    group(
      'Given a Claude session waiting to stop outside when its server stops without a word,',
      () {
        const session = '0b0e5d9c-aaaa-4a1a-8a1a-000000000001';
        late OutsideHomes homes;
        late FakeHcCore core;
        late String folder;
        late int chatId;

        setUpAll(() async {
          homes = await OutsideHomes.create();
          folder = await homes.folder('restart-during-wait');
          await homes.claudeSession(session, cwd: folder);
          final outside = await OutsideProcess.start();
          await homes.record(
            outside.pid,
            sessionId: session,
            procStart: outside.procStart,
            status: 'busy',
          );
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          // Its next look at the record never comes: the server is gone.
          final poll = TimerGate(const Duration(hours: 1));
          final first = await poll.run(
            () => start(homes, core, sessionPoll: poll.delay),
          );
          final before = first.chats.keys.toSet();
          poll
              .run(
                () => first.launch(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: folder,
                    session: session,
                    stop: true,
                  ),
                ),
              )
              .ignore();
          await until(() => poll.pending);
          chatId = first.chats.keys.firstWhere((id) => !before.contains(id));
          await first.close();
        });

        group('when the server starts again,', () {
          late AgentService restarted;
          late Chat? chat;
          late List<ChatEvent> events;
          late List<AgentSession> listed;

          setUpAll(() async {
            restarted = await start(homes, core);
            await until(() => restarted.chat(chatId)?.endedAt != null);
            chat = restarted.chat(chatId);
            final transcripts = TranscriptService(
              gateway: restarted.gateway,
              withSession: <T>(action) => action(sessionBuilder.build()),
              chatOf: restarted.chat,
            );
            addTearDown(transcripts.close);
            events = [];
            final watch = ChatStreams(
              agents: restarted,
              transcripts: transcripts,
            ).watch(chatId).listen(events.add);
            addTearDown(watch.cancel);
            await until(() => events.isNotEmpty);
            listed = await restarted.sessions(AgentKind.claude, folder);
          });

          test('then the chat ends, with no agent.', () {
            expect((chat?.endedAt != null, chat?.hcAddress), (true, null));
          });

          test(
            'then its stream says the bring-in didn\'t finish and the session can come in again.',
            () {
              final line = events.first.items!.single;

              expect(
                (events.first.kind, line.kind, line.text),
                (
                  ChatEventKind.resync,
                  ChatItemKind.notice,
                  'Bringing this session in didn\'t finish: it can be '
                      'brought in again',
                ),
              );
              expect(line.id, startsWith('live:'));
            },
          );

          test('then the session is listed again, to bring in.', () {
            expect(listed.map((listed) => listed.id), [session]);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
