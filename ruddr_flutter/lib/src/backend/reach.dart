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
/// [tryNow] cuts every stream's wait short. It tells time by its own
/// clock, when given one, else by the zone's.
class Reach extends ValueNotifier<ServerReach> {
  Reach({this.clock}) : super(const ServerReach.reached());

  /// What it tells time by; null for the zone's clock.
  final time.Clock? clock;

  DateTime get _now => (clock ?? time.clock).now();

  /// When each stream that dropped did, until it hears the server again.
  final _dropped = <Object, DateTime>{};

  /// The streams waiting to open again, by what each is known by: when they
  /// try, and what opens them now.
  final _waiting = <Object, ({DateTime next, VoidCallback now})>{};

  /// When a stream last heard the server.
  DateTime? _heard;

  /// [stream] dropped, or failed to open again, [again], and opens again
  /// [after] a wait, through [now] if asked sooner.
  void waits(
    Object stream, {
    required Duration after,
    required bool again,
    required VoidCallback now,
  }) {
    final at = _now;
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

  /// [stream] heard the server: it is reached, and every stream still
  /// waiting opens again at once.
  void answered(Object stream) {
    _heard = _now;
    final dropped = _dropped.remove(stream) != null;
    _waiting.remove(stream);
    if (value.lost) {
      value = const ServerReach.reached();
      tryNow();
    }
    if (dropped) heardAgain.value++;
  }

  @override
  void dispose() {
    heardAgain.dispose();
    super.dispose();
  }

  /// [stream] ended, waiting no more.
  void forget(Object stream) {
    _dropped.remove(stream);
    if (_waiting.remove(stream) != null && value.lost) _tell();
  }

  /// Opens every stream waiting to open again, at once.
  void tryNow() {
    for (final waiting in [..._waiting.values]) {
      waiting.now();
    }
  }

  /// Says the server is lost since the earliest drop of those that dropped,
  /// its next try the soonest of those waiting; none while each tries.
  void _tell() {
    if (_dropped.isEmpty) return;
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
