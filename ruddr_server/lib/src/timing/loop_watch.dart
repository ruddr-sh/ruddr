import 'dart:async';

/// How late the event loop runs (S629): every call's next step, and every
/// write's turn on the database's writer, waits for it, and work that never
/// lets go of it, as decoding thousands of rows does, holds them all
/// (docs/probes/s597-slow-calls.md). A timer due every [every] tells how
/// late it came: that long at least, the loop was held.
///
/// It ticks whether or not a call runs: what holds the loop is most often
/// the server's own work, and a call that comes meanwhile begins only once
/// the loop is free, its own time short.
final class LoopWatch {
  LoopWatch({
    this.every = const Duration(milliseconds: 100),
    this.stall = const Duration(milliseconds: 100),
    this.onStall,
  });

  /// How often it looks.
  final Duration every;

  /// How long the loop is held, at least, for [onStall] to hear of it.
  final Duration stall;

  /// Hears each stall of [stall] or more as the loop is free again, how
  /// long it lasted, ending now.
  final void Function(Duration took)? onStall;

  final _clock = Stopwatch();
  Timer? _timer;

  /// When its next look is due, by [_clock].
  var _due = Duration.zero;

  /// How late its looks came, summed.
  var _late = Duration.zero;

  /// Looks from now on, until [stop].
  void start() {
    if (_timer != null) return;
    _clock.start();
    _next();
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  /// How long the loop was held since [start], summed, the look overdue now
  /// included: what a call lost to it is the difference between its end and
  /// its start.
  Duration get late => _late + _overdue;

  Duration get _overdue {
    if (_timer == null) return Duration.zero;
    final over = _clock.elapsed - _due;
    return over.isNegative ? Duration.zero : over;
  }

  void _next() {
    _due = _clock.elapsed + every;
    _timer = Timer(every, _look);
  }

  void _look() {
    final late = _overdue;
    _late += late;
    _next();
    if (late >= stall) onStall?.call(late);
  }
}
