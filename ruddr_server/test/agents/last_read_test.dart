import 'dart:async';

import 'package:ruddr_server/src/agents/last_read.dart';
import 'package:test/test.dart';

/// A value as last read, for a read too slow to wait on (S123), as Orca's
/// worktrees are: asked, it answers at once with what's kept, and starts a
/// read in the background when none ended within a minute. The reads are
/// the test's to answer, and the clock its own.
void main() {
  late _Reads reads;
  late DateTime clock;
  late LastRead<String> last;

  setUp(() {
    reads = _Reads();
    clock = DateTime.utc(2026, 11, 19, 12);
    last = LastRead(
      reads.read,
      initial: 'none',
      maxAge: const Duration(minutes: 1),
      clock: () => clock,
    );
  });

  group('Given a first read still running,', () {
    setUp(() {
      last.read().ignore();
    });

    test(
      'when the value is asked twice, '
      'then it is the initial one both times, at once.',
      () {
        expect([last.now, last.now], ['none', 'none']);
      },
    );

    test(
      'when the value is asked, '
      'then no other read starts.',
      () {
        last.now;

        expect(reads.started, 1);
      },
    );
  });

  group('Given a first read that answered "radar" a minute ago,', () {
    setUp(() async {
      await reads.answer(last, 'radar');
      clock = clock.add(const Duration(minutes: 1));
    });

    test(
      'when the value is asked, '
      'then it is "radar".',
      () {
        expect(last.now, 'radar');
      },
    );

    test(
      'when the value is asked, '
      'then no read starts.',
      () {
        last.now;

        expect(reads.started, 1);
      },
    );
  });

  group(
    'Given a first read that answered "radar" a minute and a second ago,',
    () {
      setUp(() async {
        await reads.answer(last, 'radar');
        clock = clock.add(const Duration(minutes: 1, seconds: 1));
      });

      test(
        'when the value is asked, '
        'then it is still "radar", at once.',
        () {
          expect(last.now, 'radar');
        },
      );

      test(
        'when the value is asked, '
        'then a read starts.',
        () {
          last.now;

          expect(reads.started, 2);
        },
      );

      test(
        'when the value is asked and the read it started answers "sonar", '
        'then the value is "sonar".',
        () async {
          last.now;
          final joined = last.read();
          reads.complete(1, 'sonar');
          await joined;

          expect(last.now, 'sonar');
        },
      );
    },
  );

  group(
    'Given a first read that answered "radar", and a second that answered null a minute and a second after it,',
    () {
      setUp(() async {
        await reads.answer(last, 'radar');
        clock = clock.add(const Duration(minutes: 1, seconds: 1));
        await reads.answer(last, null);
      });

      test(
        'when the value is asked, '
        'then it is still "radar".',
        () {
          expect(last.now, 'radar');
        },
      );

      test(
        'when the value is asked a minute after the second, '
        'then no read starts.',
        () {
          clock = clock.add(const Duration(minutes: 1));

          last.now;

          expect(reads.started, 2);
        },
      );
    },
  );
}

/// The reads a [LastRead] started, each answered when the test says.
final class _Reads {
  final _reads = <Completer<String?>>[];

  int get started => _reads.length;

  Future<String?> read() {
    final read = Completer<String?>();
    _reads.add(read);
    return read.future;
  }

  void complete(int read, String? value) => _reads[read].complete(value);

  /// Starts a read of [last], or joins the one that runs, answers [value]
  /// to the latest, and waits for its end.
  Future<void> answer(LastRead<String> last, String? value) async {
    final reading = last.read();
    complete(started - 1, value);
    await reading;
  }
}
