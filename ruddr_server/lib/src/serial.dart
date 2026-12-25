import 'dart:async';

import 'timing/call_timing.dart';

/// Work one after another (S155): each piece [run] is given starts once
/// every piece given before it ended, a service's lock. How long a call
/// waits for it counts as its wait for the lock [name] (S629;
/// [CallTiming.locks]).
final class Serial {
  Serial(this.name);

  /// What it's called where a call's record says how long it waited for it,
  /// as `units`.
  final String name;

  Future<void> _last = Future.value();

  /// [work] once all given before it ended; its result, or its error. An
  /// error doesn't stop what comes after it.
  Future<T> run<T>(Future<T> Function() work) {
    final waiting = Stopwatch()..start();
    // Run in the zone it was given in: the waiting call's own.
    final done = _last.then((_) {
      CallTiming.addLock(name, waiting.elapsed);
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
/// A key with none given or under way holds nothing. A call's wait counts
/// for the lock [name], whichever key it waits for: a record names no file
/// and no chat.
final class KeyedSerial<K> {
  KeyedSerial(this.name);

  /// What it's called where a call's record says how long it waited for it,
  /// as `file saves`.
  final String name;

  final _last = <K, Future<void>>{};

  /// [work] once all given before it for [key] ended; its result, or its
  /// error. An error doesn't stop what comes after it.
  Future<T> run<T>(K key, Future<T> Function() work) {
    final waiting = Stopwatch()..start();
    final before = _last[key] ?? Future<void>.value();
    // Run in the zone it was given in: the waiting call's own.
    final done = before.then((_) {
      CallTiming.addLock(name, waiting.elapsed);
      return work();
    });
    final last = _last[key] = done.then<void>((_) {}, onError: (Object _) {});
    unawaited(
      last.whenComplete(() {
        if (identical(_last[key], last)) _last.remove(key);
      }),
    );
    return done;
  }

  /// The keys with a piece given or under way.
  Iterable<K> get keys => _last.keys;

  /// Done once every piece given so far for [key] ended.
  Future<void> idleOf(K key) => _last[key] ?? Future<void>.value();

  /// Done once every piece given so far, for any key, ended.
  Future<void> get idle => Future.wait(_last.values.toList());

  /// Whether no piece is given or under way, for any key.
  bool get isIdle => _last.isEmpty;

  /// Whether no piece is given or under way for [key].
  bool isIdleOf(K key) => !_last.containsKey(key);
}
