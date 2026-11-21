import 'dart:async';

/// Where one call's time went (S155): how long it waited for a service's
/// lock, read and wrote files, and talked to the database, each summed
/// over the call. The call's own work runs in its zone, so whatever it
/// awaits counts for it; work it hands on after its reply doesn't.
final class CallTiming {
  static const _key = #ruddr.callTiming;

  final _parts = <CallPart, Duration>{};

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
  /// something outside the server's work ([waiting]), as an agent's
  /// `ruddr decision watch` waits for your note, or none runs. What the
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

  /// Counts [took] for [part] in the call running now, if any.
  static void add(CallPart part, Duration took) {
    final timing = current;
    if (timing == null) return;
    timing._parts[part] = timing.of(part) + took;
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

  /// Where a call that took [took] spent it, as its session's log says:
  /// `lock 380 ms · files 12 ms · database 5 ms · the rest 14 ms`. The
  /// parts are summed, so ones that overlap may add up to more.
  String summary(Duration took) {
    final parts = [for (final part in CallPart.values) of(part)];
    final rest = parts.fold(took, (left, part) => left - part);
    String ms(Duration duration) => '${duration.inMilliseconds} ms';
    return [
      for (final (index, part) in CallPart.values.indexed)
        '${part.label} ${ms(parts[index])}',
      'the rest ${ms(rest.isNegative ? Duration.zero : rest)}',
    ].join(' · ');
  }
}

/// What a call's time goes to (S155).
enum CallPart {
  /// Waiting for a service's lock, behind the writes before it.
  lock('lock'),

  /// Reading and writing the data folder's files.
  files('files'),

  /// The database's sessions.
  database('database'),

  /// Finding whether an agent's process made a call in your voice
  /// (OwnerVoice.check): the socket tables, and the processes' when the
  /// peer is the server's user's.
  voice('voice check');

  const CallPart(this.label);

  final String label;
}
