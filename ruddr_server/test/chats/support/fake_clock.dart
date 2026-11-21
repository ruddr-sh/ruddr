import 'dart:async';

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

final class _FakeTimer implements Timer {
  _FakeTimer(this.at, this._callback);

  final DateTime at;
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
