import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/transcripts/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:ruddr_server/src/transcripts/summary.dart';
import 'package:test/test.dart';

import 'support/counted_reads.dart';
import 'support/fixtures.dart';

void main() {
  group('Given a transcript that ends with an 8 MiB line,', () {
    late String path;

    setUpAll(() async {
      path = '${(await scratchFolder()).path}/long.jsonl';
      await writeLines(path, [
        prompt('first', 'Before the long line'),
        jsonEncode({'type': 'ignored', 'padding': 'x' * (8 * 1024 * 1024)}),
      ]);
    });

    group('when the rail reads its summary,', () {
      late TranscriptSummary summary;
      late int read;

      setUpAll(() async {
        final counted = CountedReads();
        summary = await counted.run(
          () => summarize([
            TranscriptFile(key: 'long', path: path),
          ], const ClaudeAdapter()),
        );
        read = counted.bytes;
      });

      test(
        'then it reads at most 4 MiB of the file, its growing windows '
        'included.',
        () {
          expect(read, lessThanOrEqualTo(4 * 1024 * 1024));
        },
      );

      test(
        'then the line that doesn\'t fit ends it, without the message '
        'before it.',
        () {
          expect(summary.latestMessage, isNull);
        },
      );
    });
  });

  test(
    'Given a transcript of a whole line, then a line still being written one byte short of 4 MiB, '
    'when the rail reads its summary, '
    'then it reads at most 4 MiB of the file.',
    () async {
      final path = '${(await scratchFolder()).path}/writing.jsonl';
      await File(path).writeAsString('{}\n${'x' * (4 * 1024 * 1024 - 1)}');
      final counted = CountedReads();

      await counted.run(
        () => summarize([
          TranscriptFile(key: 'writing', path: path),
        ], const ClaudeAdapter()),
      );

      expect(counted.bytes, lessThanOrEqualTo(4 * 1024 * 1024));
    },
  );

  test(
    'Given a message followed by a 1 MiB line, '
    'when the rail reads the summary, '
    'then the long line fits and the message before it is found.',
    () async {
      final path = '${(await scratchFolder()).path}/fits.jsonl';
      await writeLines(path, [
        prompt('first', 'Before the long line'),
        jsonEncode({'type': 'ignored', 'padding': 'x' * (1024 * 1024)}),
      ]);

      final summary = await summarize([
        TranscriptFile(key: 'fits', path: path),
      ], const ClaudeAdapter());

      expect(summary.latestMessage?.text, 'Before the long line');
    },
  );
}

String prompt(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': '2026-11-07T08:00:00Z',
  'message': {'content': text},
});
