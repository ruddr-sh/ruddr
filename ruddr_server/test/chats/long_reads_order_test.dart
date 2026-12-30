import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import '../transcripts/support/large_transcripts.dart';
import 'support/chat_world.dart';

/// The line of long reads of the chats' transcripts goes by who looks (S945):
/// as one of those under way ends, the next is the chat's a device shows, then
/// the others', in the order they were asked.
void main() {
  withServerpod('The line of long reads', (sessionBuilder, endpoints) {
    group(
      'Given two chats of 2 MiB, the links of the first and then the second\'s asked for, both waiting behind as many long reads as the server makes at once,',
      () {
        late ChatWorld world;
        late List<int> chats;
        late List<Future<void> Function()> underWay;
        late List<String> order;
        late Future<void> answered;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          // Its terminals made before their transcripts' first lines, so their
          // processes wrote them (S239; mechanics only).
          world.terminals.createdAt = DateTime.now().toUtc().subtract(
            const Duration(days: 2),
          );
          firstReadApart = () => world.list.transcriptsShown;
          addTearDown(() => firstReadApart = null);
          final folder = (await scratchFolder()).path;
          chats = [];
          for (var n = 0; n < 2; n++) {
            final path = '$folder/chat-$n.jsonl';
            await writeLargeTranscript(
              path,
              mib: 2,
              leftRunning: 'Follow the build',
            );
            final agent = await world.launch();
            await world.labelSession(agent.id, sessionId: 's-$n', path: path);
            world.terminals.status(agent.id, 'idle');
            // Its own long read, for what it left running, is over.
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.runningCommand ==
                  'Follow the build',
              what: 'chat $n\'s transcript to be read for its commands',
            );
            chats.add(agent.chatId);
          }
          underWay = await holdEachReadApart();
          await until(
            () => longReadsWaiting == 0,
            what: 'the reads that hold the line to be under way',
          );
          order = [];
          final first = world.transcripts.links(chats.first);
          await until(
            () => longReadsWaiting == 1,
            what: 'the first chat\'s links to wait',
          );
          final second = world.transcripts.links(chats.last);
          await until(
            () => longReadsWaiting == 2,
            what: 'the second chat\'s links to wait',
          );
          answered = Future.wait([
            first.then((_) => order.add('first')),
            second.then((_) => order.add('second')),
          ]);
        });

        test(
          'when one of those under way ends and no device shows a chat, '
          'then the first chat\'s links come first.',
          () async {
            await underWay.first();
            await untilDone(answered, 'both chats\' links');

            expect(order, ['first', 'second']);
          },
        );

        test(
          'when a device shows the second chat and one of those under way ends, '
          'then the second chat\'s links come first.',
          () async {
            await world.list.seen(chats.last, shows: true);
            await underWay.first();
            await untilDone(answered, 'both chats\' links');

            expect(order, ['second', 'first']);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
