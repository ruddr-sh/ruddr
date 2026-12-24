import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/timing/call_time.dart';
import 'package:ruddr_server/src/timing/call_times.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/model_build.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapRead;
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// Every call's time, kept a day in the hour's file (S155), and what a
/// morning of them says by call: the median, the 95th percentile and the
/// slowest; and each chat model's build, kept in the same files (S342).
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
          times.record(
            const CallTime('decisions.answer', Duration(milliseconds: 412)),
          );
          now = DateTime.utc(2026, 11, 21, 10);
          times.record(const CallTime('chats.seen', Duration(milliseconds: 3)));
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

          times.record(const CallTime('chats.seen', Duration(milliseconds: 3)));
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
          times.record(const CallTime('chats.seen', Duration(milliseconds: 3)));
          now = DateTime.utc(2026, 11, 21, 9, 59);
          for (var ms = 1; ms <= 19; ms++) {
            times.record(
              CallTime('decisions.answer', Duration(milliseconds: ms)),
            );
          }
          times.record(
            const CallTime('decisions.answer', Duration(milliseconds: 400)),
          );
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

      group(
        'when chats.seen is kept, taking 412 ms, 310 of them waiting for the database\'s writer, held by the threads for 190.5 ms, the loop held for 40 of them, and by state.fact for 110 ms, '
        'and the calls are read,',
        () {
          late Object? line;
          late CallTime read;

          setUp(() async {
            times.record(
              const CallTime(
                'chats.seen',
                Duration(milliseconds: 412),
                parts: {CallPart.writer: Duration(milliseconds: 310)},
                holds: {
                  'state.fact': WriterHold(Duration(milliseconds: 110)),
                  'threads': WriterHold(
                    Duration(microseconds: 190500),
                    loop: Duration(milliseconds: 40),
                  ),
                },
              ),
            );
            await times.flush();
            line = jsonDecode(
              File('$folder/2026-11-21T09.jsonl').readAsStringSync(),
            );
            read = (await CallTimes.readCalls(
              folder,
              since: DateTime.utc(2026, 11, 21, 7),
            )).single.call;
          });

          test('then its line names each holder beside the wait.', () {
            expect(line, {
              'at': '2026-11-21T09:59:00.000Z',
              'call': 'chats.seen',
              'ms': 412,
              'writer': 310,
              'holds': {
                'threads': {'ms': 190.5, 'loop': 40},
                'state.fact': {'ms': 110},
              },
            });
          });

          test('then its words name each holder, the longest first.', () {
            expect(
              read.words,
              'writer 310 ms · the rest 102 ms · '
              'threads held the writer 190 ms, the loop 40 ms of it · '
              'state.fact held the writer 110 ms',
            );
          });
        },
      );

      group(
        'when a desktop\'s build of chat 26\'s model is kept at 09:59, 12th on its stream, the first, taking 4,321.5 ms, 4,100 of them in the queue, 190.25 its map\'s, cut anew, and 1 each other part\'s, holding 78 items, 2 decisions, 1 page and 52 stretches, '
        'and decisions.answer is kept beside it, '
        'and the builds and the calls since 07:00 are read,',
        () {
          late List<({DateTime at, ModelBuild build})> builds;
          late Map<String, List<double>> calls;

          setUp(() async {
            final build = ModelBuild(
              chatId: 26,
              device: 'desktop',
              stream: 1,
              place: 12,
              took: const Duration(microseconds: 4321500),
              parts: {
                for (final part in BuildPart.values)
                  part: switch (part) {
                    BuildPart.queue => const Duration(milliseconds: 4100),
                    BuildPart.map => const Duration(microseconds: 190250),
                    _ => const Duration(milliseconds: 1),
                  },
              },
              map: MapRead.cutAnew,
              items: 78,
              decisions: 2,
              pages: 1,
              stretches: 52,
            );
            times.recordBuild(build);
            times.record(
              const CallTime('decisions.answer', Duration(milliseconds: 412)),
            );
            await times.flush();
            final since = DateTime.utc(2026, 11, 21, 7);
            builds = await CallTimes.readBuilds(folder, since: since);
            calls = await CallTimes.read(folder, since: since);
          });

          test(
            'then the builds give it back, at 09:59, as it was kept.',
            () {
              expect(
                [
                  for (final (:at, :build) in builds)
                    [
                      at,
                      build.chatId,
                      build.device,
                      build.stream,
                      build.place,
                      build.took,
                      build.parts,
                      build.map,
                      build.items,
                      build.decisions,
                      build.pages,
                      build.stretches,
                    ],
                ],
                [
                  [
                    DateTime.utc(2026, 11, 21, 9, 59),
                    26,
                    'desktop',
                    1,
                    12,
                    const Duration(microseconds: 4321500),
                    {
                      BuildPart.ready: const Duration(milliseconds: 1),
                      BuildPart.tail: const Duration(milliseconds: 1),
                      BuildPart.queue: const Duration(milliseconds: 4100),
                      BuildPart.turn: const Duration(milliseconds: 1),
                      BuildPart.records: const Duration(milliseconds: 1),
                      BuildPart.lock: const Duration(milliseconds: 1),
                      BuildPart.map: const Duration(microseconds: 190250),
                      BuildPart.mapWait: const Duration(milliseconds: 1),
                      BuildPart.state: const Duration(milliseconds: 1),
                      BuildPart.threads: const Duration(milliseconds: 1),
                      BuildPart.screen: const Duration(milliseconds: 1),
                      BuildPart.history: const Duration(milliseconds: 1),
                    },
                    MapRead.cutAnew,
                    78,
                    2,
                    1,
                    52,
                  ],
                ],
              );
            },
          );

          test('then the calls leave it out.', () {
            expect(calls.keys, ['decisions.answer']);
          });
        },
      );
    },
  );
}
