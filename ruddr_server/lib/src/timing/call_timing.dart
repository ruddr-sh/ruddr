import 'dart:async';

/// Where one call's time went (S155, S629): how long it waited for each
/// lock, by its name, waited for its turn to read a long transcript, read
/// and wrote files, waited for the database's one writer, and talked to the
/// database, each summed over the call. The
/// call's own work runs in its zone, so whatever it awaits counts for it;
/// work it hands on after its reply doesn't.
final class CallTiming {
  static const _key = #ruddr.callTiming;

  final _parts = <CallPart, Duration>{};
  final _locks = <String, Duration>{};

  /// The timing of the call running now; null outside one, as for the
  /// server's own work.
  static CallTiming? get current => Zone.current[_key] as CallTiming?;

  /// Runs [call] as this timing's: what it waits for counts here.
  R run<R>(R Function() call) => runZoned(call, zoneValues: {_key: this});

  /// The calls running now, each with how many of its waits are under way
  /// ([waiting]): one with none works.
  static final _running = <CallTiming, int>{};
  static Completer<void>? _moved;

  /// Done once no call works (S155): each call running now waits on
  /// something outside the server's work ([waiting]), as an approval
  /// waits for its agent's hook, or none runs. What the
  /// server does in its spare time, as warming its chats after a start,
  /// waits for it, so it never goes ahead of a call; one waiting for a
  /// service's lock works, however long it takes.
  static Future<void> get idle async {
    while (_running.values.contains(0)) {
      await (_moved ??= Completer<void>()).future;
    }
  }

  /// Counts this call among those running from now; [end] counts it out.
  void begin() {
    _running[this] = 0;
    _tellMoved();
  }

  /// Counts this call out, and tells [idle]'s waiters.
  void end() {
    if (_running.remove(this) != null) _tellMoved();
  }

  /// [wait], through which the call running now waits on something outside
  /// the server's work, as your note, its agent's hook or hc's answer, and
  /// works no more (S155; [idle]); outside a call, [wait] alone.
  static Future<T> waiting<T>(Future<T> Function() wait) async {
    final timing = current;
    if (timing == null || !_running.containsKey(timing)) return wait();
    _running[timing] = _running[timing]! + 1;
    _tellMoved();
    try {
      return await wait();
    } finally {
      if (_running[timing] case final waits?) {
        _running[timing] = waits - 1;
      }
    }
  }

  static void _tellMoved() {
    _moved?.complete();
    _moved = null;
  }

  /// What [part] took of this call so far.
  Duration of(CallPart part) => _parts[part] ?? Duration.zero;

  /// How long this call waited so far for each lock it waited for, by the
  /// lock's name ([Serial.name]).
  Map<String, Duration> get locks => Map.unmodifiable(_locks);

  /// How long it waited so far for the lock [name].
  Duration lock(String name) => _locks[name] ?? Duration.zero;

  /// Counts [took] for [part] in the call running now, if any.
  static void add(CallPart part, Duration took) => current?.count(part, took);

  /// Counts [took] for [part] in this call.
  void count(CallPart part, Duration took) => _parts[part] = of(part) + took;

  /// Counts [waited] for the lock [name] in the call running now, if any.
  static void addLock(String name, Duration waited) {
    final timing = current;
    if (timing == null) return;
    timing._locks[name] = timing.lock(name) + waited;
  }

  /// [work], its time counted for [part] in the call running now.
  static Future<T> timed<T>(CallPart part, Future<T> Function() work) async {
    if (current == null) return work();
    final watch = Stopwatch()..start();
    try {
      return await work();
    } finally {
      add(part, watch.elapsed);
    }
  }
}

/// What a call's time goes to, its waits for locks aside
/// ([CallTiming.locks]; S155).
enum CallPart {
  /// Waiting for its turn to read a long stretch of a transcript, behind
  /// the ones being read (L589; readApart).
  longRead('a long read\'s turn'),

  /// Reading and writing the data folder's files.
  files('files'),

  /// Waiting for the database's one writer, behind the writes before it
  /// (S629; TimedDatabase).
  writer('writer'),

  /// Its own statements in the database: its reads, and its writes from
  /// when they have the writer.
  database('database'),

  /// Finding whether a call in your voice carries a paired app's token
  /// (OwnerVoice.check; S269).
  voice('voice check');

  const CallPart(this.label);

  final String label;
}
