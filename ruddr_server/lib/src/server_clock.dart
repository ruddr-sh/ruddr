/// The server's one clock (S674): the wall's, but never back. Where the
/// wall's steps back, it goes on at half the steady clock's pace until the
/// wall's catches up, so two moments the server takes are always in the
/// order it took them, and it never strays from the wall's further than the
/// step. A computer whose clock steps back and forth every few seconds, as
/// WSL's does while Windows' own is off, would else date what comes after
/// before what came before it.
///
/// It dates what Ruddr does. What comes first of what an agent wrote is its
/// lines' places to tell ([TranscriptPlace]), and how long a wait lasts, a
/// [Timer]'s or a [Stopwatch]'s.
final class ServerClock {
  /// A clock on [wall], and on [steady], the time passed since any moment,
  /// which never steps.
  ServerClock({
    this._wall = DateTime.now,
    Duration Function()? steady,
  }) : _steady = steady ?? _elapsedOf(Stopwatch()..start());

  static Duration Function() _elapsedOf(Stopwatch watch) =>
      () => watch.elapsed;

  final DateTime Function() _wall;
  final Duration Function() _steady;

  /// The latest moment it gave, and the steady clock then.
  ({DateTime at, Duration steady})? _last;

  DateTime now() {
    final wall = _wall();
    final steady = _steady();
    var at = wall;
    if (_last case final last?) {
      final behind = last.at.add((steady - last.steady) ~/ 2);
      if (wall.isBefore(behind)) at = behind;
    }
    _last = (at: at, steady: steady);
    return at;
  }
}

final _clock = ServerClock();

/// The server's moment now, by its one clock ([ServerClock]).
DateTime serverNow() => _clock.now();
