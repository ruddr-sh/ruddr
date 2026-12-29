import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart' show ZstdEncoder, ZstdEncoderConverter;
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:ruddr_server/src/transcripts/packed_transcript.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/fixtures.dart';
import 'support/packed.dart';

/// A transcript its agent packed away, read as it was before (S780; SPEC
/// §9.1), at the places its lines had. `support/packed_by_codex.jsonl.zst`
/// is a made-up session as Codex 0.180.0 itself packed it; the others are
/// packed as it does.
void main() {
  /// The path of a new transcript in a folder of its own, not written yet.
  Future<String> newPath() async =>
      '${(await scratchFolder()).path}/rollout-1.jsonl';

  /// The lines of the transcript at [path] with where each starts, read
  /// back from where they end, the oldest first.
  Future<List<(int, String?)>> readBack(String path) async {
    final raf = await transcriptAt(path).open();
    try {
      final to = await FileTail.wholeToOf(path) ?? 0;
      final read = await untilDone(
        linesBefore(raf, to).toList(),
        'its lines read back',
      );
      return [for (final line in read.reversed) (line.offset, line.text)];
    } finally {
      await raf.close();
    }
  }

  /// The same lines, read from its start as they come.
  Future<String> readOn(String path, {int from = 0}) async => utf8.decode([
    for (final piece in await untilDone(
      transcriptAt(path).openRead(from).toList(),
      'its lines read on',
    ))
      ...piece,
  ]);

  group('Given a session Codex packed away,', () {
    late String path;

    setUpAll(() async {
      path = await newPath();
      await File(
        'test/transcripts/support/packed_by_codex.jsonl.zst',
      ).copy('$path.zst');
    });

    test(
      'when its lines are read back, '
      'then its last says what its agent said last, and its first which session it is.',
      () async {
        final lines = await readBack(path);
        Object? payload(String? line) =>
            (jsonDecode(line!) as Map<String, Object?>)['payload'];

        expect(
          [
            lines.length,
            payload(lines.first.$2),
            payload(lines.last.$2),
          ],
          [
            241,
            containsPair('cwd', '/work/harbor'),
            containsPair(
              'message',
              startsWith('Berth 59 is 11 metres deep.'),
            ),
          ],
        );
      },
    );
  });

  group(
    'Given a transcript of the lines "one", "two" and "three", packed away at 17:00,',
    () {
      late String path;
      final at1700 = DateTime.utc(2026, 11, 20, 17);

      setUp(() async {
        path = await newPath();
        await writeLines(path, ['one', 'two', 'three']);
        await File(path).setLastModified(at1700);
        await packsAway(path);
      });

      test(
        'when it\'s looked for, '
        'then it\'s there, as long as it was, and written at 17:00.',
        () async {
          final stat = await transcriptAt(path).stat();

          expect(
            [
              await transcriptAt(path).exists(),
              stat.type,
              stat.size,
              stat.modified.toUtc(),
            ],
            [true, FileSystemEntityType.file, 14, at1700],
          );
        },
      );

      test(
        'when its lines are read, '
        'then each is where it was.',
        () async {
          expect(
            await readBack(path),
            [(0, 'one'), (4, 'two'), (8, 'three')],
          );
        },
      );

      test(
        'when it\'s read on from its second line, '
        'then its second and third come.',
        () async {
          expect(await readOn(path, from: 4), 'two\nthree\n');
        },
      );

      test(
        'when it\'s read, '
        'then its folder holds the packed file alone, as it was.',
        () async {
          final before = await File('$path.zst').readAsBytes();
          await readBack(path);
          await readOn(path);

          expect(
            [
              for (final file in File(path).parent.listSync().cast<File>())
                (file.path, base64.encode(file.readAsBytesSync())),
            ],
            [('$path.zst', base64.encode(before))],
          );
        },
      );

      test(
        'when it\'s open to be read, its agent writes it again, and its lines are read then, '
        'then each is read as it was.',
        () async {
          final raf = await transcriptAt(path).open();
          addTearDown(raf.close);
          writesAgain(path);

          expect(utf8.decode(await raf.read(14)), 'one\ntwo\nthree\n');
        },
      );

      test(
        'when it\'s open to be read with no wait, its agent writes it again, and its lines are read then, '
        'then each is read as it was.',
        () async {
          final raf = transcriptAt(path).openSync();
          addTearDown(raf.closeSync);
          writesAgain(path);

          expect(utf8.decode(raf.readSync(14)), 'one\ntwo\nthree\n');
        },
      );

      test(
        'when its agent writes it again and goes on with "four", '
        'then the file written is read, and the packed one no more.',
        () async {
          await readBack(path);
          writesAgain(path);
          await appendLines(path, ['four']);

          expect(await readOn(path), 'one\ntwo\nthree\nfour\n');
        },
      );
    },
  );

  group(
    'Given a transcript of 320,000 numbered lines, 35 MB of them, packed away,',
    () {
      const count = 320000;
      String lineAt(int number) =>
          '${'$number'.padLeft(7, '0')} ${'the tide turns at the harbor ' * 3}'
              .padRight(109, '.');
      late String path;

      setUpAll(() async {
        path = await newPath();
        final sink = File(path).openWrite();
        for (var number = 0; number < count; number++) {
          sink.write('${lineAt(number)}\n');
        }
        await sink.close();
        await packsAway(path);
      });

      /// The first of [lines] that isn't the one its number says, at its
      /// place; null for none.
      Object? wrong(Iterable<(int, String?)> lines) {
        for (final (index, (offset, text)) in lines.indexed) {
          if (offset != index * 110 || text != lineAt(index)) {
            return (index, offset, text);
          }
        }
        return null;
      }

      test(
        'when it\'s read back from its end to its start, '
        'then every line comes, at its place.',
        () async {
          final lines = await readBack(path);

          expect([lines.length, wrong(lines)], [count, null]);
        },
      );

      test(
        'when it\'s read back with no wait, a megabyte at a time, '
        'then every line comes, at its place.',
        () {
          final raf = transcriptAt(path).openSync();
          addTearDown(raf.closeSync);
          final all = Uint8List(raf.lengthSync());
          const size = 1024 * 1024;
          for (var end = all.length; end > 0; end -= size) {
            final from = end > size ? end - size : 0;
            raf
              ..setPositionSync(from)
              ..readIntoSync(all, from, end);
          }

          expect(
            wrong([
              for (var index = 0; index < count; index++)
                (
                  index * 110,
                  ascii.decode(
                    Uint8List.sublistView(all, index * 110, index * 110 + 109),
                  ),
                ),
            ]),
            null,
          );
        },
      );
    },
  );

  group(
    'Given a packed transcript of 40,000 numbered lines that breaks off at half its length,',
    () {
      late String path;
      late List<(String, int)> told;

      setUp(() async {
        path = await newPath();
        final lines = [
          for (var number = 0; number < 40000; number++)
            '$number ${base64.encode(utf8.encode('${number * 7919}'))}',
        ];
        final whole = ZstdEncoder().encodeBytes(
          utf8.encode(lines.map((line) => '$line\n').join()),
        );
        await packedAs(path, whole.sublist(0, whole.length ~/ 2));
        told = [];
        brokenTranscript = (path, read) => told.add((path, read));
        addTearDown(() => brokenTranscript = null);
      });

      test(
        'when it\'s read back twice, '
        'then each read gives its whole lines from its first up to the break, '
        'and it\'s told once that it breaks off there.',
        () async {
          final first = await readBack(path);
          final again = await readBack(path);
          final length = await transcriptAt(path).length();

          expect(
            [
              first.length,
              for (final (index, (_, text)) in first.indexed)
                if (text?.split(' ').first != '$index') index,
              '$again',
              ...told,
            ],
            [
              allOf(greaterThan(1000), lessThan(40000)),
              '$first',
              ('$path.zst', length),
            ],
          );
        },
      );
    },
  );

  test(
    'Given a file named as a packed transcript that is none, '
    'when it\'s read, '
    'then it holds nothing.',
    () async {
      final path = await newPath();
      await packedAs(path, utf8.encode('not packed at all, by anyone'));

      expect(
        [await transcriptAt(path).length(), await readBack(path)],
        [0, <(int, String?)>[]],
      );
    },
  );

  test(
    'Given a packed transcript that doesn\'t say how long it is, '
    'when it\'s read, '
    'then all of it comes.',
    () async {
      final path = await newPath();
      final packed = BytesBuilder();
      const ZstdEncoderConverter().startChunkedConversion(_Into(packed))
        ..add(utf8.encode('one\n'))
        ..add(utf8.encode('two\n'))
        ..close();
      await packedAs(path, packed.takeBytes());

      expect(
        [await transcriptAt(path).length(), await readOn(path)],
        [8, 'one\ntwo\n'],
      );
    },
  );

  group(
    'Given a tail that follows a transcript of one line,',
    () {
      late String path;
      late FileTail tail;
      late List<(int, String?)> lines;

      setUp(() async {
        path = await newPath();
        await writeLines(path, ['one']);
        lines = [];
        // Only its looks for a file that isn't there come soon.
        tail = FileTail(
          path,
          from: 4,
          existsPoll: const Duration(milliseconds: 20),
          safetyPoll: const Duration(hours: 1),
        );
        final told = tail.lines.listen(
          (read) => lines.addAll([
            for (final line in read) (line.offset, line.text),
          ]),
        );
        addTearDown(() async {
          await told.cancel();
          await tail.close();
        });
        await appendLines(path, ['two']);
        await until(() => lines.isNotEmpty, what: 'the line written');
      });

      test(
        'when its agent packs it away, writes it again and goes on with "three", '
        'then "three" is the one line that comes, at its place.',
        () async {
          await packsAway(path);
          // Read packed here too, so the tail had the time to.
          await readBack(path);
          writesAgain(path);
          await appendLines(path, ['three']);
          await until(() => lines.length > 1, what: 'what came since');

          expect(lines, [(4, 'two'), (8, 'three')]);
        },
      );
    },
  );

  test(
    'Given a transcript of two lines, packed away, '
    'when a tail follows it, and its agent writes it again and goes on with "three", '
    'then "three" is the one line that comes, at its place.',
    () async {
      final path = await newPath();
      await writeLines(path, ['one', 'two']);
      await packsAway(path);
      final lines = <(int, String?)>[];
      // Only its looks for a file that isn't there come soon.
      final tail = FileTail(
        path,
        existsPoll: const Duration(milliseconds: 20),
        safetyPoll: const Duration(hours: 1),
      );
      final told = tail.lines.listen(
        (read) => lines.addAll([
          for (final line in read) (line.offset, line.text),
        ]),
      );
      addTearDown(() async {
        await told.cancel();
        await tail.close();
      });
      await until(() => tail.offset == 8, what: 'its end found');
      writesAgain(path);
      await appendLines(path, ['three']);
      await until(() => lines.isNotEmpty, what: 'what came since');

      expect(lines, [(8, 'three')]);
    },
  );
}

/// What a sink takes, into [_bytes].
final class _Into implements Sink<List<int>> {
  _Into(this._bytes);

  final BytesBuilder _bytes;

  @override
  void add(List<int> bytes) => _bytes.add(bytes);

  @override
  void close() {}
}
