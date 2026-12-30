import 'dart:async';

import 'package:ruddr_server/src/sleeps.dart';
import 'package:test/test.dart' show addTearDown, pumpEventQueue;

/// A clock a test moves by hand (S146): [now] tells its time, and [timer]
/// makes timers that fire only as [moveTo] passes their time, in their
/// order, the clock at each one's time as it fires. A timer due at once
/// fires on the next turn of the event loop, as a real one does.
final class FakeClock {
  FakeClock(this._now);

  DateTime _now;
  final _timers = <_FakeTimer>[];

  DateTime now() => _now;

  Timer timer(Duration after, void Function() callback) {
    final timer = _FakeTimer(_now.add(after), callback);
    if (after > Duration.zero) {
      _timers.add(timer);
    } else {
      Timer.run(timer.fire);
    }
    return timer;
  }

  /// Moves the clock to [to], firing each timer due by then.
  void moveTo(DateTime to) {
    while (true) {
      final due =
          _timers
              .where((timer) => timer.isActive && !timer.at.isAfter(to))
              .toList()
            ..sort((a, b) => a.at.compareTo(b.at));
      if (due.isEmpty) break;
      final next = due.first;
      _timers.remove(next);
      if (next.at.isAfter(_now)) _now = next.at;
      next.fire();
    }
    if (to.isAfter(_now)) _now = to;
  }

  /// When each timer still waiting fires, the soonest first.
  List<DateTime> get waiting => [
    for (final timer in _timers)
      if (timer.isActive) timer.at,
  ]..sort();
}

/// A computer's clock that a test moves by hand, and has sleep (S866): the
/// wall's, [now], the one that stands still as it sleeps, and the one its
/// [timer]s run on, which does too on Linux, and runs on on a Mac. [sleeps]
/// looks at the first two, as the server's own does.
final class SleepingClock extends FakeClock {
  SleepingClock.linux(super._now) : _began = _now, _runsAsleep = false;
  SleepingClock.mac(super._now) : _began = _now, _runsAsleep = true;

  final DateTime _began;
  final bool _runsAsleep;

  /// How long it slept.
  var _slept = Duration.zero;

  late final Sleeps sleeps = Sleeps(
    now: now,
    awake: () => _now.difference(_began) - _slept,
    timer: timer,
  )..watch(log: logLines.add);

  /// What the computer logged of its sleeps.
  final logLines = <String>[];

  /// Has the server's own timers for a time ([serverTimer]) go by this clock
  /// until the test or group that asked is over.
  void isTheServers() {
    final before = Sleeps.here;
    Sleeps.here = sleeps;
    addTearDown(() => Sleeps.here = before);
  }

  /// The computer runs for [by], each timer firing at its time, and what it
  /// set going going on before the clock does.
  Future<void> runsFor(Duration by) async {
    final to = _now.add(by);
    bool isDue() => waiting.firstOrNull?.isAfter(to) == false;
    while (isDue()) {
      moveTo(waiting.first);
      await pumpEventQueue();
    }
    moveTo(to);
    await pumpEventQueue();
  }

  /// The computer sleeps for [by], and wakes: on a Mac, the timers whose time
  /// came meanwhile fire then.
  Future<void> sleepsFor(Duration by) async {
    _slept += by;
    if (!_runsAsleep) _timersStandStill(by);
    _now = _now.add(by);
    await runsFor(Duration.zero);
  }

  /// Somebody sets the wall's clock forward by [by]; its timers run on.
  void isSetForward(Duration by) {
    _slept += by;
    _timersStandStill(by);
    _now = _now.add(by);
  }

  void _timersStandStill(Duration by) {
    for (final timer in _timers) {
      timer.at = timer.at.add(by);
    }
  }
}

final class _FakeTimer implements Timer {
  _FakeTimer(this.at, this._callback);

  /// When it fires; later by each sleep it stood still through.
  DateTime at;
  final void Function() _callback;
  var _active = true;
  var _tick = 0;

  void fire() {
    if (!_active) return;
    _active = false;
    _tick = 1;
    _callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}
