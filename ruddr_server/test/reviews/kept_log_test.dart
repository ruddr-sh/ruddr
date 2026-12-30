import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/reviews/kept_log.dart';
import 'package:test/test.dart';

/// A check's log kept with its review (S970; design page 149): the last of it,
/// packed in pieces, a file that any program unpacks, some of its lines read
/// from the pieces that hold them.
void main() {
  late String path;

  setUp(() async {
    final folder = await Directory.systemTemp.createTemp('kept_log.');
    addTearDown(() => folder.delete(recursive: true));
    path = '${folder.path}/checks/2.log.gz';
  });

  /// More than any log here holds.
  const all = 1 << 20;

  /// A log of [lines] lines, each "tide" and its number.
  String tides(int lines) => [
    for (var line = 1; line <= lines; line++) 'tide $line\n',
  ].join();

  /// [log] as a check's, come from GitHub in parts of [part] bytes, and kept
  /// at [path], packed [piece] bytes at a time, the last [most] of it.
  Future<KeptLog> kept(
    String log, {
    int part = 300,
    int piece = 1000,
    int most = LogRead.most,
  }) async {
    final bytes = utf8.encode(log);
    final read = await LogRead.of(
      Stream.fromIterable([
        for (var at = 0; at < bytes.length; at += part)
          bytes.sublist(
            at,
            at + part < bytes.length ? at + part : bytes.length,
          ),
      ]),
      steps: const [],
      piece: piece,
      most: most,
    );
    return read.keep(
      path,
      name: 'App tests',
      commit: 'c1' * 20,
      state: ReviewChecksState.failed,
    );
  }

  /// The words of [lines], and the number of the first.
  (int, String) wordsOf(ReviewCheckLines lines) =>
      (lines.first, [for (final line in lines.lines) line.text].join(', '));

  group('Given a log of 1000 lines, kept in pieces of 1000 bytes,', () {
    late KeptLog log;

    setUp(() async {
      log = await kept(tides(1000));
    });

    test(
      'when lines 498 to 501 are read, '
      'then they\'re those.',
      () async {
        final lines = await log.lines(498, 501, most: all);

        expect(wordsOf(lines), (498, 'tide 498, tide 499, tide 500, tide 501'));
      },
    );

    test(
      'when all of its lines are read, '
      'then each comes once, in its place.',
      () async {
        final lines = await log.lines(1, 1000, most: all);

        expect(
          [for (final line in lines.lines) line.text],
          [for (var line = 1; line <= 1000; line++) 'tide $line'],
        );
      },
    );

    test(
      'when lines 999 to 1200 are read, '
      'then they\'re its last two.',
      () async {
        final lines = await log.lines(999, 1200, most: all);

        expect(wordsOf(lines), (999, 'tide 999, tide 1000'));
      },
    );

    test(
      'when its lines from 498 on are read, in 40 bytes at most, '
      'then they\'re the first that fit.',
      () async {
        final lines = await log.lines(498, 1000, most: 40);

        expect(
          wordsOf(lines),
          (498, 'tide 498, tide 499, tide 500, tide 501, tide 502'),
        );
      },
    );

    test(
      'when its lines to 502 are read from the last, in 40 bytes at most, '
      'then they\'re the last that fit, in their order.',
      () async {
        final lines = await log.lines(1, 502, most: 40, fromLast: true);

        expect(
          wordsOf(lines),
          (498, 'tide 498, tide 499, tide 500, tide 501, tide 502'),
        );
      },
    );

    test(
      'when a line longer than what may be read is read, '
      'then it comes all the same.',
      () async {
        final lines = await log.lines(498, 1000, most: 3);

        expect(wordsOf(lines), (498, 'tide 498'));
      },
    );

    test(
      'when "TIDE 99" is looked for in it, in quotes, for three lines at most, '
      'then the first three with it are found, of eleven.',
      () async {
        final found = await log.find('"TIDE 99"', most: 3);

        expect([found.all, ...found.lines], [11, 99, 990, 991]);
      },
    );

    test(
      'when 99 and TIDE are looked for in it, in that order and in no quotes, for three lines at most, '
      'then the first three with both are found, of nineteen.',
      () async {
        final found = await log.find('99 TIDE', most: 3);

        expect([found.all, ...found.lines], [19, 99, 199, 299]);
      },
    );

    test(
      'when no words are looked for in it, '
      'then none are found.',
      () async {
        final found = await log.find('', most: 3);

        expect((found.all, found.lines.length), (0, 0));
      },
    );

    test(
      'when gzip unpacks its file, '
      'then it gives the log whole.',
      () async {
        final unpacked = await Process.run('gzip', ['-dc', path]);

        expect(unpacked.stdout, tides(1000));
      },
    );

    test(
      'when it\'s opened again from the disk, '
      'then it has the same lines, its job\'s name, its commit and how it ended.',
      () async {
        final again = (await KeptLog.at(path))!;
        final lines = await again.lines(498, 499, most: all);

        expect(
          (
            wordsOf(lines),
            again.firstLine,
            again.lastLine,
            again.missingBytes,
            again.name,
            again.commit,
            again.state,
          ),
          (
            (498, 'tide 498, tide 499'),
            1,
            1000,
            0,
            'App tests',
            'c1' * 20,
            ReviewChecksState.failed,
          ),
        );
      },
    );

    test(
      'when its file is gone, and it\'s looked for, '
      'then there is none.',
      () async {
        await File(path).delete();

        expect(await KeptLog.at(path), isNull);
      },
    );
  });

  group(
    'Given a log of 1000 lines, of which the last 4000 bytes at least are to be kept,',
    () {
      late KeptLog log;

      setUp(() async {
        log = await kept(tides(1000), most: 4000);
      });

      test(
        'when it\'s kept, '
        'then what\'s kept and what\'s missing make all of it.',
        () async {
          final held = gzip.decode(await File(path).readAsBytes());

          expect(
            (
              held.length + log.missingBytes,
              held.length >= 4000,
              log.missingBytes > 0,
            ),
            (utf8.encode(tides(1000)).length, true, true),
          );
        },
      );

      test(
        'when its first lines are read, '
        'then they\'re the first kept, by their numbers in the whole log.',
        () async {
          final first = log.firstLine;
          final lines = await log.lines(1, first + 1, most: all);

          expect(wordsOf(lines), (first, 'tide $first, tide ${first + 1}'));
        },
      );

      test(
        'when its last line is read, '
        'then it\'s line 1000.',
        () async {
          final lines = await log.lines(log.lastLine, log.lastLine, most: all);

          expect(wordsOf(lines), (1000, 'tide 1000'));
        },
      );
    },
  );

  test(
    'Given a log of an accented word a line, whose letters fall on both sides of what comes at once, '
    'when it\'s kept, '
    'then each word is whole.',
    () async {
      final log = await kept('maré\n' * 40, part: 7, piece: 50);
      final lines = await log.lines(1, 40, most: all);

      expect(
        [for (final line in lines.lines) line.text],
        List.filled(40, 'maré'),
      );
    },
  );

  test(
    'Given a log with a line of 2500 bytes, longer than a piece, '
    'when it\'s kept, '
    'then the line goes on as the next, and nothing of it is lost.',
    () async {
      final log = await kept('low\n${'a' * 2500}\nhigh\n');
      final lines = await log.lines(1, log.lastLine, most: all);

      expect(
        (
          lines.lines.first.text,
          [
            for (final line in lines.lines.sublist(1, lines.lines.length - 1))
              line.text,
          ].join(),
          lines.lines.last.text,
        ),
        ('low', 'a' * 2500, 'high'),
      );
    },
  );

  test(
    'Given a log with "the tide is out" coloured midway, at a time GitHub wrote, '
    'when "tide is" is looked for in it, in quotes, '
    'then its line is found.',
    () async {
      final log = await kept(
        '2026-12-10T09:00:04.1000000Z low\n'
        '2026-12-10T09:00:04.2000000Z the \x1b[31;1mtide\x1b[0m is out\n',
      );
      final found = await log.find('"tide is"', most: 5000);

      expect([found.all, ...found.lines], [1, 2]);
    },
  );

  group(
    'Given a log with a line that said "Resolving packages 10%", and then "Downloading packages 100%" over it,',
    () {
      late KeptLog log;

      setUp(() async {
        log = await kept(
          'low\nResolving packages 10%\rDownloading packages 100%\n',
        );
      });

      test(
        'when "resolving 100%" is looked for in it, '
        'then none is found, as the line no longer says it.',
        () async {
          final found = await log.find('resolving 100%', most: 5000);

          expect((found.all, found.lines.length), (0, 0));
        },
      );

      test(
        'when "downloading 100%" is looked for in it, '
        'then its line is found.',
        () async {
          final found = await log.find('downloading 100%', most: 5000);

          expect([found.all, ...found.lines], [1, 2]);
        },
      );
    },
  );

  group(
    'Given a log with "the tide table" as a link to tides.example, for a terminal,',
    () {
      late KeptLog log;

      setUp(() async {
        log = await kept(
          'low\nsee \x1b]8;;https://tides.example/\x1b\\the tide table'
          '\x1b]8;;\x1b\\\n',
        );
      });

      test(
        'when "example" is looked for in it, '
        'then none is found, as the line doesn\'t show it.',
        () async {
          final found = await log.find('example', most: 5000);

          expect((found.all, found.lines.length), (0, 0));
        },
      );

      test(
        'when "see the tide table" is looked for in it, in quotes, '
        'then its line is found.',
        () async {
          final found = await log.find('"see the tide table"', most: 5000);

          expect([found.all, ...found.lines], [1, 2]);
        },
      );
    },
  );

  test(
    'Given a log with "reading kestrel", the cursor hidden midway, '
    'when "reading kestrel" is looked for in it, in quotes, '
    'then its line is found.',
    () async {
      final log = await kept('low\nreading \x1b[?25lkestrel\x1b[?25h\n');
      final found = await log.find('"reading kestrel"', most: 5000);

      expect([found.all, ...found.lines], [1, 2]);
    },
  );

  test(
    'Given a log with "reading kestrel", its first word red and its colour ended as tput ends one, '
    'when "reading kestrel" is looked for in it, in quotes, '
    'then its line is found.',
    () async {
      final log = await kept(
        'low\n\x1b[31mreading\x1b(B\x1b[m kestrel\n',
      );
      final found = await log.find('"reading kestrel"', most: 5000);

      expect([found.all, ...found.lines], [1, 2]);
    },
  );

  test(
    'Given a log that ends with no newline, '
    'when it\'s kept, '
    'then its last line is there.',
    () async {
      final log = await kept('low\nhigh');
      final lines = await log.lines(1, log.lastLine, most: all);

      expect(wordsOf(lines), (1, 'low, high'));
    },
  );

  test(
    'Given an empty log, '
    'when it\'s kept, '
    'then it has no line.',
    () async {
      final log = await kept('');
      final lines = await log.lines(1, 200, most: all);

      expect((log.lastLine, lines.lines.length), (0, 0));
    },
  );
}
