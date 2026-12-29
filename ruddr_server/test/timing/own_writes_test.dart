import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:ruddr_server/src/timing/call_timing.dart';
import 'package:ruddr_server/src/timing/own_writes.dart';
import 'package:ruddr_server/src/timing/timed_database.dart';
import 'package:test/test.dart';

/// What the server writes for itself, as the transcripts' scans, stands
/// behind every other write (S811): SQLite takes one at a time, so what you
/// do waits for one of them at most, and a busy hour never puts one off past
/// its time.
void main() {
  const after = Duration(seconds: 2);
  const within = Duration(seconds: 10);

  /// Runs [during] on a clock it moves, with a new database's writer and the
  /// server's own writes behind it.
  void writing(
    void Function(FakeAsync clock, _Writer writer, OwnWrites own) during,
  ) => fakeAsync((clock) {
    final writer = _Writer();
    during(clock, writer, OwnWrites(writer.turns));
  });

  /// One of [own]'s, whose write takes [writer] by [name] for [takes].
  OwnWrite scans(
    OwnWrites own,
    _Writer writer, {
    String name = 'scans',
    Duration takes = const Duration(milliseconds: 5),
  }) => OwnWrite(
    own,
    () => writer.write(name, takes: takes),
    after: after,
    within: within,
  );

  test(
    'Given ten scans\' writes of 50 ms owed, and the writer held until they waited for more, '
    'when it\'s let go, and you send a message 10 ms into the first of the ten, '
    'then your message is written second, ahead of the other nine.',
    () => writing((clock, writer, own) {
      final units = Completer<void>();
      unawaited(writer.write('units', until: units.future));
      for (var n = 1; n <= 10; n++) {
        scans(
          own,
          writer,
          name: 'scan $n',
          takes: const Duration(milliseconds: 50),
        ).owe();
      }
      clock.elapse(after);

      units.complete();
      clock.elapse(const Duration(milliseconds: 10));
      unawaited(writer.write('chats.send'));
      clock.elapse(within);

      expect(writer.wrote, [
        'units',
        'scan 1',
        'chats.send',
        for (var n = 2; n <= 10; n++) 'scan $n',
      ]);
    }),
  );

  test(
    'Given a scan owed that waited for more, the writer held, and a message of yours waiting for it, '
    'when it\'s let go, '
    'then your message is written before the scan.',
    () => writing((clock, writer, own) {
      final units = Completer<void>();
      unawaited(writer.write('units', until: units.future));
      scans(own, writer).owe();
      clock.elapse(after);
      unawaited(writer.write('chats.send'));

      units.complete();
      clock.elapse(const Duration(seconds: 1));

      expect(writer.wrote, ['units', 'chats.send', 'scans']);
    }),
  );

  test(
    'Given an hour in which each message of yours is sent before the one ahead of it is written, '
    'when a scan is owed every second, '
    'then each asks for the writer as its time is up.',
    () => writing((clock, writer, own) {
      const takes = Duration(milliseconds: 360);
      unawaited(writer.write('units', takes: const Duration(seconds: 1)));
      final sends = Timer.periodic(
        takes,
        (_) => unawaited(writer.write('chats.send', takes: takes)),
      );
      Duration? owedAt;
      final waited = <Duration>[];
      final scan = OwnWrite(
        own,
        () {
          waited.add(clock.elapsed - owedAt!);
          owedAt = null;
          return writer.write('scans');
        },
        after: after,
        within: within,
      );

      final changes = Timer.periodic(const Duration(seconds: 1), (_) {
        owedAt ??= clock.elapsed;
        scan.owe();
      });
      clock.elapse(const Duration(hours: 1));
      sends.cancel();
      changes.cancel();

      expect(waited.toSet(), {within});
    }),
  );

  test(
    'Given a scan owed, the agents\' log a second after it, and the writer held past both their times, '
    'when you send a message after that, and the writer is let go, '
    'then both are written before it, neither having waited for the other.',
    () => writing((clock, writer, own) {
      final units = Completer<void>();
      unawaited(writer.write('units', until: units.future));
      scans(own, writer).owe();
      clock.elapse(const Duration(seconds: 1));
      scans(own, writer, name: 'log').owe();
      clock.elapse(within);

      unawaited(writer.write('chats.send'));
      units.complete();
      clock.elapse(const Duration(seconds: 1));

      expect(writer.wrote, ['units', 'scans', 'log', 'chats.send']);
    }),
  );

  test(
    'Given a scan owed three times before it waited for more, nobody writing, '
    'when that time is up, '
    'then it\'s written once.',
    () => writing((clock, writer, own) {
      scans(own, writer)
        ..owe()
        ..owe()
        ..owe();

      clock.elapse(within * 2);

      expect(writer.wrote, ['scans']);
    }),
  );

  test(
    'Given a scan being written, '
    'when it moves again meanwhile, '
    'then it\'s written again after it.',
    () => writing((clock, writer, own) {
      final scan = scans(own, writer, takes: const Duration(seconds: 1))..owe();
      clock.elapse(after);

      scan.owe();
      clock.elapse(within);

      expect(writer.wrote, ['scans', 'scans']);
    }),
  );

  test(
    'Given a scan just owed, the writer held by another\'s write, '
    'when the server stops, '
    'then it\'s written as that write ends, waiting for no more.',
    () => writing((clock, writer, own) {
      final units = Completer<void>();
      unawaited(writer.write('units', until: units.future));
      final scan = scans(own, writer)..owe();
      var stopped = false;

      unawaited(scan.now().then((_) => stopped = true));
      units.complete();
      clock.elapse(const Duration(milliseconds: 100));

      expect([...writer.wrote, stopped], ['units', 'scans', true]);
    }),
  );

  test(
    'Given nobody writing, '
    'when a call\'s change owes a scan, and the call still runs as it\'s written, '
    'then the scan\'s write isn\'t the call\'s.',
    () => writing((clock, writer, own) {
      final names = <String?>[];
      final scan = OwnWrite(
        own,
        () async => names.add(CallTiming.running),
        after: after,
        within: within,
      );
      final call = CallTiming('chats.send')..begin();

      call.run(scan.owe);
      clock.elapse(after);
      call.end();

      expect(names, [null]);
    }),
  );
}

/// The database's one writer, which takes one write at a time in the order
/// they're asked for (mechanics only).
final class _Writer {
  final turns = WriterTurns();

  /// Who wrote, in the order each had the writer.
  final wrote = <String>[];

  var _last = Future<void>.value();

  /// Writes as [name], for as long as it [takes], or [until] that's done.
  Future<void> write(
    String name, {
    Duration takes = const Duration(milliseconds: 5),
    Future<void>? until,
  }) => turns.run(null, (has) {
    final before = _last;
    return _last = () async {
      await before;
      has();
      wrote.add(name);
      await (until ?? _over(takes));
    }();
  }, by: name);

  /// Done once the test's clock moved [takes] on.
  static Future<void> _over(Duration takes) {
    final over = Completer<void>();
    Timer(takes, over.complete);
    return over.future;
  }
}
