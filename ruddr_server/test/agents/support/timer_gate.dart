import 'dart:async';

/// Holds one chosen deadline while real sockets and database operations run.
final class TimerGate {
  TimerGate(this.delay);

  final Duration delay;
  final _timers = <_HeldTimer>[];

  bool get pending => _timers.any((timer) => timer.isActive);

  T run<T>(T Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) {
        if (duration != delay) {
          return parent.createTimer(zone, duration, callback);
        }
        final timer = _HeldTimer(callback);
        _timers.add(timer);
        return timer;
      },
    ),
  );

  void fire() => _timers.firstWhere((timer) => timer.isActive).fire();
}

final class _HeldTimer implements Timer {
  _HeldTimer(this.callback);

  final void Function() callback;
  var _active = true;
  var _tick = 0;

  void fire() {
    if (!_active) return;
    _active = false;
    _tick = 1;
    callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}
