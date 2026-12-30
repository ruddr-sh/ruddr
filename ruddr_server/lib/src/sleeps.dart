import 'dart:async';
import 'dart:io' show Platform;

import 'agents/restart_words.dart' show clockWords;
import 'machine/libc.dart' show macAwake;
import 'server_clock.dart';
import 'tells_in_order.dart';

/// A sleep of the computer the server runs on: [from], when it was last seen
/// awake, [to], when it was seen to have woken, each by a look a minute, and
/// how long of that it was [asleep].
typedef Slept = ({DateTime from, DateTime to, Duration asleep});

/// The computer's sleeps, and the timers that see to what fell due in one
/// (S866).
///
/// A program is told of no sleep, and its timers know of none: on Linux and
/// in WSL they stand still through it, so one with 25 minutes left at
/// midnight goes off 25 minutes after the lid opens at eight; on a Mac they
/// run on, and go off as it wakes. So the server looks once a minute at how
/// far the wall's clock went since the look before, beside one that stands
/// still asleep: what the wall's went further is time it was asleep ([look]).
/// Each sleep of over a minute is in the log, and is told to whoever counts
/// time ([slept]), before anything it left due goes off.
///
/// **A time and a wait are two things.** What's due at a time, as an agent's
/// wake or the next backup, takes [timer]: slept over, it goes off as the
/// computer wakes, once. A wait for something to happen, as an answer's
/// timeout, keeps a [Timer] of its own.
///
/// A clock somebody sets forward by over a minute is taken for a sleep:
/// what's due by the wall's clock goes off, as it should.
final class Sleeps {
  Sleeps({
    DateTime Function()? now,
    Duration Function()? awake,
    Timer Function(Duration after, void Function() then)? timer,
  }) : _now = now ?? serverNow,
       _awake = awake ?? _computerAwake(),
       _timer = timer ?? Timer.new;

  /// The sleeps of the computer this server runs on.
  static Sleeps here = Sleeps();

  /// How long this computer has been awake: on Linux by Dart's own clock,
  /// which stands still asleep, and on a Mac, where that runs on, by the
  /// Mac's ([macAwake]).
  static Duration Function() _computerAwake() {
    if (Platform.isMacOS) return macAwake;
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }

  /// How often it looks, and what a sleep it tells is longer than.
  static const every = Duration(minutes: 1);

  final DateTime Function() _now;

  /// The time the computer has been awake since any moment.
  final Duration Function() _awake;
  final Timer Function(Duration after, void Function() then) _timer;
  void Function(String message) _log = _logsNothing;
  static void _logsNothing(String message) {}

  /// The last look's moment, on both clocks; null while it doesn't look.
  ({DateTime at, Duration awake})? _last;
  Timer? _next;

  /// The timers of times to come.
  final _kept = <_KeptTimer>{};

  /// Each sleep, as it's seen to be over.
  Stream<Slept> get slept => _slept.stream;
  final _slept = TellsInOrder<Slept>();

  /// The latest sleeps, oldest first, for what learns later how long
  /// something took ([asleepBetween]).
  final _past = <Slept>[];
  static const _keepsPast = 50;

  /// How long of the time [from] one moment [to] another the computer slept,
  /// since it looks, a sleep told just now included.
  Duration asleepBetween(DateTime from, DateTime to) {
    look();
    return _past.fold(Duration.zero, (sum, slept) {
      final since = slept.from.isAfter(from) ? slept.from : from;
      final until = slept.to.isBefore(to) ? slept.to : to;
      final within = until.difference(since);
      if (within <= Duration.zero) return sum;
      return sum + (within < slept.asleep ? within : slept.asleep);
    });
  }

  /// Looks from now on, telling [log] each sleep.
  void watch({void Function(String message)? log}) {
    if (_last != null) return;
    if (log != null) _log = log;
    _last = (at: _now(), awake: _awake());
    _lookNext();
  }

  void _lookNext() => _next = _timer(every, () {
    look();
    _lookNext();
  });

  /// Looks no more: its timers run on as any other.
  void close() {
    _next?.cancel();
    _next = null;
    _last = null;
  }

  /// Whether the computer slept since the last look. It looks by itself each
  /// minute; what's about to go by a time that a sleep may have passed looks
  /// first, as a timer that goes off on a Mac as it wakes.
  bool look() {
    final last = _last;
    if (last == null) return false;
    final at = _now();
    final awake = _awake();
    _last = (at: at, awake: awake);
    final asleep = at.difference(last.at) - (awake - last.awake);
    if (asleep <= every) return false;
    _log(
      'the computer slept from '
      '${clockWords(last.at.toLocal(), now: at.toLocal())} to '
      '${clockWords(at.toLocal(), now: at.toLocal())}',
    );
    final slept = (from: last.at, to: at, asleep: asleep);
    _past.add(slept);
    if (_past.length > _keepsPast) _past.removeAt(0);
    _slept.add(slept);
    final kept = [..._kept]..sort((a, b) => a.due.compareTo(b.due));
    for (final timer in kept) {
      timer.woke(at);
    }
    return true;
  }

  /// A timer that calls [then] at the time [after] from now by the wall's
  /// clock: as the computer wakes, where it slept over that.
  Timer timer(Duration after, void Function() then) =>
      _KeptTimer(this, _now().add(after), after, then);
}

final class _KeptTimer implements Timer {
  _KeptTimer(this._sleeps, this.due, Duration after, void Function() then)
    : _then = Zone.current.bindCallbackGuarded(then) {
    _sleeps._kept.add(this);
    _runs = _sleeps._timer(after, _over);
  }

  final Sleeps _sleeps;
  final DateTime due;
  final void Function() _then;
  late Timer _runs;
  var _active = true;

  /// The computer woke at [at]: it goes off now, after those due before it,
  /// or runs on for what's left.
  void woke(DateTime at) {
    if (!_active) return;
    _runs.cancel();
    final left = due.difference(at);
    _runs = _sleeps._timer(left.isNegative ? Duration.zero : left, _over);
  }

  void _over() {
    // Off as the computer woke, before the minute's look: that sleep is told
    // first, and it goes off in its turn ([woke]).
    if (!_active || _sleeps.look()) return;
    _active = false;
    _sleeps._kept.remove(this);
    _then();
  }

  @override
  void cancel() {
    _active = false;
    _runs.cancel();
    _sleeps._kept.remove(this);
  }

  @override
  bool get isActive => _active;

  @override
  int get tick => _active ? 0 : 1;
}

/// A timer of the server's for a time ([Sleeps.timer]).
Timer serverTimer(Duration after, void Function() then) =>
    Sleeps.here.timer(after, then);
