import 'dart:convert';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// A message from another agent is never the row's latest line, and names
/// its sender's chat when the sender's terminal was one of the app's (SPEC
/// §9.4, the shell page's chat state, note 10).
void main() {
  withServerpod(
    'Messages from other agents in chats',
    (sessionBuilder, _) {
      /// [stream]'s events as they come, cancelled after the test or group.
      List<T> collect<T>(Stream<T> stream) {
        final events = <T>[];
        final subscription = stream.listen(events.add);
        addTearDown(subscription.cancel);
        return events;
      }

      /// The row of [chatId] as the events last told it.
      ChatListRow? rowIn(List<ChatListEvent> events, int chatId) {
        ChatListRow? row;
        for (final event in events) {
          for (final candidate in [...?event.rows, ?event.row]) {
            if (candidate.chatId == chatId) row = candidate;
          }
        }
        return row;
      }

      /// The from-agents probe session's lines up to the message that holds
      /// [word], that message included.
      List<String> probeUpTo(String word) {
        final lines = fixtureLines('claude/from_agents.jsonl');
        final message = lines.indexWhere(
          (line) => line.contains('"type":"user"') && line.contains(word),
        );
        return lines.take(message + 1).toList();
      }

      /// Claude's line for a message whose text is [text], recorded at [at].
      String messageLine(String id, String text, DateTime at) => jsonEncode({
        'type': 'user',
        'uuid': id,
        'timestamp': at.toUtc().toIso8601String(),
        'message': {'content': text},
      });

      group(
        'Given an ended Claude chat whose transcript ends with a message from another agent,',
        () {
          late Chat chat;
          late ChatWorld world;

          setUpAll(() async {
            final folder = (await scratchFolder()).path;
            await writeLines('$folder/s-1.jsonl', probeUpTo('beta.'));
            final session = sessionBuilder.build();
            chat = await Chat.db.insertRow(
              session,
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: '/work/demo',
                  createdAt: DateTime.utc(2026, 11, 7, 21),
                ),
                AgentColumns(
                  hcAddress: 't91',
                  endedAt: DateTime.utc(2026, 11, 7, 22),
                ),
              ),
            );
            await ChatTranscript.db.insertRow(
              session,
              ChatTranscript(
                chatId: chat.id!,
                sessionId: 's-1',
                path: '$folder/s-1.jsonl',
                source: 'startup',
                at: DateTime.utc(2026, 11, 7, 21, 9),
              ),
            );
            world = await ChatWorld.start(sessionBuilder);
          });

          group('when the list is watched,', () {
            late ChatListRow row;

            setUpAll(() async {
              final events = collect(world.list.watchList());
              await until(() => rowIn(events, chat.id!)?.latestMessage != null);
              row = rowIn(events, chat.id!)!.copyWith();
            });

            test(
              'then the row\'s latest message is the agent\'s reply before it.',
              () {
                expect(
                  (row.latestMessage, row.latestMessageAt),
                  ('alpha', DateTime.utc(2026, 11, 7, 21, 9, 37, 24)),
                );
              },
            );
          });
        },
      );

      group('Given a watched list and a live Claude agent,', () {
        late ChatWorld world;
        late AgentView agent;
        late List<ChatListEvent> events;
        late String path;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          events = collect(world.list.watchList());
          await until(() => events.isNotEmpty);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/s-1.jsonl';
          await world.labelSession(agent.id, sessionId: 's-1', path: path);
          await until(() => rowIn(events, agent.chatId)?.agentId == agent.id);
        });

        group('when its transcript gets a message from another agent,', () {
          late String? latestMessage;

          setUpAll(() async {
            // The title after it tells the tail has read past the message.
            await writeLines(path, [
              ...probeUpTo('alpha.'),
              jsonEncode({'type': 'ai-title', 'aiTitle': 'Read past it'}),
            ]);
            await until(
              () => rowIn(events, agent.chatId)?.name == 'Read past it',
            );
            latestMessage = rowIn(events, agent.chatId)!.latestMessage;
          });

          test(
            'then the row\'s latest message stays the agent\'s reply before it.',
            () {
              expect(latestMessage, 'plain');
            },
          );
        });
      });

      group(
        'Given two live Claude agents, the second\'s transcript holding messages from the first\'s terminal and from a terminal outside the app,',
        () {
          late ChatWorld world;
          late AgentView sender;
          late AgentView receiver;
          late String path;
          late DateTime before;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            before = DateTime.now().toUtc().subtract(const Duration(hours: 1));
            sender = await world.launch();
            receiver = await world.launch();
            path = '${(await scratchFolder()).path}/r-1.jsonl';
            final now = DateTime.now().toUtc();
            await writeLines(path, [
              messageLine(
                'from-sender',
                '<hc from="${sender.id} implementer">Done: the parser reads '
                    'empty lines.</hc>',
                now,
              ),
              messageLine(
                'from-outside',
                '<hc from="t9z helper">Done.</hc>',
                now,
              ),
              messageLine(
                'from-before',
                '<hc from="${sender.id}">Done earlier.</hc>',
                before,
              ),
            ]);
            await world.labelSession(receiver.id, sessionId: 'r-1', path: path);
          });

          group('when the second\'s history is paged,', () {
            late Map<String, ChatItem> items;

            setUpAll(() async {
              final page = await world.transcripts.page(receiver.chatId);
              items = {for (final item in page.items) item.id: item};
            });

            test('then the first\'s message names the first\'s chat.', () {
              final item = items['from-sender']!;

              expect(
                (item.kind, item.fromTerminal, item.fromName, item.fromChatId),
                (
                  ChatItemKind.fromAgent,
                  sender.id,
                  'implementer',
                  sender.chatId,
                ),
              );
            });

            test(
              'then the outside terminal\'s message names no chat.',
              () {
                final item = items['from-outside']!;

                expect(
                  (item.kind, item.fromTerminal, item.fromChatId),
                  (ChatItemKind.fromAgent, 't9z', null),
                );
              },
            );

            test(
              'then a message from the first\'s address recorded before its chat began names no chat.',
              () {
                final item = items['from-before']!;

                expect(
                  (item.fromTerminal, item.fromChatId),
                  (sender.id, null),
                );
              },
            );
          });

          group(
            'when the first\'s message reaches the second\'s live stream,',
            () {
              late ChatItem item;

              setUpAll(() async {
                final events = collect(world.streams.watch(receiver.chatId));
                await until(() => events.isNotEmpty);
                final sent = DateTime.now().toUtc();
                await appendLines(path, [
                  messageLine(
                    'live-from-sender',
                    '<hc from="${sender.id} implementer">Ready for review.</hc>',
                    sent,
                  ),
                ]);
                await until(
                  () => events.any(
                    (event) =>
                        event.items?.any(
                          (item) => item.id == 'live-from-sender',
                        ) ??
                        false,
                  ),
                );
                item = events
                    .expand((event) => event.items ?? <ChatItem>[])
                    .firstWhere((item) => item.id == 'live-from-sender');
              });

              test('then it names the first\'s chat.', () {
                expect(
                  (item.kind, item.text, item.fromChatId),
                  (ChatItemKind.fromAgent, 'Ready for review.', sender.chatId),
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
