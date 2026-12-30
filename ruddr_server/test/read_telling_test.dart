import 'dart:async';
import 'dart:isolate';

import 'package:ruddr_server/src/reads_aside.dart';
import 'package:test/test.dart';

import 'hc/support/waits.dart';

/// A long read tells what it finds as it goes, from an isolate of its own,
/// until its end or until it's stopped (L721): a Find's, and a look's through
/// kept words, are both made so.
void main() {
  test(
    'Given a read that tells "bow" and "stern" and ends, '
    'when it is made, '
    'then both are told, in that order, and then that it ended.',
    () async {
      final said = <String>[];
      final over = Completer<void>();

      readTelling<List<String>, String>(
        _tellsEach,
        const ['bow', 'stern'],
        name: 'parts',
        told: said.add,
        over: (failed) {
          said.add('ended: $failed');
          over.complete();
        },
      );
      await untilDone(over.future, 'its end');

      expect(said, ['bow', 'stern', 'ended: null']);
    },
  );

  test(
    'Given a read that tells "bow" and then throws a FormatException about it, '
    'when it is made, '
    'then its end names that kind of error, and none of its words.',
    () async {
      final over = Completer<String?>();

      readTelling<String, String>(
        _tellsThenThrows,
        'bow',
        name: 'parts',
        told: (_) {},
        over: over.complete,
      );
      final failed = await untilDone(over.future, 'its end');

      expect(failed, 'FormatException');
    },
  );

  test(
    'Given a read that tells again and again until it is stopped, '
    'when it is stopped once it told something, '
    'then it ends by itself, and nothing more is told.',
    () async {
      final ended = ReceivePort();
      addTearDown(ended.close);
      final first = Completer<void>();
      var stopped = false;
      var toldAfter = 0;
      final stop = readTelling<SendPort, String>(
        _tellsUntilStopped,
        ended.sendPort,
        name: 'parts',
        told: (_) {
          if (stopped) toldAfter++;
          if (!first.isCompleted) first.complete();
        },
        over: (_) => toldAfter++,
      );
      await untilDone(first.future, 'the first it tells');

      stop();
      stopped = true;
      final said = await untilDone(ended.first, 'its own end');

      expect((said, toldAfter), ('ended', 0));
    },
  );

  test(
    'Given a read that tells again and again until it is stopped, '
    'when it is stopped at once, before what reads it is up, '
    'then it ends by itself all the same, and nothing is told.',
    () async {
      final ended = ReceivePort();
      addTearDown(ended.close);
      var told = 0;

      readTelling<SendPort, String>(
        _tellsUntilStopped,
        ended.sendPort,
        name: 'parts',
        told: (_) => told++,
        over: (_) => told++,
      )();
      final said = await untilDone(ended.first, 'its own end');

      expect((said, told), ('ended', 0));
    },
  );
}

void _tellsEach(List<String> parts, ReadTold<String> to) =>
    parts.forEach(to.tell);

void _tellsThenThrows(String part, ReadTold<String> to) {
  to.tell(part);
  throw FormatException('no such part: $part');
}

/// Tells until it's stopped, then says to [ended] that it ends.
Future<void> _tellsUntilStopped(SendPort ended, ReadTold<String> to) async {
  while (!to.stopped()) {
    to.tell('bow');
    // What stops it comes between two waits.
    await Future<void>.delayed(Duration.zero);
  }
  ended.send('ended');
}
