import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'machine/libc.dart' show exitNow;

/// Ends the process [endsWithin] of the moment it's asked to, whatever the
/// server does by then (S983). The stop has that bound of its own, but on the
/// server's loop, which one long piece of work can hold, and a held loop
/// neither hears the signal nor looks at its clock. So an isolate of its own
/// hears it too, with nothing else to do.
///
/// It ends the process as the stop's own bound does: nothing waited for, its
/// log neither.
final class EndsInTime {
  EndsInTime._(this._asks);

  final SendPort _asks;

  /// How long the process has from being asked to end.
  static const endsWithin = Duration(seconds: 9);

  /// Starts it: from its return on, a SIGTERM or a Ctrl-C has the process gone
  /// in time.
  static Future<EndsInTime> start() async {
    final ready = ReceivePort();
    try {
      await Isolate.spawn(_waits, ready.sendPort, debugName: 'ends in time');
      return EndsInTime._(await ready.first as SendPort);
    } finally {
      ready.close();
    }
  }

  /// The process ends by itself, with [code], as for the restart it asks its
  /// service for: it's gone in time too, [within] from now. Asked again, as by
  /// its service meanwhile, it's gone by the earlier of the two.
  void ends(int code, {Duration within = endsWithin}) =>
      _asks.send((code, within));

  static void _waits(SendPort ready) {
    final clock = Stopwatch()..start();
    Duration? due;
    Timer? end;
    void ends(int code, {Duration within = endsWithin}) {
      final by = clock.elapsed + within;
      if (due case final due? when due <= by) return;
      due = by;
      end?.cancel();
      end = Timer(within, () => exitNow(code));
    }

    final asks = ReceivePort()
      ..listen((asked) {
        final (code, within) = asked as (int, Duration);
        ends(code, within: within);
      });
    // Windows has no SIGTERM to hear, and ends a process at once.
    if (!Platform.isWindows) {
      ProcessSignal.sigterm.watch().listen((_) => ends(0));
    }
    ProcessSignal.sigint.watch().listen(
      (signal) => ends(128 + signal.signalNumber),
    );
    ready.send(asks.sendPort);
  }
}
