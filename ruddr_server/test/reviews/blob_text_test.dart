import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/reviews/blob_text.dart';
import 'package:ruddr_server/src/reviews/blob_texts.dart';
import 'package:ruddr_server/src/reviews/review_generated.dart';
import 'package:ruddr_server/src/reviews/review_git.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart' show scratchGit;
import '../team/support/team_support.dart' show gitRepository;
import 'support/measured_file.dart';
import 'support/review_repos.dart' show commitChanges;

/// The lines of a file a review holds (S835; review.md, Loading: a long file
/// is read in pieces, off the frame): each ask costs its own lines, and what
/// it takes to read a long file, and to find them in it, never holds the
/// server.
void main() {
  /// A file of [count] lines, "sled 1 runs down the hill at dusk" the first.
  String sleds(int count) => [
    for (var line = 1; line <= count; line++)
      'sled $line runs down the hill at dusk\n',
  ].join();

  /// The longest the server's loop does nothing else while [read] goes on, as
  /// a timer asked for each millisecond meets it.
  Future<Duration> held(Future<void> Function() read) async {
    final clock = Stopwatch()..start();
    var last = Duration.zero;
    var longest = Duration.zero;
    void turn() {
      final now = clock.elapsed;
      if (now - last > longest) longest = now - last;
      last = now;
    }

    final turns = Timer.periodic(
      const Duration(milliseconds: 1),
      (_) => turn(),
    );
    await read();
    turn();
    turns.cancel();
    return longest;
  }

  group(
    'Given a commit holding a file of 1,000,000 lines, some 38 MB, read by nobody yet,',
    () {
      late String repository;
      late String commit;
      late Uint8List bytes;

      setUpAll(() async {
        repository = await gitRepository(name: 'atlas');
        final sled = sleds(1000000);
        commit = await commitChanges(
          repository,
          'feat: sleds',
          branch: 'main',
          at: '2026-12-28T09:00:00Z',
          files: {'sleds.txt': sled},
        );
        bytes = utf8.encode(sled);
      });

      group('when its lines 500,000 and 500,001 are asked for,', () {
        late List<String> lines;
        late Duration longest;
        late Duration copy;

        setUpAll(() async {
          // The shortest of three, each a first read, as a busy PC can hold
          // the loop too.
          longest = const Duration(minutes: 1);
          copy = const Duration(minutes: 1);
          for (var time = 0; time < 3; time++) {
            final texts = BlobTexts(ReviewGit(environment: scratchGit));
            final read = await held(() async {
              final file = await texts.textAt(repository, commit, 'sleds.txt');
              lines = await file!.lines(500000, 500001);
            });
            if (read < longest) longest = read;
            final clock = Stopwatch()..start();
            Uint8List.fromList(bytes);
            if (clock.elapsed < copy) copy = clock.elapsed;
          }
        });

        test('then they come.', () {
          expect(lines, [
            'sled 500000 runs down the hill at dusk',
            'sled 500001 runs down the hill at dusk',
          ]);
        });

        test(
          'then the server is never held for as long as one copy of the file takes, as none of its bytes go through it.',
          () {
            expect(longest, lessThan(copy));
          },
        );
      });
    },
  );

  group(
    'Given a file of five rows, its third 13 MB of accented words, the four others a few words each,',
    () {
      late MeasuredFile file;
      late BlobText rows;
      final long = 'Trenó na ladeira ' * 700000;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('blob-text-');
        addTearDown(() => folder.delete(recursive: true));
        final onDisk = File('${folder.path}/runs.csv');
        await onDisk.writeAsString(
          'first run,passed\nsecond run,passed\n$long\n'
          'fourth run,passed\nlast run,passed\n',
        );
        file = MeasuredFile(onDisk);
        rows = await BlobText.on(file);
      });

      group('when the two rows after the long one are asked for,', () {
        late List<String> asked;

        setUp(() async {
          asked = await rows.lines(4, 5);
        });

        test('then they come.', () {
          expect(asked, ['fourth run,passed', 'last run,passed']);
        });

        test('then none of the long one is read for them.', () {
          expect(file.reads, everyElement(lessThan(1000)));
        });
      });

      group('when the two rows before the long one are asked for,', () {
        late List<String> asked;

        setUp(() async {
          asked = await rows.lines(1, 2);
        });

        test('then they come.', () {
          expect(asked, ['first run,passed', 'second run,passed']);
        });

        test('then none of the long one is read for them.', () {
          expect(file.reads, everyElement(lessThan(1000)));
        });
      });

      group('when the long row is asked for,', () {
        late List<String> asked;
        late Duration longest;
        late Duration read;

        setUp(() async {
          final bytes = utf8.encode(long);
          // The shortest of three, as a busy PC can hold the loop too.
          longest = const Duration(minutes: 1);
          read = const Duration(minutes: 1);
          for (var time = 0; time < 3; time++) {
            final holds = await held(() async {
              asked = await rows.lines(3, 3);
            });
            if (holds < longest) longest = holds;
            final clock = Stopwatch()..start();
            utf8.decode(bytes);
            if (clock.elapsed < read) read = clock.elapsed;
          }
        });

        test('then it comes whole.', () {
          expect([for (final row in asked) row == long], [true]);
        });

        test(
          'then the server is held for less than reading its words takes, as they\'re read aside.',
          () {
            expect(longest, lessThan(read));
          },
        );
      });
    },
  );

  group(
    'Given a file whose first row is 12 MB long, its generator\'s header at its start,',
    () {
      late MeasuredFile file;
      late BlobText code;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('blob-text-');
        addTearDown(() => folder.delete(recursive: true));
        final onDisk = File('${folder.path}/sled.js');
        await onDisk.writeAsString('/* @generated */${'A' * 12000000}\nend\n');
        file = MeasuredFile(onDisk);
        code = await BlobText.on(file);
      });

      group('when its top is asked for,', () {
        late String top;

        setUp(() async {
          top = await code.top();
        });

        test('then the header is in it.', () {
          expect(GeneratedCode.headed(top), isTrue);
        });

        test('then the row isn\'t read whole for it.', () {
          expect(file.reads, everyElement(lessThan(1000000)));
        });
      });
    },
  );

  group(
    'Given a file of 100,000 lines on the disk, some 4 MB, deleted since it was read,',
    () {
      late BlobText file;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('blob-text-');
        final onDisk = File('${folder.path}/sleds.txt');
        await onDisk.writeAsString(sleds(100000));
        file = await BlobText.on(onDisk);
        await folder.delete(recursive: true);
      });

      test(
        'when lines 63 to 66 are asked for, '
        'then they are those four.',
        () async {
          expect(await file.lines(63, 66), [
            'sled 63 runs down the hill at dusk',
            'sled 64 runs down the hill at dusk',
            'sled 65 runs down the hill at dusk',
            'sled 66 runs down the hill at dusk',
          ]);
        },
      );

      test(
        'when lines 1 and 64 are asked for together with line 50,000, '
        'then each comes as its own.',
        () async {
          final asked = await Future.wait([
            file.lines(1, 1),
            file.lines(64, 64),
            file.lines(50000, 50000),
          ]);

          expect(asked, [
            ['sled 1 runs down the hill at dusk'],
            ['sled 64 runs down the hill at dusk'],
            ['sled 50000 runs down the hill at dusk'],
          ]);
        },
      );

      test(
        'when lines 99,999 to 100,005 are asked for, '
        'then they are its last two.',
        () async {
          expect(await file.lines(99999, 100005), [
            'sled 99999 runs down the hill at dusk',
            'sled 100000 runs down the hill at dusk',
          ]);
        },
      );

      test(
        'when lines past its end are asked for, '
        'then there are none.',
        () async {
          expect(await file.lines(100001, 100005), isEmpty);
        },
      );

      test(
        'when the whole of it is asked for, '
        'then it comes whole.',
        () async {
          expect(await file.text() == sleds(100000), isTrue);
        },
      );
    },
  );

  group(
    'Given a file on the disk of 20,000 accented lines and a last one with no newline, some 600 KB,',
    () {
      late BlobText file;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('blob-text-');
        addTearDown(() => folder.delete(recursive: true));
        final onDisk = File('${folder.path}/sleds.txt');
        await onDisk.writeAsString(
          '${'Trenó na ladeira, às seis\n' * 20000}Avó',
        );
        file = await BlobText.on(onDisk);
      });

      test(
        'when lines 20,000 to 20,002 are asked for, '
        'then they are its last two, each accent as it was.',
        () async {
          expect(await file.lines(20000, 20002), [
            'Trenó na ladeira, às seis',
            'Avó',
          ]);
        },
      );
    },
  );

  group(
    'Given a file of three lines, the second empty and the last with no newline,',
    () {
      late BlobText file;

      setUp(() {
        file = BlobText('sled\n\nbrake');
      });

      test(
        'when all its lines are asked for, '
        'then they are the three.',
        () async {
          expect(await file.lines(1, 3), ['sled', '', 'brake']);
        },
      );
    },
  );

  group('Given a file whose last line is empty, its newline alone,', () {
    late BlobText file;

    setUp(() {
      file = BlobText('sled\n\n');
    });

    test(
      'when its lines 1 to 5 are asked for, '
      'then they are the first and the empty one.',
      () async {
        expect(await file.lines(1, 5), ['sled', '']);
      },
    );
  });
}
