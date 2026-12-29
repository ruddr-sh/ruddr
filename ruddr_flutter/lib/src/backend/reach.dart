import 'dart:async';

import 'package:clock/clock.dart' as time;
import 'package:flutter/foundation.dart';

/// Whether the server answers, as the app's streams tell it (loading.md,
/// *Out of reach*): reached, or lost [since] a time, its next try at
/// [nextTry].
@immutable
class ServerReach {
  const ServerReach.reached() : since = null, nextTry = null;

  const ServerReach.lost({required DateTime this.since, this.nextTry});

  /// When it was lost; null while the server answers.
  final DateTime? since;

  /// When the next of the app's streams tries again; null while none waits
  /// to, as while one tries.
  final DateTime? nextTry;

  /// Whether the server can't be reached.
  bool get lost => since != null;

  @override
  bool operator ==(Object other) =>
      other is ServerReach && other.since == since && other.nextTry == nextTry;

  @override
  int get hashCode => Object.hash(since, nextTry);
}

/// The app's one reach of its server (loading.md, *Out of reach*), fed by
/// every stream [reconnecting] opens. It's lost once a stream that dropped
/// failed to open again too, with no stream hearing the server since it
/// dropped, since that drop; and reached again as soon as any stream hears
/// the server, when every stream still waiting to open again opens at once.
/// [tryNow] cuts every stream's wait short, as you ask, and says so first
/// ([asked]); [tryAnew] does as the phone is back, their waits beginning
/// anew. A stop the server said it makes, as it restarts, is no loss for
/// [restartWithin] ([restarting]).
/// It tells time by its own clock, when given one, else by the zone's.
class Reach extends ValueNotifier<ServerReach> {
  Reach({this.clock}) : super(const ServerReach.reached());

  /// How long a restart the server said it makes may keep it away before
  /// it's lost, as a stop it didn't say is (startup.md, *A planned stop
  /// says so*).
  static const restartWithin = Duration(seconds: 60);

  /// What it tells time by; null for the zone's clock.
  final time.Clock? clock;

  /// When the server last said it's restarting, until a stream that
  /// dropped since hears it again; and the end of its time.
  DateTime? _restarting;
  Timer? _restartEnds;

  DateTime get _now => (clock ?? time.clock).now();

  /// When each stream that dropped did, until it hears the server again.
  final _dropped = <Object, DateTime>{};

  /// The streams waiting to open again, by what each is known by: when they
  /// try, and what opens them now.
  final _waiting = <Object, ({DateTime next, VoidCallback now})>{};

  /// When a stream last heard the server.
  DateTime? _heard;

  /// The streams that hear the server: each heard it, and hasn't dropped
  /// since.
  final _hearing = <Object>{};

  /// Whether one dropped, the server not heard since: by one that still hears
  /// it, that one failed alone, and by any other, the gap ends ([gaps]).
  var _gap = false;

  /// [stream] dropped, or failed to open again, [again], and opens again
  /// [after] a wait, through [now] if asked sooner.
  void waits(
    Object stream, {
    required Duration after,
    required bool again,
    required VoidCallback now,
  }) {
    final at = _now;
    if (!_dropped.containsKey(stream)) _gap = true;
    _hearing.remove(stream);
    final since = _dropped[stream] ??= at;
    _waiting[stream] = (next: at.add(after), now: now);
    // Heard by another stream since it dropped, the server answers: this
    // one fails alone.
    final heard = _heard;
    final alone = heard != null && !heard.isBefore(since);
    if ((again && !alone) || value.lost) _tell();
  }

  /// [stream] opens again: it waits no more, and the next try is its own.
  void connects(Object stream) {
    if (_waiting.remove(stream) != null && value.lost) _tell();
  }

  /// How many times a stream that dropped heard the server again, as each
  /// does once the server is back from a restart, such as its update's:
  /// what a watch a server from before it ended opens again by.
  final heardAgain = ValueNotifier(0);

  /// How many gaps ended: the server heard again after it was lost, or after
  /// a drop, by the first stream to open since, one new to it too, however
  /// short the gap. What went into the connection before can hang there, so
  /// what waits for that goes on by this (A517).
  final gaps = ValueNotifier(0);

  /// How many times you asked it to try now ([tryNow]), told before any
  /// stream opens: a phone's ways in then dial Anywhere whatever they waited
  /// for (A441).
  final asked = ValueNotifier(0);

  /// The server said it's restarting, as it stops (S301): its streams'
  /// drops say nothing for [restartWithin], the app keeping all it shows;
  /// past it, the server still away, it's lost since they dropped, as for
  /// a stop it didn't say.
  void restarting() {
    _restarting = _now;
    _restartEnds?.cancel();
    _restartEnds = Timer(restartWithin, () {
      _restartEnds = null;
      _tell();
    });
  }

  /// Whether a restart the server said it makes is in its time.
  bool get _quiet =>
      _restarting != null && _now.difference(_restarting!) < restartWithin;

  /// [stream] heard the server: it is reached, and every stream still
  /// waiting opens again at once. One that dropped, hearing it again, ends
  /// the restart it said it made.
  void answered(Object stream) {
    _heard = _now;
    final dropped = _dropped.remove(stream) != null;
    final heardAll = !_hearing.add(stream);
    final gapEnds = value.lost || _gap && !heardAll;
    _gap = false;
    if (dropped) {
      _restarting = null;
      _restartEnds?.cancel();
      _restartEnds = null;
    }
    _waiting.remove(stream);
    final lost = value.lost;
    if (lost) value = const ServerReach.reached();
    if (gapEnds) gaps.value++;
    if (lost) _openWaiting();
    if (dropped) heardAgain.value++;
  }

  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _restartEnds?.cancel();
    heardAgain.dispose();
    gaps.dispose();
    asked.dispose();
    super.dispose();
  }

  /// [stream] ended, waiting no more. It ends as the view that watched it
  /// goes, while no provider may change (A515), so the next try it leaves
  /// is told right after.
  void forget(Object stream) {
    _hearing.remove(stream);
    _dropped.remove(stream);
    if (_waiting.remove(stream) == null || !value.lost) return;
    scheduleMicrotask(() {
      if (!_disposed && value.lost) _tell();
    });
  }

  /// Opens every stream waiting to open again, at once, as you ask it to.
  void tryNow() {
    asked.value++;
    _openWaiting();
  }

  /// How many times their waits began anew ([tryAnew]), for each stream to
  /// know whether they did since its last.
  int get anew => _anew;
  var _anew = 0;

  /// The phone is back in sight, or its network is (A566): every stream
  /// waiting to open again opens at once, and the waits of each, one that
  /// tries as it's told included, begin anew at the shortest.
  void tryAnew() {
    _anew++;
    _openWaiting();
  }

  /// Opens every stream waiting to open again, at once.
  void _openWaiting() {
    for (final waiting in [..._waiting.values]) {
      waiting.now();
    }
  }

  /// Says the server is lost since the earliest drop of those that dropped,
  /// its next try the soonest of those waiting; none while each tries, or
  /// while a restart it said it makes is in its time.
  void _tell() {
    if (_dropped.isEmpty || _quiet) return;
    final since = _dropped.values.reduce((a, b) => a.isBefore(b) ? a : b);
    final next = _waiting.isEmpty
        ? null
        : _waiting.values
              .map((waiting) => waiting.next)
              .reduce((a, b) => a.isBefore(b) ? a : b);
    final was = value.since;
    value = ServerReach.lost(
      since: was != null && was.isBefore(since) ? was : since,
      nextTry: next,
    );
  }
}
