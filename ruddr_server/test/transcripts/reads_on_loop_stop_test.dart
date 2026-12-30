import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../support/cut_reads.dart';
import '../support/scratch_files.dart';

/// A read of a transcript on the server's loop ends as it stops, however much
/// of it is left (S983). The stop is the process's own, once, so this file
/// holds no other read.
void main() {
  group(
    'Given a transcript of 40,000 lines read back from its end, and another read on from its start, each at its first line,',
    () {
      late StreamIterator<({int offset, String? text})> back;
      late StreamIterator<({int offset, String? text})> on;

      setUpAll(() async {
        final path = '${await newScratch('reads-on-loop')}/claude.jsonl';
        await File(path).writeAsString(
          [for (var line = 0; line < 40000; line++) '{"line":$line}\n'].join(),
        );
        final file = await File(path).open();
        final other = await File(path).open();
        addTearDown(file.close);
        addTearDown(other.close);
        back = StreamIterator(linesBefore(file, await file.length()));
        on = StreamIterator(linesFrom(other, 0));
        await back.moveNext();
        await on.moveNext();
      });

      group('when the server stops, and each is read on,', () {
        late Object? backEnded;
        late Object? onEnded;

        setUpAll(() async {
          endsReadsHere(stopReadsApart);
          backEnded = await _toItsEnd(back);
          onEnded = await _toItsEnd(on);
        });

        test('then the one read back ends midway, as no more is read.', () {
          expect(backEnded, isA<ReadsOver>());
        });

        test('then so does the one read on.', () {
          expect(onEnded, isA<ReadsOver>());
        });
      });
    },
  );
}

/// Reads [lines] on until they end: the error they ended with, or null where
/// they came to their end.
Future<Object?> _toItsEnd(StreamIterator<Object?> lines) async {
  try {
    while (await lines.moveNext()) {}
    return null;
  } on Object catch (error) {
    return error;
  }
}
