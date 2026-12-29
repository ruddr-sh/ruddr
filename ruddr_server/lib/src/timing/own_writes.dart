import 'dart:async';

import 'timed_database.dart';

/// What the server writes for itself, which nobody waits for (S811): what
/// only makes its next start faster, as the transcripts' scans and the
/// chat rows' reads, and the agents' log, which nothing in it reads. SQLite
/// takes one write at a time, so each of these that comes first holds up
/// what you do behind it: they stand behind every other write instead.
///
/// Each kind is an [OwnWrite]. One goes once no write has the database's
/// writer nor waits for it ([WriterTurns.free]), one at a time, so what comes
/// meanwhile waits for one of them at most. Once its time is up
/// ([OwnWrite.within]) it asks for its turn as any other write does, so a
/// busy hour never puts it off past that.
final class OwnWrites {
  OwnWrites(this._turns);

  final WriterTurns _turns;

  /// Where they run, whoever's change owes one: never in a call, which would
  /// count it as its own, nor in a transaction, which would wait for it.
  final _zone = Zone.current;

  /// Those that waited for more to join them, in that order.
  final _ready = <OwnWrite>[];

  /// How many are being written.
  var _underWay = 0;
  var _waitsForFree = false;

  /// Runs those that may go: each whose time is up, and the first of the
  /// others once nobody else writes.
  void _next() {
    for (final due in _ready.where((write) => write._isDue).toList()) {
      if (due._running == null) unawaited(_run(due));
    }
    if (_ready.isEmpty || _underWay > 0) return;
    if (_turns.isFree) {
      unawaited(_run(_ready.first));
      return;
    }
    if (_waitsForFree) return;
    _waitsForFree = true;
    unawaited(
      _turns.free.then((_) {
        _waitsForFree = false;
        _next();
      }),
    );
  }

  Future<void> _run(OwnWrite write) async {
    _underWay++;
    try {
      await write._run();
    } finally {
      _underWay--;
      _next();
    }
  }
}

/// One kind of what the server writes for itself ([OwnWrites]): everything
/// of it that's owed as it goes, in one write.
final class OwnWrite {
  /// Written by [_write], which takes what's owed as it's called and handles
  /// its own failure: once [after] passed since the first owed, so that more
  /// joins it, and [within] at the latest. A test holds the timers it makes
  /// with [timer].
  OwnWrite(
    this._writes,
    this._write, {
    required this.after,
    required this.within,
    Timer Function(Duration duration, void Function() callback)? timer,
  }) : _timer = timer ?? Timer.new;

  final OwnWrites _writes;
  final Future<void> Function() _write;

  /// How long the first owed waits for more, so that a busy agent's changes
  /// are written a few at a time.
  final Duration after;

  /// How long the first owed waits at most, however busy the database is:
  /// what a crash loses.
  final Duration within;

  final Timer Function(Duration duration, void Function() callback) _timer;

  Timer? _gathering;
  Timer? _dueAt;
  var _isOwed = false;
  var _isDue = false;
  Future<void>? _running;

  /// Something of it is to be written.
  void owe() {
    if (_isOwed) return;
    _isOwed = true;
    _writes._zone.run(() {
      _gathering = _timer(after, _gathered);
      _dueAt = _timer(within, () {
        _isDue = true;
        _gathered();
      });
    });
  }

  void _gathered() {
    if (!_isOwed) return;
    if (!_writes._ready.contains(this)) _writes._ready.add(this);
    _writes._next();
  }

  /// Writes what's owed now, as the server stops, and returns once it's in,
  /// what was being written before it too.
  Future<void> now() async {
    while (_running != null) {
      await _running;
    }
    if (_isOwed) await _writes._zone.run(() => _writes._run(this));
  }

  /// Writes what's owed.
  Future<void> _run() async {
    _gathering?.cancel();
    _dueAt?.cancel();
    _isOwed = _isDue = false;
    _writes._ready.remove(this);
    final running = _running = _write();
    try {
      await running;
    } finally {
      _running = null;
    }
  }
}
