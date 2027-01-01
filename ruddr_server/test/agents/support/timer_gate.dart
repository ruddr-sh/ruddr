import 'dart:async';

/// Holds one chosen deadline while real sockets and database operations run.
/// With [periodic], a timer that fires each [delay] is held too, and each
/// [fire] gives it one turn, which leaves it running (S257). With [orLonger],
/// one that fires after more than [delay] is held as well (S996).
final class TimerGate {
  TimerGate(this.delay, {this.periodic = false, this.orLonger = false});

  final Duration delay;

  /// Whether a periodic timer of [delay] is held as well.
  final bool periodic;

  /// Whether a timer longer than [delay] is held as well.
  final bool orLonger;

  final _timers = <_HeldTimer>[];

  bool get pending => _timers.any((timer) => timer.isActive);

  T run<T>(T Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        if (duration != delay && !(orLonger && duration > delay)) {
          return parent.createTimer(zone, duration, callback);
        }
        final timer = _HeldTimer(callback);
        _timers.add(timer);
        return timer;
      },
      createPeriodicTimer: (self, parent, zone, period, callback) {
        if (!periodic || period != delay) {
          return parent.createPeriodicTimer(zone, period, callback);
        }
        late final _HeldTimer timer;
        timer = _HeldTimer(() => callback(timer), periodic: true);
        _timers.add(timer);
        return timer;
      },
    ),
  );

  void fire() => _timers.firstWhere((timer) => timer.isActive).fire();

  /// Fires each one held that's active, as their time comes at once.
  void fireEach() {
    for (final timer in [..._timers]) {
      timer.fire();
    }
  }
}

final class _HeldTimer implements Timer {
  _HeldTimer(this.callback, {this.periodic = false});

  final void Function() callback;

  /// Whether it stays active once fired, as a periodic timer does.
  final bool periodic;

  var _active = true;
  var _tick = 0;

  void fire() {
    if (!_active) return;
    _active = periodic;
    _tick++;
    callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}
