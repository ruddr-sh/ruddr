import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/counted_reads.dart';
import 'support/fixtures.dart';

/// A chat row's read of its transcripts from where a read before reached
/// (S301; startup.md, *The server keeps each chat row's last read*): it
/// reads what they gained since, and back from there only for whether a
/// turn whose end it read answered you.
void main() {
  const claude = ClaudeAdapter();
  DateTime at(int minute) => DateTime.utc(2026, 12, 2, 9, minute);

  group(
    'Given a transcript a read before read to its end, its agent\'s "Ready." and its turn\'s end the last of it,',
    () {
      late String path;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/unchanged.jsonl';
        await writeLines(path, [
          claudePrompt('p1', 'Plan the parser.', at(0)),
          claudeReply('r1', 'Ready.', at(1), tokens: 1000),
          claudeTurnEnd('e1', at(1)),
        ]);
      });

      test(
        'when the rail reads its summary from there, '
        'then it reads none of it.',
        () async {
          final reads = CountedReads();
          final readTo = await File(path).length();

          await reads.run(
            () => summarize(
              [TranscriptFile(key: 'unchanged', path: path)],
              claude,
              answersReadTo: at(1),
              floors: {path: readTo},
            ),
          );

          expect(reads.ranges, isEmpty);
        },
      );
    },
  );

  group(
    'Given a transcript a read before read to its end, its agent\'s "Ready." and its turn\'s end the last of it, '
    'whose end a live tail read since, then "Fixed it." at 09:03 written after,',
    () {
      late String path;
      late int readTo;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/tail-read.jsonl';
        await writeLines(path, [
          claudePrompt('p1', 'Plan the parser.', at(0)),
          claudeReply('r1', 'Ready.', at(1), tokens: 1000),
          claudeTurnEnd('e1', at(1)),
        ]);
        readTo = await File(path).length();
        // As a live chat's tail reads where the file's lines end.
        await FileTail.linesOf(path);
        await appendLines(path, [
          claudePrompt('p2', 'Fix it.', at(2)),
          claudeReply('r2', 'Fixed it.', at(3), tokens: 1000),
          claudeTurnEnd('e2', at(3)),
        ]);
      });

      group(
        'when the rail reads its summary from where that read reached,',
        () {
          late CountedReads reads;
          late TranscriptSummary summary;

          setUpAll(() async {
            reads = CountedReads();
            summary = await reads.run(
              () => summarize(
                [TranscriptFile(key: 'tail-read', path: path)],
                claude,
                answersReadTo: at(1),
                floors: {path: readTo},
              ),
            );
          });

          test('then it reads none of what that read reached.', () {
            expect([
              for (final range in reads.ranges)
                if (range.start < readTo) range,
            ], isEmpty);
          });

          test('then it finds "Fixed it.", written after.', () {
            expect(summary.latestMessage?.text, 'Fixed it.');
          });
        },
      );
    },
  );

  group(
    'Given a transcript a read before read to its end amid a turn of yours, "Fix it." at 09:02 answered by "Working on it.", '
    'then the turn\'s end at 09:04 written after,',
    () {
      late String path;
      late int readTo;

      setUpAll(() async {
        path = '${(await scratchFolder()).path}/open-turn.jsonl';
        await writeLines(path, [
          claudePrompt('p1', 'Plan the parser.', at(0)),
          claudeReply('r1', 'Ready.', at(1), tokens: 1000),
          claudeTurnEnd('e1', at(1)),
          claudePrompt('p2', 'Fix it.', at(2)),
          claudeReply('r2', 'Working on it.', at(3), tokens: 1000),
        ]);
        readTo = await File(path).length();
        await appendLines(path, [claudeTurnEnd('e2', at(4))]);
      });

      group('when the rail reads its summary from where that read reached,', () {
        late TranscriptSummary summary;

        setUpAll(() async {
          summary = await summarize(
            [TranscriptFile(key: 'open-turn', path: path)],
            claude,
            answersReadTo: at(1),
            floors: {path: readTo},
          );
        });

        test(
          'then it finds the agent last answered you at that turn\'s end, 09:04.',
          () {
            expect(summary.answeredAt, at(4));
          },
        );
      });
    },
  );
}
