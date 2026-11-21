import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// Every call's time, kept a day in the hour's file (S155), and what a
/// morning of them says by call: the median, the 95th percentile and the
/// slowest.
void main() {
  group(
    'Given the calls\' times kept in a scratch folder, the clock at 09:59 on 21 November, UTC,',
    () {
      late String folder;
      late DateTime now;
      late CallTimes times;

      setUp(() async {
        folder = (await scratchFolder()).path;
        now = DateTime.utc(2026, 11, 21, 9, 59);
        times = CallTimes(folder: folder, now: () => now);
      });

      test(
        'when decisions.answer is kept at 09:59 taking 412 ms, and chats.seen at 10:00 taking 3 ms, '
        'then each is a line of its own hour\'s file.',
        () async {
          times.record('decisions.answer', const Duration(milliseconds: 412));
          now = DateTime.utc(2026, 11, 21, 10);
          times.record('chats.seen', const Duration(milliseconds: 3));
          await times.flush();

          expect(
            {
              for (final hour in ['2026-11-21T09', '2026-11-21T10'])
                hour: [
                  for (final line in File(
                    '$folder/$hour.jsonl',
                  ).readAsLinesSync())
                    jsonDecode(line),
                ],
            },
            {
              '2026-11-21T09': [
                {
                  'at': '2026-11-21T09:59:00.000Z',
                  'call': 'decisions.answer',
                  'ms': 412,
                },
              ],
              '2026-11-21T10': [
                {
                  'at': '2026-11-21T10:00:00.000Z',
                  'call': 'chats.seen',
                  'ms': 3,
                },
              ],
            },
          );
        },
      );

      test(
        'when hour files from 08:00 the day before and 10:00 the day before are there, and a call is kept, '
        'then the one older than a day goes, and the other stays.',
        () async {
          for (final hour in ['2026-11-20T08', '2026-11-20T10']) {
            File('$folder/$hour.jsonl').writeAsStringSync('');
          }

          times.record('chats.seen', const Duration(milliseconds: 3));
          await times.flush();

          expect(
            [
              for (final entry in Directory(folder).listSync())
                entry.uri.pathSegments.last,
            ]..sort(),
            ['2026-11-20T10.jsonl', '2026-11-21T09.jsonl'],
          );
        },
      );

      test(
        'when decisions.answer is kept twenty times, 1 ms to 19 ms and a last of 400 ms, and chats.seen once at 06:00, '
        'then the morning since 07:00 says decisions.answer: twenty calls, a median of 10 ms, a 95th percentile of 19 ms and a slowest of 400 ms.',
        () async {
          now = DateTime.utc(2026, 11, 21, 6);
          times.record('chats.seen', const Duration(milliseconds: 3));
          now = DateTime.utc(2026, 11, 21, 9, 59);
          for (var ms = 1; ms <= 19; ms++) {
            times.record('decisions.answer', Duration(milliseconds: ms));
          }
          times.record('decisions.answer', const Duration(milliseconds: 400));
          await times.flush();

          final read = await CallTimes.read(
            folder,
            since: DateTime.utc(2026, 11, 21, 7),
          );

          expect(
            {
              for (final MapEntry(key: call, value: each) in read.entries)
                call: spreadOf(each),
            },
            {
              'decisions.answer': (
                count: 20,
                median: 10.0,
                p95: 19.0,
                slowest: 400.0,
              ),
            },
          );
        },
      );
    },
  );
}
