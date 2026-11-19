import 'dart:async';

/// A value as last read, for a read too slow to wait on (S123), as Orca's
/// worktrees are: [now] answers at once with what's kept, [initial] until
/// the first read ends, and starts a read in the background when none
/// ended within [maxAge]. A read that answers null keeps the value before
/// it, and waits [maxAge] as one that answered does.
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

  /// What's kept, at once. When no read ended within [maxAge], and none
  /// runs, one starts in the background; its failures are its reader's to
  /// say.
  T get now {
    final at = _readAt;
    if (at == null || _clock().difference(at) > maxAge) read().ignore();
    return _value;
  }

  /// Reads the value again, or joins the read that runs, and ends with it.
  Future<void> read() => _reading ??= _readOnce();

  Future<void> _readOnce() async {
    try {
      if (await _read() case final value?) _value = value;
      _readAt = _clock();
    } finally {
      _reading = null;
    }
  }
}
