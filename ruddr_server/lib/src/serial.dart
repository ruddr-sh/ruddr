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

/// Work one after another for each key (S194), as [Serial] is for all of
/// it: each piece [run] is given for a key starts once every piece given
/// before it for that key ended, and pieces for other keys run beside it.
/// A key with none given or under way holds nothing.
final class KeyedSerial<K> {
  final _last = <K, Future<void>>{};

  /// [work] once all given before it for [key] ended; its result, or its
  /// error. An error doesn't stop what comes after it.
  Future<T> run<T>(K key, Future<T> Function() work) {
    final before = _last[key] ?? Future<void>.value();
    // Run in the zone it was given in: the waiting call's own.
    final done = before.then((_) => work());
    final last = _last[key] = done.then<void>((_) {}, onError: (Object _) {});
    unawaited(
      last.whenComplete(() {
        if (identical(_last[key], last)) _last.remove(key);
      }),
    );
    return done;
  }

  /// Done once every piece given so far for [key] ended.
  Future<void> idleOf(K key) => _last[key] ?? Future<void>.value();

  /// Done once every piece given so far, for any key, ended.
  Future<void> get idle => Future.wait(_last.values.toList());

  /// Whether no piece is given or under way, for any key.
  bool get isIdle => _last.isEmpty;

  /// Whether no piece is given or under way for [key].
  bool isIdleOf(K key) => !_last.containsKey(key);
}
