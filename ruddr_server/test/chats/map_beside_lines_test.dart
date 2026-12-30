import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' as waits;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart'
    show appendLines, scratchFolder, writeLines;
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse;
import 'support/model_world.dart';

/// A device that connects while a chat's agent writes takes the chat with
/// its map as the server holds it (S803): nothing of what its map hasn't
/// cut is read again for it, however much that is.
void main() {
  withServerpod(
    'A device that connects as a chat\'s agent writes',
    (sessionBuilder, endpoints) {
      final at = DateTime.utc(2026, 12, 20, 12);

      group(
        'Given a chat whose map holds forty calls uncut, each with 50 KiB of output, held by the desktop,',
        () {
          late ModelWorld world;
          late Teammate chat;
          late CountedReads reads;
          late String path;

          setUpAll(() async {
            reads = CountedReads(
              only: (path) => path.endsWith('app-session.jsonl'),
            );
            await reads.run(() async {
              world = await ModelWorld.start(sessionBuilder);
              chat = await world.chatWith('app', [
                claudePrompt('p1', 'Read every part.', at),
                for (var n = 0; n < 40; n++) ...[
                  claudeToolUse('c$n', 'Bash', {'command': 'cat $n'}, at),
                  claudeOutput('o$n', 'c$n', 'x' * 50 * 1024, at),
                ],
                claudeReply('r1', 'Read.', at, tokens: 40000),
                claudeTurnEnd('e1', at),
              ], last: 'Read.');
              await world.wholeModelOf(world.watch(), chat.chatId);
            });
            path = (await world.chats.transcripts.transcriptsOf(
              chat.chatId,
            )).single.path;
          });

          group(
            'when its agent writes "One more." and the phone connects and takes its model whole,',
            () {
              late ChatModel model;
              late int heldTo;
              late List<int> starts;

              setUpAll(() async {
                heldTo = reads.ranges
                    .map((range) => range.end)
                    .reduce((a, b) => a > b ? a : b);
                reads.ranges.clear();
                await reads.run(() async {
                  await appendLines(path, [
                    claudeReply('r2', 'One more.', at, tokens: 41000),
                  ]);
                  await waits.until(
                    () =>
                        world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                        'One more.',
                    what: 'the row to read "One more."',
                  );
                  final phone = world.watch();
                  model = await world.wholeModelOf(phone, chat.chatId);
                });
                starts = [for (final range in reads.ranges) range.start];
              });

              test('then its map counts the new reply.', () {
                expect(
                  model.map.stretches.fold<int>(
                    0,
                    (sum, stretch) => sum + stretch.messages,
                  ),
                  3,
                );
              });

              test(
                'then nothing before the new reply was read for it but the mark of where its file ended.',
                () {
                  expect(
                    starts,
                    everyElement(
                      greaterThanOrEqualTo(heldTo - FileTail.checked),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      test(
        'Given a chat of two sessions, each a message and its reply, held by the desktop, then the first one\'s transcript taken away, '
        'when the phone connects and takes its model whole, '
        'then its map counts the second\'s two messages alone (S922).',
        () async {
          final world = await ModelWorld.start(sessionBuilder);
          final chat = await world.chatWith('app', [
            claudePrompt('p1', 'Plan the harbor.', at),
            claudeReply('r1', 'Planned.', at, tokens: 40000),
            claudeTurnEnd('e1', at),
          ], last: 'Planned.');
          final later = at.add(const Duration(minutes: 5));
          final second = '${(await scratchFolder()).path}/second.jsonl';
          await writeLines(second, [
            claudePrompt('p2', 'Plan the tides.', later),
            claudeReply('r2', 'All planned.', later, tokens: 40000),
            claudeTurnEnd('e2', later),
          ]);
          await world.chats.labelSession(
            chat.agent.id,
            sessionId: 'second',
            path: second,
            source: 'clear',
            at: later.millisecondsSinceEpoch,
          );
          await waits.until(
            () =>
                world.chats.list.rowOf(chat.chatId)?.latestMessage ==
                'All planned.',
            what: 'the row to read "All planned."',
          );
          await world.wholeModelOf(world.watch(), chat.chatId);
          final rows = await world.chats.transcripts.transcriptsOf(chat.chatId);
          await File(rows.first.path).delete();

          final model = await world.wholeModelOf(world.watch(), chat.chatId);

          expect(
            model.map.stretches.fold<int>(
              0,
              (sum, stretch) => sum + stretch.messages,
            ),
            2,
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
