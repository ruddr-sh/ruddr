import 'dart:isolate';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../support/cut_reads.dart';

/// A long read of a transcript, gigabytes at times, never holds the server's
/// stop (S828): it's let go of where it stands. The stop is the process's own,
/// once, so this file holds no other read.
void main() {
  group(
    'Given two long reads of transcripts under way, which won\'t end by themselves, and a third that waits for its turn,',
    () {
      late List<Future<Object?>> reads;

      setUpAll(() {
        reads = [
          for (var read = 0; read < readsApart + 1; read++)
            readApart(_never).then<Object?>(
              (value) => value,
              onError: (Object error) => error,
            ),
        ];
      });

      group('when the server stops, and a fourth is asked for,', () {
        late List<Object?> ended;
        late Object? later;

        setUpAll(() async {
          endsReadsHere(stopReadsApart);
          ended = await Future.wait(reads);
          later = await readApart(() => 'read').then<Object?>(
            (value) => value,
            onError: (Object error) => error,
          );
        });

        test('then each of the three is let go, as no more is read.', () {
          expect(ended, everyElement(isA<ReadsOver>()));
        });

        test('then the fourth is refused alike.', () {
          expect(later, isA<ReadsOver>());
        });
      });
    },
  );
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
