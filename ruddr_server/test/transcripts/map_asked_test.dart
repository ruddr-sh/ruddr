import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/slow_disk.dart';
import 'support/agent_moves.dart';

/// A chat's map asks after all of its sessions' transcripts at once (S808):
/// one after another, each answer would wait for the server's loop again.
void main() {
  withServerpod('A chat\'s map asked for', (builder, _) {
    DateTime at(int minute) => DateTime.utc(2026, 10, 2, 9, minute);

    group(
      'Given a chat in its third session, its map read, and a disk that answers nothing of the three transcripts,',
      () {
        late AgentMoves moves;
        late SlowDisk disk;

        setUp(() async {
          moves = await AgentMoves.start(
            builder,
            agent: AgentKind.claude,
            createdAt: at(0),
          );
          for (final (index, session) in ['s-1', 's-2', 's-3'].indexed) {
            await moves.writes(session, [
              claudePrompt('p-$session', 'When is high water?', at(index)),
              claudeReply(
                'r-$session',
                'High water at dawn.',
                at(index),
                tokens: 1000,
              ),
              claudeTurnEnd('e-$session', at(index)),
            ]);
            await moves.labels(
              AgentKind.claude,
              session,
              source: index == 0 ? 'startup' : 'clear',
              at: at(index),
            );
          }
          await moves.service.map(moves.chat.id!);
          disk = SlowDisk({
            for (final session in ['s-1', 's-2', 's-3']) moves.pathOf(session),
          });
        });

        test(
          'when its map is asked for, '
          'then all three are asked after, none waiting for another\'s answer.',
          () async {
            final map = disk.run(() => moves.service.map(moves.chat.id!));
            addTearDown(() async {
              disk.answer();
              await map;
            });
            await until(
              () => disk.asked.length == 3,
              what: 'all three transcripts to be asked after',
            );

            expect(disk.asked, disk.paths);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
