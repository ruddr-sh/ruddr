import 'dart:async';
import 'dart:convert';

import 'package:command_server/src/agents/agent_service.dart';
import 'package:command_server/src/chats/chat_list.dart';
import 'package:command_server/src/chats/chat_streams.dart';
import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/hc/gateway.dart';
import 'package:command_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// The server serves before its start has read the chat rows
/// (lib/server.dart): a chat the app opens again then, as right after a
/// restart, is the chat the database has, never one the server lacks.
void main() {
  withServerpod(
    'A chat opened while the server starts',
    (sessionBuilder, _) {
      group('Given a chat with one reply that an earlier server ran, '
          'that server now stopped,', () {
        late ChatWorld earlier;
        late AgentView agent;

        setUpAll(() async {
          earlier = await ChatWorld.start(sessionBuilder);
          agent = await earlier.launch();
          final path = '${(await scratchFolder()).path}/restart.jsonl';
          await writeLines(path, [
            jsonEncode({
              'type': 'assistant',
              'uuid': 'before-restart',
              'timestamp': '2026-11-07T22:00:00.000Z',
              'message': {
                'id': 'reply',
                'content': [
                  {'type': 'text', 'text': 'Done before the restart.'},
                ],
              },
            }),
          ]);
          await earlier.labelSession(
            agent.id,
            sessionId: 'restart',
            path: path,
          );
          await earlier.transcripts.transcriptsOf(agent.chatId);
          await earlier.close();
        });

        /// A server started again on [earlier]'s core, whose start's read
        /// of the chat rows holds until [Restart.release] completes.
        Future<Restart> restart() async {
          final reading = Completer<void>();
          final release = Completer<void>();
          var hold = true;
          final agents = AgentService(
            gateway: HcGateway(socketPath: earlier.core.socketPath),
            hooksDirectory: '/srv/command/hooks',
            withSession: <T>(action) async {
              final result = await action(sessionBuilder.build());
              if (hold && result is List<Chat>) {
                hold = false;
                reading.complete();
                await release.future;
              }
              return result;
            },
          );
          addTearDown(agents.close);
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: <T>(action) => action(sessionBuilder.build()),
            chatOf: agents.chat,
          )..start();
          addTearDown(transcripts.close);
          final list = ChatList(agents: agents, transcripts: transcripts);
          addTearDown(list.close);
          final starting = agents.start();
          await reading.future;
          return (
            agents: agents,
            streams: ChatStreams(agents: agents, transcripts: transcripts),
            list: list,
            release: release,
            starting: starting,
          );
        }

        group(
          'when the app opens the chat, its stream and its newest page, '
          'while a restarted server\'s start still reads the chats,',
          () {
            final events = <ChatEvent>[];
            final errors = <Object>[];
            late Object page;

            setUpAll(() async {
              final restarted = await restart();
              _watch(restarted.streams, agent.chatId, events, errors);
              final paging = _outcome(restarted.streams.page(agent.chatId));
              restarted.release.complete();
              await restarted.starting;
              await until(() => events.isNotEmpty || errors.isNotEmpty);
              page = await paging;
            });

            test('then the stream begins with its resync.', () {
              expect(errors, isEmpty);
              expect(events.first.kind, ChatEventKind.resync);
            });

            test('then the page holds the chat\'s reply.', () {
              expect(
                [for (final item in (page as ChatPage).items) item.id],
                contains('before-restart'),
              );
            });
          },
        );

        group(
          'when the app watches the chat list '
          'while a restarted server\'s start still reads the chats,',
          () {
            final events = <ChatListEvent>[];

            setUpAll(() async {
              final restarted = await restart();
              final watch = restarted.list.watchList().listen(events.add);
              addTearDown(watch.cancel);
              restarted.release.complete();
              await restarted.starting;
              // As run does, once the agent service started.
              restarted.list.start();
              await until(() => events.isNotEmpty);
            });

            test('then its first snapshot holds the chat\'s row.', () {
              expect(events.first.kind, ChatListEventKind.snapshot);
              expect(
                [for (final row in events.first.rows!) row.chatId],
                contains(agent.chatId),
              );
            });
          },
        );

        group(
          'when the app opens the chat\'s stream '
          'while a restarted server\'s start still reads the chats, '
          'and that server stops before the read ends,',
          () {
            final events = <ChatEvent>[];
            final errors = <Object>[];
            var ended = false;

            setUpAll(() async {
              final restarted = await restart();
              _watch(
                restarted.streams,
                agent.chatId,
                events,
                errors,
                onDone: () => ended = true,
              );
              await restarted.agents.close();
              restarted.release.complete();
              await restarted.starting;
              await until(() => ended);
            });

            test('then the stream ends, with no event and no error.', () {
              expect(events, isEmpty);
              expect(errors, isEmpty);
            });
          },
        );

        group(
          'when the app watches the chat list '
          'while a restarted server\'s start still reads the chats, '
          'and that server stops before the read ends,',
          () {
            final events = <ChatListEvent>[];
            final errors = <Object>[];
            var ended = false;

            setUpAll(() async {
              final restarted = await restart();
              final watch = restarted.list.watchList().listen(
                events.add,
                onError: errors.add,
                onDone: () => ended = true,
              );
              addTearDown(watch.cancel);
              await restarted.list.close();
              await restarted.agents.close();
              restarted.release.complete();
              await restarted.starting;
              await until(() => ended);
            });

            test('then the list ends, with no snapshot and no error.', () {
              expect(events, isEmpty);
              expect(errors, isEmpty);
            });
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A restarted server whose start still reads the chat rows.
typedef Restart = ({
  AgentService agents,
  ChatStreams streams,
  ChatList list,
  Completer<void> release,
  Future<void> starting,
});

/// Watches [chatId] on [streams] into [events] and [errors], as the chat
/// endpoint does: what watch throws is the stream's error.
void _watch(
  ChatStreams streams,
  int chatId,
  List<ChatEvent> events,
  List<Object> errors, {
  void Function()? onDone,
}) {
  try {
    final watch = streams
        .watch(chatId)
        .listen(events.add, onError: errors.add, onDone: onDone);
    addTearDown(watch.cancel);
  } on AgentException catch (error) {
    errors.add(error);
    onDone?.call();
  }
}

/// What [action] came to: its value, or the error it threw.
Future<Object> _outcome(Future<Object> action) async {
  try {
    return await action;
  } on Object catch (error) {
    return error;
  }
}
