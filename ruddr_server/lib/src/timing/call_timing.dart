import 'dart:async';

/// Where one call's time went (S155, S629): how long it waited for each
/// lock, by its name, waited for its turn to read a long transcript, read
/// and wrote files, waited for the database's one writer, and talked to the
/// database, each summed over the call. The
/// call's own work runs in its zone, so whatever it awaits counts for it;
/// work it hands on after its reply doesn't.
final class CallTiming {
  CallTiming([this.call]);

  /// The call's name, as `decisions.answer`, when it's told.
  final String? call;

  static const _key = #ruddr.callTiming;

  final _parts = <CallPart, Duration>{};
  final _locks = <String, Duration>{};
  final _holds = <String, WriterHold>{};

  /// The timing of the call running now; null outside one, as for the
  /// server's own work.
  static CallTiming? get current => Zone.current[_key] as CallTiming?;

  /// Runs [call] as this timing's: what it waits for counts here.
  R run<R>(R Function() call) => runZoned(call, zoneValues: {_key: this});

  /// The calls running now, each with how many of its waits are under way
  /// ([waiting]): one with none works.
  static final _running = <CallTiming, int>{};
  static Completer<void>? _moved;

  /// The name of the call running now (L598): null outside one, and once it
  /// replied, as what it handed on is the server's own work.
  static String? get running => switch (current) {
    final timing? when _running.containsKey(timing) => timing.call,
    _ => null,
  };

  /// The calls running now by their names, each once: what a stop says it
  /// no longer waits for (S983).
  static Set<String> get underWay => {
    for (final timing in _running.keys) ?timing.call,
  };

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

  /// Who held the database's writer in this call's long waits for it so far,
  /// by name (L598; WriterTurns).
  Map<String, WriterHold> get holds => Map.unmodifiable(_holds);

  /// Counts [holds], a long wait's for the writer.
  void countHolds(Map<String, WriterHold> holds) {
    for (final MapEntry(key: name, value: hold) in holds.entries) {
      _holds[name] = (_holds[name] ?? WriterHold.none) + hold;
    }
  }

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

/// How long a call waited behind one name's writes (L598): what they [held]
/// the database's writer of its waits, and how long the event loop was held
/// in that time ([loop]).
final class WriterHold {
  const WriterHold(this.held, {this.loop = Duration.zero});

  final Duration held;
  final Duration loop;

  static const none = WriterHold(Duration.zero);

  WriterHold operator +(WriterHold other) =>
      WriterHold(held + other.held, loop: loop + other.loop);
}

/// What a call's time goes to, its waits for locks aside
/// ([CallTiming.locks]; S155).
enum CallPart {
  /// Waiting for the update that put the server in to be done, as it writes
  /// (S871; holdWrites).
  update('the update'),

  /// Waiting for the server's start to have read the chats, as it writes
  /// (S901; chatsRead).
  start('the start'),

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
