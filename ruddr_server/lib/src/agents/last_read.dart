import 'dart:async';

import '../kept_then_told.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';

/// A value as last read, for a read too slow to wait on (S123, S126), as
/// Orca's worktrees and New project's folders are: [now] answers at once
/// with what's kept, [initial] until the first read ends, and starts a read
/// in the background when none ended within [maxAge], at every ask for a
/// [maxAge] of zero; [kept] answers the same once the first read ended, and
/// waits for it before. A read that answers null keeps the value before it,
/// and waits [maxAge] as one that answered does. Reads run one at a time.
/// [watch] sends what's kept, then each value it takes after, and when a
/// read that began since ended (S174: Bring in's list).
final class LastRead<T extends Object> {
  LastRead(
    this._read, {
    required T initial,
    required this.maxAge,
    DateTime Function()? clock,
    this.same,
  }) : _value = initial,
       _clock = clock ?? serverNow;

  final Future<T?> Function() _read;
  final Duration maxAge;
  final DateTime Function() _clock;
  T _value;

  /// Whether two values are the same, so that one taken that's the same
  /// as what's kept tells [watch] nothing; with none, each one tells.
  final bool Function(T a, T b)? same;

  /// Each value taken, a read's or an edit's, for [watch].
  final _taken = TellsInOrder<T>();

  /// When the last read ended; null before the first did.
  DateTime? _readAt;

  /// The read that runs, if one does.
  Future<void>? _reading;

  /// The edits made while the read that runs ran, for what it answers.
  final _edits = <T Function(T value)>[];

  /// What's kept, at once. When no read ended within [maxAge], or at every
  /// ask for a [maxAge] of zero, and none runs, one starts in the
  /// background; its failures are its reader's to say.
  T get now {
    final at = _readAt;
    if (at == null ||
        maxAge == Duration.zero ||
        _clock().difference(at) > maxAge) {
      read().ignore();
    }
    return _value;
  }

  /// What's kept, as [now] answers it, once a read ended; before the first
  /// did, what the read that runs, or one it starts, answers, failing as
  /// that read fails.
  Future<T> kept() async {
    if (_readAt != null) return now;
    await read();
    return _value;
  }

  /// Changes what's kept by [edit] at once, and what the read that runs
  /// answers as it ends, as that read began before it (S126: a project
  /// made leaves New project's folders). A read that starts after it reads
  /// the change itself.
  void edit(T Function(T value) edit) {
    _take(edit(_value));
    if (_reading != null) _edits.add(edit);
  }

  /// What's kept, as [kept] answers it, starting a read as it does, as
  /// [snapshot] gives it, then each value it takes after, as a read ends or
  /// [edit] changes it, but one that's the same as what's kept, as [change]
  /// gives it; and once a read that began as it started ended, what
  /// [fresh] gives (S174: a launch waits for it): one it starts, else, as
  /// the read that runs began before, the one after it ([readAgain]),
  /// whether it failed or not. An error of [kept] goes on the stream, which
  /// ends.
  Stream<E> watch<E>({
    required E Function(T value) snapshot,
    required E Function(T value) change,
    required E Function() fresh,
  }) {
    late final Future<void> again;
    return keptThenTold(
      before: () {
        again = readAgain()..ignore();
        return kept();
      },
      snapshot: () => snapshot(_value),
      told: [_taken.stream.map(change)],
      after: () async {
        await again.then((_) {}, onError: (Object _) {});
        return fresh();
      },
    );
  }

  /// Reads the value again, or joins the read that runs, and ends with it.
  Future<void> read() => _reading ??= _readOnce();

  /// The read [readAgain] starts once the read that runs ends.
  Future<void>? _again;

  /// Reads the value from now on, and ends with that read: one it starts
  /// when none runs; else, as the read that runs began before, the one
  /// after it, which starts as that one ends, one for all that ask
  /// meanwhile. The failure of the read before is its reader's.
  Future<void> readAgain() {
    final running = _reading;
    if (running == null) return read();
    return _again ??= () async {
      await running.then((_) {}, onError: (Object _) {});
      _again = null;
      await read();
    }();
  }

  Future<void> _readOnce() async {
    try {
      if (await _read() case final value?) {
        _take(_edits.fold(value, (value, edit) => edit(value)));
      }
      _readAt = _clock();
    } finally {
      _edits.clear();
      _reading = null;
    }
  }

  /// Keeps [value], and tells [watch] when it isn't the same as what was.
  void _take(T value) {
    final was = _value;
    _value = value;
    if (same?.call(was, value) ?? false) return;
    _taken.add(value);
  }
}
