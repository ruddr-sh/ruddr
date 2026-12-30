import 'dart:isolate';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';
import 'package:test/test.dart';

import '../support/cut_reads.dart';

/// A long read given its turn just as the server stops makes none (S828). The
/// stop is the process's own, once, so this file holds no other read.
void main() {
  group(
    'Given two long reads of transcripts under way, one that ends and one that won\'t by itself, and a third that waits for its turn,',
    () {
      late Future<String> ending;
      late Future<Object?> waiting;

      setUpAll(() {
        ending = readApart(() => 'read');
        readApart(_never).ignore();
        waiting = readApart(_never).then<Object?>(
          (value) => value,
          onError: (Object error) => error,
        );
      });

      test(
        'when the server stops as the first ends, which gives the third its turn, '
        'then the third is let go, as no more is read.',
        () async {
          await ending;
          endsReadsHere(stopReadsApart);
          final answer = await waiting;

          expect(answer, isA<ReadsOver>());
        },
      );
    },
  );
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
