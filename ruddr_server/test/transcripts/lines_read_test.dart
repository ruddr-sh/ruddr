import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/lines_read.dart';
import 'package:test/test.dart';

import 'support/counted_reads.dart';
import 'support/fixtures.dart' show appendLines, scratchFolder, writeLines;

/// What the lines of a file the server writes itself told so far (S868): read
/// on from where it was read, each line told once and in order, and whole again
/// only once the file was written anew.
void main() {
  late String path;

  setUp(() async {
    path = '${(await scratchFolder()).path}/tides.log';
  });

  group(
    'Given a file of 300 lines, "tide 1" to "tide 300", read once,',
    () {
      final tides = [for (var tide = 1; tide <= 300; tide++) 'tide $tide'];
      late LinesRead<_Tides> lines;
      late int held;

      setUp(() async {
        await writeLines(path, tides);
        lines = LinesRead(path, fresh: _Tides.new);
        await lines.now();
        held = await File(path).length();
      });

      group('when "slack" is added, and it\'s read again,', () {
        late CountedReads reads;
        late List<String> told;

        setUp(() async {
          await appendLines(path, ['slack']);
          reads = CountedReads();
          told = (await reads.run(lines.now)).told;
        });

        test('then it told each line once, in order, "slack" last.', () {
          expect(told, [...tides, 'slack']);
        });

        test('then less of it was read than it held before.', () {
          expect(reads.bytes, lessThan(held));
        });
      });

      test(
        'when half of "slack" is written, and it\'s read again, '
        'then it told what it had.',
        () async {
          await File(path).writeAsString('sla', mode: FileMode.append);

          final again = await lines.now();

          expect(again.told, tides);
        },
      );

      test(
        'when half of "slack" is written and read, then the rest of it, and it\'s read again, '
        'then it told each line once, "slack" last.',
        () async {
          await File(path).writeAsString('sla', mode: FileMode.append);
          await lines.now();
          await File(path).writeAsString('ck\n', mode: FileMode.append);

          final again = await lines.now();

          expect(again.told, [...tides, 'slack']);
        },
      );

      test(
        'when it\'s written anew, "dawn" alone, and it\'s read again, '
        'then it told "dawn" alone.',
        () async {
          await writeLines(path, ['dawn']);

          final again = await lines.now();

          expect(again.told, ['dawn']);
        },
      );

      test(
        'when it goes, and it\'s read again, '
        'then it told nothing.',
        () async {
          await File(path).delete();

          final again = await lines.now();

          expect(again.told, isEmpty);
        },
      );
    },
  );

  group(
    'Given a file of one line, "dawn", read once, and 200,000 lines added to it since, "tide 1" to "tide 200000", so many that they\'re read aside,',
    () {
      final tides = [for (var tide = 1; tide <= 200000; tide++) 'tide $tide'];

      /// The file as it's read through [aside], read before those were added
      /// (mechanics only).
      Future<LinesRead<_Tides>> readBefore(ReadAside aside) async {
        await writeLines(path, ['dawn']);
        final lines = LinesRead(path, fresh: _Tides.new, aside: aside);
        await lines.now();
        await appendLines(path, tides);
        return lines;
      }

      test(
        'when it\'s read again, by another isolate than the server\'s, '
        'then it told each line once, in order.',
        () async {
          final aside = ReadsAside(log: printOnFailure);
          addTearDown(aside.close);
          final lines = await readBefore(aside.run);

          final again = await lines.now();

          expect(again.told, ['dawn', ...tides]);
        },
      );

      group(
        'when that read is refused once it took its lines, as the server stops, and it\'s read again,',
        () {
          late List<String> told;

          setUp(() async {
            var refused = false;
            Future<R> refusedOnce<R>(FutureOr<R> Function() read) async {
              final told = await read();
              if (refused) return told;
              refused = true;
              throw ReadsOver();
            }

            final lines = await readBefore(refusedOnce);
            try {
              await lines.now();
              fail('its read wasn\'t refused');
            } on ReadsOver {
              told = (await lines.now()).told;
            }
          });

          test('then it told each line once, in order.', () {
            expect(told, ['dawn', ...tides]);
          });
        },
      );
    },
  );
}

/// The lines a file told, in order.
final class _Tides implements LinesTold {
  final told = <String>[];

  @override
  void take(String line) => told.add(line);
}
