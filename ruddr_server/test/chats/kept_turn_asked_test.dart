import 'dart:async';

import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/slow_disk.dart';
import '../team/support/team_support.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/model_world.dart';

/// A live chat's turn, kept as its agent writes it, is answered as it's
/// held (S808): it stands behind none of the asks of where its transcript's
/// lines end, which the chat's map and its row make one after another.
void main() {
  withServerpod('A kept turn asked', (sessionBuilder, _) {
    DateTime at(int minute, int second) =>
        DateTime.utc(2026, 12, 27, 9, minute, second);

    group(
      'Given a live chat whose last turn ended with "High water at dawn.", its turn kept, '
      'and an ask of where its transcript\'s lines end that the disk hasn\'t answered,',
      () {
        late ModelWorld world;
        late int chatId;

        setUpAll(() async {
          world = await ModelWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          final chat = await world.chatWith('app', [
            claudePrompt('p1', 'When is high water?', at(1, 0)),
            claudeReply('r1', 'High water at dawn.', at(1, 10), tokens: 1000),
            claudeTurnEnd('e1', at(1, 11)),
          ], last: 'High water at dawn.');
          chatId = chat.chatId;
          final transcripts = world.chats.transcripts;
          await transcripts.turn(chatId);
          final path = (await transcripts.transcriptsOf(chatId)).last.path;
          final disk = SlowDisk({path});
          addTearDown(disk.answer);
          unawaited(disk.run(() => FileTail.linesOf(path)));
          await until(
            () => disk.asked.contains(path),
            what: 'the ask to reach the disk',
          );
        });

        test(
          'when its turn is asked for, '
          'then it comes, "High water at dawn." its last words.',
          () async {
            final turn = await untilDone(
              world.chats.transcripts.turn(chatId),
              'the kept turn',
            );

            expect(
              turn.turn.items.lastWhere((item) => item.text != null).text,
              'High water at dawn.',
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
