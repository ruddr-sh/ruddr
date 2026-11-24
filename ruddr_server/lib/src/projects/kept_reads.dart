import 'dart:async';

/// The reads of what the server keeps for a project, each by its key (S171,
/// S173): one under way and one waiting behind it at most. A read asked
/// while one is under way waits for it, then reads once for all who asked
/// meanwhile, so that each sees what moved before it asked, none reads
/// twice, and the reads of one key end in the order they began.
final class KeptReads<K, T> {
  KeptReads(this._read);

  final Future<T> Function(K key) _read;

  /// Each key's read under way, and the one waiting after it, at most.
  final _running = <K, Future<void>>{};
  final _waiting = <K, Future<T>>{};

  /// [key]'s read after the one under way, one for all that ask meanwhile.
  Future<T> next(K key) {
    if (_waiting[key] case final waiting?) return waiting;
    late final Future<T> next;
    next = (_running[key] ?? Future<void>.value()).then((_) {
      if (identical(_waiting[key], next)) _waiting.remove(key);
      final running = _read(key);
      final done = _running[key] = running.then<void>(
        (_) {},
        onError: (Object _) {},
      );
      unawaited(
        done.whenComplete(() {
          if (identical(_running[key], done)) _running.remove(key);
        }),
      );
      return running;
    });
    return _waiting[key] = next;
  }

  /// Once every read under way now ended.
  Future<void> get ended => Future.wait(_running.values);
}
