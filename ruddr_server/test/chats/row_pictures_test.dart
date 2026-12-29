import 'package:ruddr_server/src/chats/chat_images.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/send_images_test.dart' show png;
import '../hc/support/waits.dart' show rowRead;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeImagePrompt, claudePrompt, claudeReply, claudeTurnEnd;

/// A chat's row says a message of yours that is pictures alone as Picture, or
/// how many (L682), however its transcript stands for them; its latest
/// message too, which a notification names.
void main() {
  final readAt = DateTime.utc(2026, 12, 24, 9);
  final sentAt = DateTime.utc(2026, 12, 24, 9, 5);

  withServerpod(
    'A chat row\'s line for a picture alone',
    (builder, _) {
      group(
        'Given a paused Claude chat whose agent last said "Done with the lexer.",',
        () {
          late DateTime clock;
          late ChatWorld world;
          late AgentView agent;

          setUp(() async {
            clock = readAt;
            world = await ChatWorld.start(
              builder,
              now: () => clock,
              images: ChatImages(
                directory: '${(await scratchFolder()).path}/images',
              ),
            );
            agent = await world.launch();
            await world.recordFor(agent, [
              claudePrompt('p1', 'Fix the lexer.', readAt),
              claudeReply('r1', 'Done with the lexer.', readAt, tokens: 1000),
              claudeTurnEnd('e1', readAt),
            ], session: 'l682-paused');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.line?.text == 'Done with the lexer.',
            );
            await world.pause(agent.chatId, session: 'l682-paused');
            clock = sentAt;
          });

          test('when you send it blue.png with no words, '
              'then its row says Picture.', () async {
            await world.agents.sendToChat(
              agent.chatId,
              '',
              images: [
                ChatImage(name: 'blue.png', bytes: png([1])),
              ],
            );
            await pumpEventQueue();

            expect(world.list.rowOf(agent.chatId)?.line?.text, 'Picture');
          });

          test('when you send it blue.png and red.png with no words, '
              'then its row says 2 pictures.', () async {
            await world.agents.sendToChat(
              agent.chatId,
              '',
              images: [
                ChatImage(name: 'blue.png', bytes: png([1])),
                ChatImage(name: 'red.png', bytes: png([2])),
              ],
            );
            await pumpEventQueue();

            expect(world.list.rowOf(agent.chatId)?.line?.text, '2 pictures');
          });

          test('when you send it blue.png with "Is this the lexer?", '
              'then its row says your words alone.', () async {
            await world.agents.sendToChat(
              agent.chatId,
              'Is this the lexer?',
              images: [
                ChatImage(name: 'blue.png', bytes: png([1])),
              ],
            );
            await pumpEventQueue();

            expect(
              world.list.rowOf(agent.chatId)?.line?.text,
              'Is this the lexer?',
            );
          });
        },
      );

      test(
        'Given a Claude chat whose transcript ends with a picture you sent with no words, '
        'when its row is read, '
        'then its line and its latest message say Picture.',
        () async {
          final world = await ChatWorld.start(builder, now: () => sentAt);
          final agent = await world.launch();
          await world.recordFor(agent, [
            claudePrompt('p1', 'Fix the lexer.', readAt),
            claudeReply('r1', 'Done with the lexer.', readAt, tokens: 1000),
            claudeTurnEnd('e1', readAt),
            claudeImagePrompt('p2', '[Image #1]', sentAt, images: 1),
          ], session: 'l682-mark');

          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.latestMessageAt == sentAt,
          );

          final row = world.list.rowOf(agent.chatId);
          expect(
            (line: row?.line?.text, latest: row?.latestMessage),
            (line: 'Picture', latest: 'Picture'),
          );
        },
      );

      test(
        'Given a chat whose transcript ends with a message of yours that is the path of a picture Ruddr kept, '
        'when its row is read, '
        'then its line and its latest message say Picture.',
        () async {
          final world = await ChatWorld.start(builder, now: () => sentAt);
          final agent = await world.launch();
          await world.recordFor(agent, [
            claudePrompt('p1', 'Fix the lexer.', readAt),
            claudeReply('r1', 'Done with the lexer.', readAt, tokens: 1000),
            claudeTurnEnd('e1', readAt),
            claudePrompt(
              'p2',
              '/srv/ruddr/images/7/20261224T090500.000Z-blue.png',
              sentAt,
            ),
          ], session: 'l682-path');

          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.latestMessageAt == sentAt,
          );

          final row = world.list.rowOf(agent.chatId);
          expect(
            (line: row?.line?.text, latest: row?.latestMessage),
            (line: 'Picture', latest: 'Picture'),
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
