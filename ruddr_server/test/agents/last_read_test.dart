import 'dart:async';

import 'package:ruddr_server/src/agents/last_read.dart';
import 'package:test/test.dart';

/// A value as last read, for a read too slow to wait on (S123, S126), as
/// Orca's worktrees and New project's folders are: asked, it answers at
/// once with what's kept, and starts a read in the background when none
/// ended within a minute, or at every ask for a value kept for no time;
/// kept, it waits for the first read; an edit changes what's kept and what
/// the read that runs answers. The reads are the test's to answer, and the
/// clock its own.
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

    test(
      'when the value is kept and that read then answers "radar", '
      'then it answers "radar", that read\'s, with no other read started.',
      () async {
        final kept = last.kept();
        reads.complete(0, 'radar');

        expect((await kept, reads.started), ('radar', 1));
      },
    );

    test(
      'when the value is kept and that read then fails, '
      'then it fails with that read\'s error.',
      () async {
        final kept = last.kept();
        reads.fail(0, StateError('orca is gone'));

        await expectLater(kept, throwsA(isA<StateError>()));
      },
    );
  });

  group('Given no read ever,', () {
    test(
      'when the value is kept, '
      'then it starts a read and waits on it, unanswered.',
      () async {
        var answered = false;
        last.kept().then((_) => answered = true).ignore();
        await pumpEventQueue();

        expect((answered, reads.started), (false, 1));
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

    test(
      'when the value is kept, '
      'then it is "radar", with no read started.',
      () async {
        expect((await last.kept(), reads.started), ('radar', 1));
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

  group(
    'Given a value kept for no time, whose first read answered "radar" this instant,',
    () {
      late LastRead<String> fresh;

      setUp(() async {
        fresh = LastRead(
          reads.read,
          initial: 'none',
          maxAge: Duration.zero,
          clock: () => clock,
        );
        await reads.answer(fresh, 'radar');
      });

      test(
        'when the value is asked, '
        'then it is "radar", at once.',
        () {
          expect(fresh.now, 'radar');
        },
      );

      test(
        'when the value is asked, '
        'then a read starts.',
        () {
          fresh.now;

          expect(reads.started, 2);
        },
      );

      test(
        'when the value is asked twice, '
        'then one read starts, the second ask joining the first\'s.',
        () {
          fresh.now;
          fresh.now;

          expect(reads.started, 2);
        },
      );
    },
  );

  group('Given a first read that answered "radar,sonar",', () {
    setUp(() async {
      await reads.answer(last, 'radar,sonar');
    });

    test(
      'when "sonar" is edited out, '
      'then the value is "radar", at once.',
      () {
        last.edit(_withoutSonar);

        expect(last.now, 'radar');
      },
    );
  });

  group(
    'Given a first read that answered "radar,sonar", and a second read running,',
    () {
      setUp(() async {
        await reads.answer(last, 'radar,sonar');
        last.read().ignore();
      });

      test(
        'when "sonar" is edited out and that read then answers "radar,sonar,lidar", '
        'then the value is "radar,lidar".',
        () async {
          last.edit(_withoutSonar);
          await reads.answer(last, 'radar,sonar,lidar');

          expect(last.now, 'radar,lidar');
        },
      );

      test(
        'when "sonar" is edited out, that read then answers "radar,sonar,lidar", and a third read "radar,sonar", '
        'then the value is "radar,sonar", the third read\'s as it answered.',
        () async {
          last.edit(_withoutSonar);
          await reads.answer(last, 'radar,sonar,lidar');
          await reads.answer(last, 'radar,sonar');

          expect(last.now, 'radar,sonar');
        },
      );
    },
  );
}

/// [value], a list of names, without "sonar".
String _withoutSonar(String value) =>
    value.split(',').where((name) => name != 'sonar').join(',');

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

  void fail(int read, Object error) => _reads[read].completeError(error);

  /// Starts a read of [last], or joins the one that runs, answers [value]
  /// to the latest, and waits for its end.
  Future<void> answer(LastRead<String> last, String? value) async {
    final reading = last.read();
    complete(started - 1, value);
    await reading;
  }
}
