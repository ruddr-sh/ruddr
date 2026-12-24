import 'dart:convert';

import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show typedNote;
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show claudeEnqueue, claudePrompt, claudeRemove, claudeReply, takenWithImage;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fixtures.dart';

/// t7's mail, as hc wraps what one agent sends another (SPEC §9.4).
const mail = '<hc from="t7 review">Two bugs in x.rs</hc>';

/// The server's typed note of your answer on decision n1 (SPEC §25).
const watch = '<ruddr-watch>\nanswer n1: yes\n</ruddr-watch>';

/// A Claude chat on a fake core, working, whose transcript the test
/// writes, and what its stream sends the app.
final class WatchedChat {
  WatchedChat._(this.world, this.agent, this.path, this.events);

  /// Starts the chat services, your messages' images kept in a scratch
  /// folder, each message queued one Ruddr typed (S220), and a Claude chat,
  /// working, its transcript empty and watched.
  static Future<WatchedChat> start(TestSessionBuilder builder) async {
    final world = await ChatWorld.start(
      builder,
      images: ChatImages(directory: '${(await scratchFolder()).path}/images'),
      typedByRuddr: typedThroughHcIn,
    );
    final agent = await world.launch();
    world.terminals.status(agent.id, 'working');
    final path = '${(await scratchFolder()).path}/claude.jsonl';
    await writeLines(path, []);
    await world.labelSession(agent.id, sessionId: 'joined', path: path);
    final events = <ChatEvent>[];
    final watching = world.streams.watch(agent.chatId).listen(events.add);
    addTearDown(watching.cancel);
    await until(() => events.isNotEmpty);
    return WatchedChat._(world, agent, path, events);
  }

  final ChatWorld world;
  final AgentView agent;
  final String path;
  final List<ChatEvent> events;

  /// The items the stream sent, in order.
  List<ChatItem> get items => [
    for (final event in events) ...?event.items,
  ];

  /// Writes [lines] to the transcript and waits for the stream to send
  /// item [id].
  Future<void> write(List<String> lines, {required String id}) async {
    await appendLines(path, lines);
    await until(() => items.any((item) => item.id == id));
  }
}

/// What [item] draws: its kind, its sender's terminal, its text.
(ChatItemKind, String?, String?) drawn(ChatItem item) =>
    (item.kind, item.fromTerminal, item.text);

/// The items from [id] on, of those [items] holds last by id.
List<ChatItem> from(List<ChatItem> items, String id) {
  final newest = <String, ChatItem>{};
  for (final item in items) {
    newest[item.id] = item;
  }
  final ordered = newest.values.toList();
  return ordered.sublist(ordered.indexWhere((item) => item.id == id));
}

/// Your words and what hc or the server typed into Claude's box while it
/// held them go in as one message when Claude lost your Enter (L103;
/// docs/probes/l103-probe.txt): the chat draws your message, which takes
/// your bubble's place, then the mail; the server's typed note draws
/// nothing of its own, as its decision's lines stand for it. In either
/// order. Two mails taken as one message draw as two, neither yours (S697).
void main() {
  withServerpod(
    'A message of yours with a mail joined to it',
    (builder, _) {
      final at = DateTime.utc(2026, 11, 13, 10, 20);
      DateTime second(int n) => at.add(Duration(seconds: n));

      group('Given a watched Claude chat, working,', () {
        late WatchedChat chat;

        setUp(() async {
          chat = await WatchedChat.start(builder);
        });

        test(
          'when Claude queues your "Look" with an image and t7\'s mail typed after it as one message, '
          'then the stream shows your "Look" with its image queued, without the mail.',
          () async {
            await chat.write([
              claudeEnqueue('[Image #1]Look$mail', second(1)),
            ], id: 'live:q:${second(1).millisecondsSinceEpoch}');

            expect(
              [
                for (final item in chat.items)
                  if (item.queued) (item.kind, item.text),
              ],
              [(ChatItemKind.userText, 'Look\n[image]')],
            );
          },
        );

        group(
          'when Claude takes your "Look" with an image and t7\'s mail typed after it, queued as one message, mid-turn,',
          () {
            late ChatPage page;

            setUp(() async {
              await chat.write([
                claudeEnqueue('[Image #1]Look$mail', second(1)),
                claudeRemove('[Image #1]Look$mail', second(2)),
                takenWithImage('taken', '[Image #1]Look$mail', second(2)),
              ], id: 'taken');
              page = await chat.world.streams.page(chat.agent.chatId);
            });

            test(
              'then the stream shows your "Look" with its image, then t7\'s mail.',
              () {
                expect(from(chat.items, 'taken').map(drawn), [
                  (ChatItemKind.userText, null, 'Look\n[image]'),
                  (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
                ]);
              },
            );

            test(
              'then its page shows your "Look" with its image, then t7\'s mail.',
              () {
                expect(from(page.items, 'taken').map(drawn), [
                  (ChatItemKind.userText, null, 'Look\n[image]'),
                  (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
                ]);
              },
            );
          },
        );

        group(
          'when Claude takes your image, sent without words, and t7\'s mail typed after it, queued as one message, mid-turn,',
          () {
            late ChatPage page;

            setUp(() async {
              await chat.write([
                claudeEnqueue('[Image #1]$mail', second(1)),
                claudeRemove('[Image #1]$mail', second(2)),
                takenWithImage('image-only', '[Image #1]$mail', second(2)),
              ], id: 'image-only');
              page = await chat.world.streams.page(chat.agent.chatId);
            });

            test('then the stream shows your image, then t7\'s mail.', () {
              expect(from(chat.items, 'image-only').map(drawn), [
                (ChatItemKind.userText, null, '[image]'),
                (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
              ]);
            });

            test('then its page shows your image, then t7\'s mail.', () {
              expect(from(page.items, 'image-only').map(drawn), [
                (ChatItemKind.userText, null, '[image]'),
                (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
              ]);
            });
          },
        );

        test(
          'when Claude queues your image, sent without words, and t7\'s mail typed after it as one message, '
          'then the stream shows your image queued, without the mail.',
          () async {
            await chat.write([
              claudeEnqueue('[Image #1]$mail', second(1)),
            ], id: 'live:q:${second(1).millisecondsSinceEpoch}');

            expect(
              [
                for (final item in chat.items)
                  if (item.queued) (item.kind, item.text),
              ],
              [(ChatItemKind.userText, '[image]')],
            );
          },
        );

        test(
          'when Claude takes t7\'s mail with your "Look" typed after it as one message, '
          'then the stream shows your "Look", then t7\'s mail.',
          () async {
            await chat.write([
              claudePrompt('both', '$mail\n\nLook', second(1)),
            ], id: 'both');

            expect(from(chat.items, 'both').map(drawn), [
              (ChatItemKind.userText, null, 'Look'),
              (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
            ]);
          },
        );

        group(
          'when it says "On it.", then takes t7\'s mail and t8\'s after it as one message, each a paste, and gives its chat a title,',
          () {
            late ChatPage page;

            setUp(() async {
              await chat.write([
                claudeReply('said', 'On it.', second(1), tokens: 1000),
                claudePrompt(
                  'two',
                  '\n\n<pasted_content id="7a1e">\n'
                      '$mail\n'
                      '</pasted_content id="7a1e">\n\n'
                      '<pasted_content id="7a1e">\n'
                      '<hc from="t8 builder">Both fixed</hc>\n'
                      '</pasted_content id="7a1e">\n',
                  second(2),
                ),
                jsonEncode({'type': 'ai-title', 'aiTitle': 'The x.rs bugs'}),
              ], id: 'two');
              page = await chat.world.streams.page(chat.agent.chatId);
              await rowRead(
                chat.world.list,
                chat.agent.chatId,
                (row) => row.name == 'The x.rs bugs',
              );
            });

            test('then the stream shows each as its sender\'s (S697).', () {
              expect(from(chat.items, 'two').map(drawn), [
                (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
                (ChatItemKind.fromAgent, 't8', 'Both fixed'),
              ]);
            });

            test('then its page shows each as its sender\'s (S697).', () {
              expect(from(page.items, 'two').map(drawn), [
                (ChatItemKind.fromAgent, 't7', 'Two bugs in x.rs'),
                (ChatItemKind.fromAgent, 't8', 'Both fixed'),
              ]);
            });

            test(
              'then its row still says "On it.", no mail your words (S697).',
              () {
                expect(
                  chat.world.list.rowOf(chat.agent.chatId)?.latestMessage,
                  'On it.',
                );
              },
            );
          },
        );

        test(
          'when Claude takes your "Look" with the server\'s typed note after it as one message, '
          'then the stream shows your "Look" alone.',
          () async {
            await chat.write([
              claudePrompt('noted', 'Look$watch', second(1)),
            ], id: 'noted');

            expect(from(chat.items, 'noted').map(drawn), [
              (ChatItemKind.userText, null, 'Look'),
            ]);
          },
        );

        test(
          'when Claude takes your "Look" with the server\'s typed note after it as one message, '
          'the note\'s question quoting `<ruddr-watch>`, `</ruddr-watch>` and hc\'s `</hc>`, '
          'then the stream shows your "Look" alone.',
          () async {
            final quoting = typedNote([
              'unit S79 question from server-implementer · ruddr unit answer S79',
              'Does `<ruddr-watch>` end at `</ruddr-watch>`, as `</hc>` does?',
            ]);

            await chat.write([
              claudePrompt('quoting', 'Look$quoting', second(1)),
            ], id: 'quoting');

            expect(from(chat.items, 'quoting').map(drawn), [
              (ChatItemKind.userText, null, 'Look'),
            ]);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
