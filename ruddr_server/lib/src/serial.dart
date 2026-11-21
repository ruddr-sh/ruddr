import 'dart:async';

import 'timing/call_timing.dart';

/// Work one after another (S155): each piece [run] is given starts once
/// every piece given before it ended, a service's lock. How long a call
/// waits for it counts as its lock time ([CallTiming]).
final class Serial {
  Future<void> _last = Future.value();

  /// [work] once all given before it ended; its result, or its error. An
  /// error doesn't stop what comes after it.
  Future<T> run<T>(Future<T> Function() work) {
    final waiting = Stopwatch()..start();
    // Run in the zone it was given in: the waiting call's own.
    final done = _last.then((_) {
      CallTiming.add(CallPart.lock, waiting.elapsed);
      return work();
    });
    _last = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  }

  /// Done once every piece given so far ended.
  Future<void> get idle => _last;
}
