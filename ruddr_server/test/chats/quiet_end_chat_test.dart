import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;

/// A turn the owner didn't start ends with `·` alone, which draws nothing
/// (quiet.md, The lone `·`; S53): on its stream and its pages the `·` is the
/// turn's end and no words of the agent's ([ChatItemKind.quietEnd]; S966), and
/// its row leaves it out. Words beside such a line are the message alone (L751).
void main() {
  withServerpod('A turn ending with a lone dot', (sessionBuilder, _) {
    group(
      'Given a watched Claude chat whose agent answered your message with "Done.",',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/s53.jsonl';
          final at = DateTime.utc(2026, 11, 10, 9);
          await writeLines(path, [
            claudePrompt('you-1', 'Run the tests.', at),
            claudeReply(
              'reply-1',
              'Done.',
              at.add(const Duration(seconds: 5)),
              tokens: 40000,
            ),
            claudeTurnEnd('end-1', at.add(const Duration(seconds: 6))),
          ]);
          events = await _watched(world, agent, 's53', path);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at.add(const Duration(seconds: 6)),
          );
        });

        group(
          'when a member\'s mail comes in a turn you didn\'t start, and the agent ends it with `·` alone,',
          () {
            late List<ChatItem> streamed;
            late List<ChatItem> paged;
            late ChatListRow? row;

            setUpAll(() async {
              final at = DateTime.utc(2026, 11, 10, 9, 10);
              final known = events.length;
              await appendLines(path, [
                claudePrompt(
                  'mail-1',
                  '<hc from="t7 review">Tests pass on main.</hc>',
                  at,
                ),
                claudeReply(
                  'dot-1',
                  '·',
                  at.add(const Duration(seconds: 5)),
                  tokens: 41000,
                ),
                claudeTurnEnd('end-2', at.add(const Duration(seconds: 6))),
              ]);
              await until(
                () => events
                    .skip(known)
                    .any((event) => event.kind == ChatEventKind.turnFinished),
              );
              await rowRead(
                world.list,
                agent.chatId,
                (row) =>
                    row.lastTurnEndedAt == at.add(const Duration(seconds: 6)),
              );
              streamed = [
                for (final event in events.skip(known)) ...?event.items,
              ];
              paged = (await world.streams.page(agent.chatId)).items;
              row = world.list.rowOf(agent.chatId);
            });

            test(
              'then its stream carries the member\'s mail and that the turn ended quietly, no words of the agent\'s.',
              () {
                expect(
                  [for (final item in streamed) (item.kind, item.text)],
                  [
                    (ChatItemKind.fromAgent, 'Tests pass on main.'),
                    (ChatItemKind.quietEnd, null),
                  ],
                );
              },
            );

            test(
              'then its page ends with the member\'s mail and the quiet end, after the agent\'s "Done.".',
              () {
                expect(
                  [for (final item in paged) (item.kind, item.text)],
                  [
                    (ChatItemKind.userText, 'Run the tests.'),
                    (ChatItemKind.assistantText, 'Done.'),
                    (ChatItemKind.fromAgent, 'Tests pass on main.'),
                    (ChatItemKind.quietEnd, null),
                  ],
                );
              },
            );

            test('then its row\'s latest message is still "Done.".', () {
              expect(row?.latestMessage, 'Done.');
            });
          },
        );
      },
    );

    group(
      'Given a watched Claude chat whose agent answered your message with "Done." (L751),',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/l751.jsonl';
          final at = DateTime.utc(2026, 12, 29, 9);
          await writeLines(path, [
            claudePrompt('you-1', 'Run the tests.', at),
            claudeReply(
              'reply-1',
              'Done.',
              at.add(const Duration(seconds: 5)),
              tokens: 40000,
            ),
            claudeTurnEnd('end-1', at.add(const Duration(seconds: 6))),
          ]);
          events = await _watched(world, agent, 'l751', path);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at.add(const Duration(seconds: 6)),
          );
        });

        group(
          'when its agent writes a line of `·`, then one more over the words "Tests pass.", and ends its turn,',
          () {
            late List<ChatItem> streamed;
            late List<ChatItem> paged;
            late ChatListRow? row;

            setUpAll(() async {
              final at = DateTime.utc(2026, 12, 29, 9, 10);
              final known = events.length;
              await appendLines(path, [
                claudePrompt('you-2', 'And on main?', at),
                claudeReply(
                  'dot-1',
                  '·',
                  at.add(const Duration(seconds: 4)),
                  tokens: 41000,
                ),
              ]);
              await until(
                () => events
                    .skip(known)
                    .any((event) => event.items?.isNotEmpty ?? false),
                what: 'your message on the stream',
              );
              await appendLines(path, [
                claudeReply(
                  'words-1',
                  '·\n\nTests pass.',
                  at.add(const Duration(seconds: 5)),
                  tokens: 41000,
                ),
                claudeTurnEnd('end-2', at.add(const Duration(seconds: 6))),
              ]);
              await rowRead(
                world.list,
                agent.chatId,
                (row) =>
                    row.lastTurnEndedAt == at.add(const Duration(seconds: 6)),
              );
              await until(
                () => events
                    .skip(known)
                    .any((event) => event.kind == ChatEventKind.turnFinished),
                what: 'the turn\'s end on the stream',
              );
              streamed = [
                for (final event in events.skip(known)) ...?event.items,
              ];
              paged = (await world.streams.page(agent.chatId)).items;
              row = world.list.rowOf(agent.chatId);
            });

            test('then its stream carries the words alone.', () {
              expect(
                [
                  for (final item in streamed)
                    if (item.kind == ChatItemKind.assistantText) item.text,
                ],
                ['Tests pass.'],
              );
            });

            test('then its page ends with the words alone.', () {
              expect(paged.last.text, 'Tests pass.');
            });

            test('then its row\'s latest message is the words alone.', () {
              expect(row?.latestMessage, 'Tests pass.');
            });
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What the stream of [agent]'s chat tells from here on, its session
/// [sessionId] at [path], once it has read it.
Future<List<ChatEvent>> _watched(
  ChatWorld world,
  AgentView agent,
  String sessionId,
  String path,
) async {
  await world.labelSession(agent.id, sessionId: sessionId, path: path);
  // Held by its chat before it's watched (L508).
  await world.holdsTranscript(agent.chatId, path);
  final events = <ChatEvent>[];
  final watch = world.streams.watch(agent.chatId).listen(events.add);
  addTearDown(watch.cancel);
  await until(
    () => events.any((event) => event.kind == ChatEventKind.resync),
    what: 'the stream to start',
  );
  return events;
}
