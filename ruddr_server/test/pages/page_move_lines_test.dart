import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudePrompt;
import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';

/// A page that moves to another chat says so in both (S114; navigation/p6
/// A): an open by another chat's agent writes an entry of the move in the
/// page's thread, naming the chat it left and the one it came to, whose
/// line comes into each, every device told: on the page's card in the one
/// it came to, and where its card stood in the one it left. An open by the
/// chat that holds it moves nothing and writes nothing.
void main() {
  withServerpod('A page moved to another chat', (sessionBuilder, _) {
    /// Opens design/index.html, in [repository], as [caller]'s page on
    /// "design".
    Future<void> openDesign(
      DecisionWorld world,
      String repository,
      Teammate caller,
    ) => world.pages.open(
      caller.token,
      file: '$repository/design/index.html',
      topic: 'design',
    );

    /// Gives [caller]'s chat the transcript of [session], of [lines].
    Future<void> talk(
      DecisionWorld world,
      Teammate caller,
      String session,
      List<String> lines,
    ) async {
      final path = '${(await scratchFolder()).path}/$session.jsonl';
      await writeLines(path, lines);
      await world.chats.labelSession(
        caller.agent.id,
        sessionId: session,
        path: path,
      );
    }

    /// [item], a page's in a chat: its id, its kind, its time, and its
    /// entry's kind, the chat it names as left and the one as come to.
    (String, ChatItemKind, DateTime, PageEntryKind?, int?, int?) pageItemOf(
      ChatItem item,
    ) => (
      item.id,
      item.kind,
      item.at.toUtc(),
      item.pageEntry?.kind,
      item.pageEntry?.fromChatId,
      item.pageEntry?.toChatId,
    );

    /// The pages' items [events] of a chat's stream brought, in order.
    List<ChatItem> pageItemsIn(List<ChatEvent> events) => [
      for (final event in events)
        for (final item in event.items ?? const <ChatItem>[])
          if (item.pageId != null) item,
    ];

    group(
      'Given the page on "design" opened by the coordinator "first" at 9:00, your message "Draw the picker" in its chat at 9:30, and a second coordinator in its repository, with your message "Take the picker over" in its chat at 9:45,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late Teammate second;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 15, 9);
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            now: () => clock,
          );
          repository = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await openDesign(world, repository, first);
          await talk(world, first, '5a114000-0000-4000-8000-000000000001', [
            claudePrompt(
              '5a114000-0000-4000-8000-000000000011',
              'Draw the picker',
              DateTime.utc(2026, 11, 15, 9, 30),
            ),
          ]);
          second = await world.coordinatorBeside(first);
          await talk(world, second, '5a114000-0000-4000-8000-000000000002', [
            claudePrompt(
              '5a114000-0000-4000-8000-000000000012',
              'Take the picker over',
              DateTime.utc(2026, 11, 15, 9, 45),
            ),
          ]);
        });

        group('when the second opens it at 10:00, as the app watches both chats,', () {
          late int pageId;
          late List<Map<String, Object?>> thread;
          late List<ChatEvent> firstTold;
          late List<ChatEvent> secondTold;
          late ChatPage firstChat;
          late ChatPage secondChat;

          setUpAll(() async {
            Future<List<ChatEvent>> watching(Teammate caller) async {
              final events = <ChatEvent>[];
              final watch = world.streams
                  .watch(caller.chatId)
                  .listen(events.add);
              addTearDown(watch.cancel);
              await until(
                () => events.any((event) => event.kind == ChatEventKind.resync),
              );
              return events;
            }

            firstTold = await watching(first);
            secondTold = await watching(second);
            clock = DateTime.utc(2026, 11, 15, 10);
            await openDesign(world, repository, second);
            pageId = (await world.pageRowsOf(first)).single.id!;
            bool toldMove(List<ChatEvent> events) => pageItemsIn(
              events,
            ).any((item) => item.pageEntry?.kind == PageEntryKind.move);
            await until(() => toldMove(firstTold) && toldMove(secondTold));
            thread = world.pageThreadOf(first, 'design');
            firstChat = await world.streams.page(first.chatId);
            secondChat = await world.streams.page(second.chatId);
          });

          test(
            'then the page\'s thread holds its move at 10:00, from the first\'s chat to the second\'s.',
            () {
              expect(
                [
                  for (final entry in thread)
                    (
                      entry['kind'],
                      entry['at'],
                      entry['fromChatId'],
                      entry['toChatId'],
                    ),
                ],
                [
                  (
                    'move',
                    DateTime.utc(2026, 11, 15, 10).toIso8601String(),
                    first.chatId,
                    second.chatId,
                  ),
                ],
              );
            },
          );

          test(
            'then the app watching the second\'s chat is told the page\'s card and the move\'s line at 10:00, naming both chats.',
            () {
              expect(pageItemsIn(secondTold).map(pageItemOf), [
                (
                  'page:$pageId',
                  ChatItemKind.pageCard,
                  DateTime.utc(2026, 11, 15, 10),
                  null,
                  null,
                  null,
                ),
                (
                  'page:$pageId:move',
                  ChatItemKind.pageLine,
                  DateTime.utc(2026, 11, 15, 10),
                  PageEntryKind.move,
                  first.chatId,
                  second.chatId,
                ),
              ]);
            },
          );

          test(
            'then the app watching the first\'s chat is told the move\'s line at 9:00, where the page\'s card stood, naming both chats.',
            () {
              expect(pageItemsIn(firstTold).map(pageItemOf), [
                (
                  'page:$pageId:move',
                  ChatItemKind.pageLine,
                  DateTime.utc(2026, 11, 15, 9),
                  PageEntryKind.move,
                  first.chatId,
                  second.chatId,
                ),
              ]);
            },
          );

          test(
            'then the first\'s chat holds the move\'s line where the page\'s card stood, then your message.',
            () {
              expect(
                firstChat.items.map(
                  (item) => (item.id, item.kind, item.at.toUtc()),
                ),
                [
                  (
                    'page:$pageId:move',
                    ChatItemKind.pageLine,
                    DateTime.utc(2026, 11, 15, 9),
                  ),
                  (
                    '5a114000-0000-4000-8000-000000000011',
                    ChatItemKind.userText,
                    DateTime.utc(2026, 11, 15, 9, 30),
                  ),
                ],
              );
            },
          );

          test(
            'then the second\'s chat holds your message, then the page\'s card and the move\'s line on it.',
            () {
              expect(
                secondChat.items.map(
                  (item) => (item.id, item.kind, item.at.toUtc()),
                ),
                [
                  (
                    '5a114000-0000-4000-8000-000000000012',
                    ChatItemKind.userText,
                    DateTime.utc(2026, 11, 15, 9, 45),
                  ),
                  (
                    'page:$pageId',
                    ChatItemKind.pageCard,
                    DateTime.utc(2026, 11, 15, 10),
                  ),
                  (
                    'page:$pageId:move',
                    ChatItemKind.pageLine,
                    DateTime.utc(2026, 11, 15, 10),
                  ),
                ],
              );
            },
          );
        });
      },
    );

    group(
      'Given the page on "design" opened by the coordinator "first" at 9:00,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late Teammate first;

        setUpAll(() async {
          clock = DateTime.utc(2026, 11, 15, 9);
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            now: () => clock,
          );
          repository = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await openDesign(world, repository, first);
        });

        test(
          'when the first opens it again at 10:00, '
          'then its thread holds no entry, and its chat the page\'s card alone, at 9:00.',
          () async {
            clock = DateTime.utc(2026, 11, 15, 10);
            await openDesign(world, repository, first);
            final pageId = (await world.pageRowsOf(first)).single.id!;
            final chat = await world.streams.page(first.chatId);

            expect(
              [world.pageThreadOf(first, 'design'), chat.items.map(pageItemOf)],
              [
                isEmpty,
                [
                  (
                    'page:$pageId',
                    ChatItemKind.pageCard,
                    DateTime.utc(2026, 11, 15, 9),
                    null,
                    null,
                    null,
                  ),
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" opened by the coordinator "first" at 9:00, and moved by a second coordinator\'s open to its chat at 10:00,',
      () {
        late DateTime clock;
        late DecisionWorld world;
        late String repository;
        late Teammate first;
        late Teammate second;
        late int pageId;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 15, 9);
          world = await DecisionWorld.start(
            sessionBuilder,
            hold: Duration.zero,
            now: () => clock,
          );
          repository = await gitRepository(name: 'app');
          first = await world.coordinatorInRepository(repository);
          await writeIn(repository, 'design/index.html', '<p>Drawn</p>');
          await openDesign(world, repository, first);
          second = await world.coordinatorBeside(first);
          clock = DateTime.utc(2026, 11, 15, 10);
          await openDesign(world, repository, second);
          pageId = (await world.pageRowsOf(first)).single.id!;
        });

        test(
          'when the server starts again, '
          'then the first\'s chat still holds the move\'s line at 9:00, naming both chats.',
          () async {
            await world.restart();
            final chat = await world.streams.page(first.chatId);

            expect(chat.items.map(pageItemOf), [
              (
                'page:$pageId:move',
                ChatItemKind.pageLine,
                DateTime.utc(2026, 11, 15, 9),
                PageEntryKind.move,
                first.chatId,
                second.chatId,
              ),
            ]);
          },
        );

        test(
          'when the second publishes its v2 at 10:30, '
          'then the first\'s chat holds the move\'s line alone, and the second\'s the line of v2.',
          () async {
            clock = DateTime.utc(2026, 11, 15, 10, 30);
            await world.pages.publish(second.token, topic: 'design');
            final firstChat = await world.streams.page(first.chatId);
            final secondChat = await world.streams.page(second.chatId);

            expect(
              [
                [for (final item in firstChat.items) item.id],
                [
                  for (final item in secondChat.items)
                    if (item.pageEntry?.kind == PageEntryKind.version) item.id,
                ],
              ],
              [
                ['page:$pageId:move'],
                ['page:$pageId:v2'],
              ],
            );
          },
        );

        test(
          'when the first opens it again at 11:00, '
          'then the first\'s chat holds the line of its move away at 9:00, then the page\'s card and the line of its move back at 11:00.',
          () async {
            clock = DateTime.utc(2026, 11, 15, 11);
            await openDesign(world, repository, first);
            final chat = await world.streams.page(first.chatId);

            expect(chat.items.map(pageItemOf), [
              (
                'page:$pageId:move',
                ChatItemKind.pageLine,
                DateTime.utc(2026, 11, 15, 9),
                PageEntryKind.move,
                first.chatId,
                second.chatId,
              ),
              (
                'page:$pageId',
                ChatItemKind.pageCard,
                DateTime.utc(2026, 11, 15, 11),
                null,
                null,
                null,
              ),
              (
                'page:$pageId:move2',
                ChatItemKind.pageLine,
                DateTime.utc(2026, 11, 15, 11),
                PageEntryKind.move,
                second.chatId,
                first.chatId,
              ),
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
