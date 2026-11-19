import 'dart:async';

/// A value as last read, for a read too slow to wait on (S123, S126), as
/// Orca's worktrees and New project's folders are: [now] answers at once
/// with what's kept, [initial] until the first read ends, and starts a read
/// in the background when none ended within [maxAge], at every ask for a
/// [maxAge] of zero; [kept] answers the same once the first read ended, and
/// waits for it before. A read that answers null keeps the value before it,
/// and waits [maxAge] as one that answered does. Reads run one at a time.
final class LastRead<T extends Object> {
  LastRead(
    this._read, {
    required T initial,
    required this.maxAge,
    DateTime Function()? clock,
  }) : _value = initial,
       _clock = clock ?? DateTime.now;

  final Future<T?> Function() _read;
  final Duration maxAge;
  final DateTime Function() _clock;
  T _value;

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
    _value = edit(_value);
    if (_reading != null) _edits.add(edit);
  }

  /// Reads the value again, or joins the read that runs, and ends with it.
  Future<void> read() => _reading ??= _readOnce();

  Future<void> _readOnce() async {
    try {
      if (await _read() case final value?) {
        _value = _edits.fold(value, (value, edit) => edit(value));
      }
      _readAt = _clock();
    } finally {
      _edits.clear();
      _reading = null;
    }
  }
}
