import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/timing/hour_files.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until, untilDone;
import '../support/scratch_files.dart' show newScratch;
import '../support/slow_disk.dart';

/// How long the lines kept by the hour stand, and how much they may hold
/// together, waiting or written (S965), as the devices' frames do, whatever a
/// device tells, or when it tells nothing more.
void main() {
  /// The hours whose files [folder] holds, in order (mechanics only).
  List<String> hoursIn(String folder) => [
    for (final entry in Directory(folder).listSync())
      entry.uri.pathSegments.last.replaceAll('.jsonl', ''),
  ]..sort();

  /// The `n` of each line kept in [folder], in order (mechanics only).
  Future<List<Object?>> numbersIn(String folder) async => [
    for (final (at: _, :json) in await HourFiles.read(
      folder,
      since: DateTime.utc(2026),
    ))
      json['n'],
  ];

  group(
    'Given lines kept a week, those of 30 November at 09:00 and of 7 December at 12:00, at 12:30 on 8 December,',
    () {
      late String folder;
      late DateTime now;
      late HourFiles files;

      setUp(() async {
        folder = await newScratch('hours');
        for (final hour in ['2026-11-30T09', '2026-12-07T12']) {
          File('$folder/$hour.jsonl').writeAsStringSync('');
        }
        now = DateTime.utc(2026, 12, 8, 12, 30);
        files = HourFiles(
          folder: folder,
          kept: const Duration(days: 7),
          what: 'the lines',
          now: () => now,
        );
        addTearDown(files.close);
      });

      test(
        'when the server starts, and no line comes, '
        'then those older than a week go, and the others stay.',
        () async {
          files.start();
          await until(
            () => !File('$folder/2026-11-30T09.jsonl').existsSync(),
            what: 'the oldest file gone',
          );

          expect(hoursIn(folder), ['2026-12-07T12']);
        },
      );

      test(
        'when the server started, and a week goes by with no line, '
        'then none is left.',
        () async {
          files.start(every: const Duration(milliseconds: 10));
          await until(
            () => !File('$folder/2026-11-30T09.jsonl').existsSync(),
            what: 'the oldest file gone',
          );
          now = DateTime.utc(2026, 12, 15, 12, 30);
          await until(
            () => !File('$folder/2026-12-07T12.jsonl').existsSync(),
            what: 'the other file gone',
          );

          expect(hoursIn(folder), isEmpty);
        },
      );
    },
  );

  group(
    'Given files that may hold 800 bytes together, and those of 09:00, 10:00 and 11:00 with 300 each,',
    () {
      late String folder;
      late HourFiles files;

      setUp(() async {
        folder = await newScratch('hours');
        for (final hour in [
          '2026-12-01T09',
          '2026-12-01T10',
          '2026-12-01T11',
        ]) {
          File('$folder/$hour.jsonl').writeAsStringSync('x' * 300);
        }
        files = HourFiles(
          folder: folder,
          kept: const Duration(days: 7),
          what: 'the lines',
          most: 800,
          now: () => DateTime.utc(2026, 12, 1, 12, 30),
        );
        addTearDown(files.close);
      });

      test(
        'when a line is kept at 12:30, '
        'then the oldest hour\'s goes, and the others stay beside its own.',
        () async {
          files.keep({'n': 1});
          await files.flush();

          expect(hoursIn(folder), [
            '2026-12-01T10',
            '2026-12-01T11',
            '2026-12-01T12',
          ]);
        },
      );
    },
  );

  // Each line here is 40 bytes with its newline: its time, and an `n` of one
  // figure.
  group(
    'Given no line yet, and files where an hour may hold three lines of 40 bytes, and not a fourth,',
    () {
      late String folder;
      late DateTime now;
      late HourFiles files;

      setUp(() async {
        folder = await newScratch('hours');
        now = DateTime.utc(2026, 12, 1, 12, 30);
        files = HourFiles(
          folder: folder,
          kept: const Duration(days: 7),
          what: 'the lines',
          most: 8 * 150,
          now: () => now,
        );
        addTearDown(files.close);
      });

      test(
        'when five lines come at once at 12:30, and one at 13:00, '
        'then the first three are kept, and that of 13:00.',
        () async {
          for (final n in [1, 2, 3, 4, 5]) {
            files.keep({'n': n});
          }
          await files.flush();
          now = DateTime.utc(2026, 12, 1, 13);
          files.keep({'n': 6});
          await files.flush();

          expect(await numbersIn(folder), [1, 2, 3, 6]);
        },
      );

      test(
        'when two lines come at 12:30, and then two more, '
        'then the first of these is kept, and the other isn\'t.',
        () async {
          files
            ..keep({'n': 1})
            ..keep({'n': 2});
          await files.flush();
          files
            ..keep({'n': 3})
            ..keep({'n': 4});
          await files.flush();

          expect(await numbersIn(folder), [1, 2, 3]);
        },
      );

      test(
        'when the disk holds back a line of 12:30, four come at 13:00 meanwhile, and one more once it answers, '
        'then the two that had room to wait are kept, and the last.',
        () async {
          final path = '$folder/2026-12-01T12.jsonl';
          final disk = SlowDisk({path});
          files.keep({'n': 1});
          final held = disk.run(files.flush);
          await until(
            () => disk.asked.contains(path),
            what: 'the disk asked for the hour\'s file',
          );
          now = DateTime.utc(2026, 12, 1, 13);
          final waiting = <Future<void>>[];
          for (final n in [2, 3, 4, 5]) {
            files.keep({'n': n});
            waiting.add(files.flush());
          }
          disk.answer();
          await untilDone(
            Future.wait([held, ...waiting]),
            'the lines that waited',
          );
          files.keep({'n': 6});
          await files.flush();

          expect(await numbersIn(folder), [1, 2, 3, 6]);
        },
      );
    },
  );
}
