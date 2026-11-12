import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// A message from another Claude session names the app's chat its sender
/// ran in, when it was one, by the session's process: its terminal's as hc
/// reports it; else its name alone. A reply to a socket names the session
/// a message from that socket gave, whatever read of the chat found that
/// message (S49; peer.md, S49's answers).
void main() {
  withServerpod(
    'Messages between Claude sessions in chats',
    (sessionBuilder, _) {
      /// The receiver's probe session in [fixture] (fixtures/README.md), its
      /// lines' times moved to [from] on, a millisecond apart, in their
      /// order.
      List<String> receiverFrom(String fixture, DateTime from) {
        var next = from;
        return [
          for (final line in fixtureLines(fixture))
            switch (jsonDecode(line)) {
              final Map<String, Object?> json when json['timestamp'] != null =>
                jsonEncode({
                  ...json,
                  'timestamp': (next = next.add(
                    const Duration(milliseconds: 1),
                  )).toIso8601String(),
                }),
              _ => line,
            },
        ];
      }

      /// Whether [line] is the receiver's answer to s49-sender, its
      /// SendMessage call.
      bool isAnswer(String line) => switch (jsonDecode(line)) {
        {
          'type': 'assistant',
          'message': {'content': [{'name': 'SendMessage'}, ...]},
        } =>
          true,
        _ => false,
      };

      /// The items of [kind] in [page].
      List<ChatItem> ofKind(ChatPage page, ChatItemKind kind) => [
        for (final item in page.items)
          if (item.kind == kind) item,
      ];

      group(
        'Given a Claude chat whose terminal runs the session s49-sender, process 1803501, '
        'and a Claude chat whose transcript is the receiver\'s probe session, its message from s49-sender and its answer to that socket,',
        () {
          late ChatWorld world;
          late AgentView sender;
          late AgentView receiver;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            world.terminals.nextPid = 1803501;
            sender = await world.launch();
            receiver = await world.launch();
            final path = '${(await scratchFolder()).path}/peer.jsonl';
            await writeLines(
              path,
              receiverFrom(
                'claude/peer_receiver.jsonl',
                DateTime.now().toUtc(),
              ),
            );
            await world.labelSession(
              receiver.id,
              sessionId: 'peer-receiver',
              path: path,
            );
          });

          group('when the app reads the receiving chat\'s page,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.transcripts.page(receiver.chatId);
            });

            test(
              'then the message from s49-sender names the sending chat and its terminal.',
              () {
                final from = ofKind(page, ChatItemKind.fromAgent).single;

                expect(
                  [from.fromName, from.fromTerminal, from.fromChatId],
                  ['s49-sender', sender.id, sender.chatId],
                );
              },
            );

            test(
              'then its answer to that socket names s49-sender and the sending chat.',
              () {
                final sent = ofKind(page, ChatItemKind.toAgent).single;

                expect(
                  [sent.toName, sent.toChatId],
                  ['s49-sender', sender.chatId],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose terminal runs the session s49-sender, process 1803501, '
        'and a Claude chat whose transcript is the receiver\'s probe session up to its answer, its message from s49-sender read in its page,',
        () {
          late ChatWorld world;
          late AgentView sender;
          late AgentView receiver;
          late String path;
          late List<String> answer;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            world.terminals.nextPid = 1803501;
            sender = await world.launch();
            receiver = await world.launch();
            final lines = receiverFrom(
              'claude/peer_receiver.jsonl',
              DateTime.now().toUtc(),
            );
            final answerAt = lines.indexWhere(isAnswer);
            answer = lines.sublist(answerAt);
            path = '${(await scratchFolder()).path}/peer.jsonl';
            await writeLines(path, lines.sublist(0, answerAt));
            await world.labelSession(
              receiver.id,
              sessionId: 'peer-receiver',
              path: path,
            );
            await world.transcripts.page(receiver.chatId);
          });

          group(
            'when the app follows it, and its answer to that socket comes,',
            () {
              late ChatItem sent;

              setUpAll(() async {
                final tail = (await world.transcripts.follow(receiver.chatId))!;
                final items = <ChatItem>[];
                final subscription = tail.events.listen((event) {
                  if (event is TailItems) items.addAll(event.items);
                });
                addTearDown(() async {
                  await subscription.cancel();
                  await tail.close();
                });
                await appendLines(path, answer);
                await until(
                  () => items.any((item) => item.kind == ChatItemKind.toAgent),
                );
                sent = items.singleWhere(
                  (item) => item.kind == ChatItemKind.toAgent,
                );
              });

              test(
                'then the live answer names s49-sender, as the message read before gave the socket, and the sending chat.',
                () {
                  expect(
                    [sent.toName, sent.toChatId],
                    ['s49-sender', sender.chatId],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose terminal runs the session l78-sender, process 3925329, '
        'and a Claude chat whose transcript is the receiver\'s probe session at work, l78-sender\'s message taken while it worked,',
        () {
          late ChatWorld world;
          late AgentView sender;
          late AgentView receiver;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            world.terminals.nextPid = 3925329;
            sender = await world.launch();
            receiver = await world.launch();
            final path = '${(await scratchFolder()).path}/peer.jsonl';
            await writeLines(
              path,
              receiverFrom(
                'claude/peer_midturn_receiver.jsonl',
                DateTime.now().toUtc(),
              ),
            );
            await world.labelSession(
              receiver.id,
              sessionId: 'peer-midturn-receiver',
              path: path,
            );
          });

          group('when the app reads the receiving chat\'s page,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.transcripts.page(receiver.chatId);
            });

            test(
              'then the message from l78-sender names the sending chat and its terminal, with its words.',
              () {
                final from = ofKind(page, ChatItemKind.fromAgent).single;

                expect(
                  [
                    from.fromName,
                    from.fromTerminal,
                    from.fromChatId,
                    from.text,
                  ],
                  [
                    'l78-sender',
                    sender.id,
                    sender.chatId,
                    'Probe ping from the sender. No answer needed.',
                  ],
                );
              },
            );

            test('then nothing in it is your message, sent or queued.', () {
              expect(
                [
                  for (final item in page.items)
                    if (item.kind == ChatItemKind.userText || item.queued)
                      item.id,
                ],
                isEmpty,
              );
            });
          });
        },
      );

      group(
        'Given a Claude chat whose transcript is the receiver\'s probe session, '
        'and no terminal running its sender\'s process,',
        () {
          late ChatWorld world;
          late AgentView receiver;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            receiver = await world.launch();
            final path = '${(await scratchFolder()).path}/peer.jsonl';
            await writeLines(
              path,
              receiverFrom(
                'claude/peer_receiver.jsonl',
                DateTime.now().toUtc(),
              ),
            );
            await world.labelSession(
              receiver.id,
              sessionId: 'peer-receiver',
              path: path,
            );
          });

          group('when the app reads its page,', () {
            late ChatPage page;

            setUpAll(() async {
              page = await world.transcripts.page(receiver.chatId);
            });

            test(
              'then the message from s49-sender carries its name alone.',
              () {
                final from = ofKind(page, ChatItemKind.fromAgent).single;

                expect(
                  [from.fromName, from.fromTerminal, from.fromChatId],
                  ['s49-sender', null, null],
                );
              },
            );

            test(
              'then its answer names s49-sender, as its message gave the socket, with no chat.',
              () {
                final sent = ofKind(page, ChatItemKind.toAgent).single;

                expect([sent.toName, sent.toChatId], ['s49-sender', null]);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
