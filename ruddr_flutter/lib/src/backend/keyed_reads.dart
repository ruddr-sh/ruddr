/// Reads keyed by what they're for (A144; SPEC §12.5, patches/c3): a read
/// the app began for one thing that answers after you've moved on to
/// another never lands there, as the server's own reads don't (S185). One
/// kind of read takes one of these.
///
/// - **Each read names its key,** what it's for, such as a project's roles,
///   a chat's composer or a fold of a review's code.
/// - **Only the newest read for a key lands.** One begun for it drops the
///   one before it, whether that one answers before or after it.
/// - **A changed key cancels it.** What a key is at, such as the project
///   shown or the review's view, [KeyedReads.new]'s `atNow` says as it is
///   now: a read lands only while its key is at what it was at as the read
///   began. A key let go, as a peek closed, drops its read ([drop]).
final class KeyedReads<K> {
  /// Reads whose keys are at what [atNow] says of them; with none, a key
  /// is at nothing of its own, and only a newer read for it or [drop]
  /// cancels one.
  KeyedReads([this._atNow]);

  final Object? Function(K key)? _atNow;

  final _newest = <K, KeyedRead<K>>{};

  /// Begins a read for [key], at what [key] is at now: the one before it
  /// for [key] no longer lands.
  KeyedRead<K> begin(K key) =>
      _newest[key] = KeyedRead._(this, key, _atNow?.call(key));

  /// Whether a read for [key] is on its way that would land now.
  bool reading(K key) => _newest[key]?.lands ?? false;

  /// What [key] is at now, as a read begun for it now would take it; null
  /// for reads whose keys are at nothing of their own.
  Object? atOf(K key) => _atNow?.call(key);

  /// Drops [key]'s read on its way, what it was for let go.
  void drop(K key) => _newest.remove(key);

  /// Drops every read on its way.
  void dropAll() => _newest.clear();
}

/// One read of [KeyedReads], for [key].
final class KeyedRead<K> {
  KeyedRead._(this._reads, this.key, this._at);

  final KeyedReads<K> _reads;

  /// What it's for.
  final K key;

  /// What its key was at as it began.
  final Object? _at;

  /// Whether its answer lands now: it's still its key's newest read, none
  /// dropped it, and its key is at what it was at as it began.
  bool get lands {
    if (!identical(_reads._newest[key], this)) return false;
    final atNow = _reads._atNow;
    return atNow == null || atNow(key) == _at;
  }

  /// It ended, its answer landed or not: its key has no read on its way.
  void end() {
    if (identical(_reads._newest[key], this)) _reads._newest.remove(key);
  }
}
