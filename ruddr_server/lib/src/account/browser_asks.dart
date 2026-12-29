import 'dart:async';

/// How often Ruddr's cloud is asked of what you finish in your browser
/// (S784): every [every] for the first [atFirst], while most who finish it
/// do, then every [later], which an ask that failed waits too, so that
/// machines don't all press on a cloud that struggles.
final class AskPace {
  const AskPace({
    required this.every,
    required this.atFirst,
    required this.later,
  });

  final Duration every;
  final Duration atFirst;
  final Duration later;

  /// How long the next ask waits, [since] the asks started, the last one
  /// [failed] or not.
  Duration next(Duration since, {required bool failed}) =>
      failed || since >= atFirst ? later : every;
}

/// What Ruddr's cloud is asked over and over until you finished it in your
/// browser (S784; CloudAccount): a sign-in's collect, or a checkout's look.
/// Its asks go at its [pace] from when it started, [since], until [stop],
/// and at once as you come back to Ruddr ([atFront]); one at a time, as a
/// sign-in is collected once: another collect beside that one would read it
/// as ended.
final class BrowserAsks {
  BrowserAsks(
    this._ask, {
    required this.pace,
    required this.since,
    required this._now,
    required this._timer,
  }) {
    _wait(failed: false);
  }

  final AskPace pace;

  /// When what's asked of started: before a restart, for a checkout.
  final DateTime since;

  /// Asks once, as you came to the front or as its wait ended: whether it
  /// was answered. It stops these asks itself once you finished. Never
  /// throws.
  final Future<bool> Function({required bool atFront}) _ask;

  final DateTime Function() _now;
  final Timer Function(Duration after, void Function() then) _timer;

  Timer? _next;
  Future<void>? _underWay;
  var _stopped = false;

  /// The ask of a return that waits for the one under way, and when the last
  /// return's ask went out.
  Future<void>? _returned;
  DateTime? _returnAsked;

  /// Windows of Ruddr's that come to the front within this of each other, as
  /// two that open together, came at once: nobody goes to the browser,
  /// finishes there and is back in it.
  static const together = Duration(seconds: 1);

  /// Asks at once, as a window of Ruddr's comes to the front: two that come
  /// at once ([together]) ask once. The cloud may have answered an ask under
  /// way before you finished, an earlier return's among them, so this one
  /// goes after it, unless that one ended them.
  Future<void> atFront() {
    if (_returned case final waiting?) return waiting;
    if (_returnAsked case final asked?
        when _now().difference(asked) < together) {
      return _underWay ?? Future.value();
    }
    return _returned = _afterUnderWay();
  }

  Future<void> _afterUnderWay() async {
    await _underWay;
    _returned = null;
    if (_stopped) return;
    _returnAsked = _now();
    await _asks(atFront: true);
  }

  /// Ends the asks: what one under way comes to asks nothing more.
  void stop() {
    _stopped = true;
    _next?.cancel();
  }

  Future<void> _asks({required bool atFront}) {
    _next?.cancel();
    return _underWay = _askThenWait(atFront: atFront).whenComplete(() {
      _underWay = null;
    });
  }

  Future<void> _askThenWait({required bool atFront}) async {
    final answered = await _ask(atFront: atFront);
    if (!_stopped) _wait(failed: !answered);
  }

  void _wait({required bool failed}) {
    _next = _timer(
      pace.next(_now().difference(since), failed: failed),
      () => unawaited(_asks(atFront: false)),
    );
  }
}
