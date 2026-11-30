import 'dart:async';

/// Reads keyed by what they're for (S185; SPEC §12.5, patches/c3): a read
/// for one thing that ends after the server moved on to another never
/// lands there. Each read names its key, what it's for, such as a review's
/// folder, a chat or a project, and lands only while it's still what that
/// key is for; one that isn't is dropped, never applied. One kind of read
/// takes one of these.
///
/// - **A changed key cancels it, for good.** What a key is at, such as a
///   review's folder's base and head, [atNow] says as it is now: a read is
///   for its key at what its asker took it at as it [begin]s, and lands
///   only while its key is at that still. Once its key is seen elsewhere,
///   as it's asked whether it [KeyedRead.lands] or as its key's owner
///   tells it [changed], it's dropped, and stays so though its key come
///   back to where it was. A key let go, or moved by an event its owner
///   tells rather than a value, as a chat's transcript switched, drops
///   every read of it ([drop]).
/// - **Only the newest read for a key lands.** A read begun as its key's
///   newest drops the one before it, whether that one ends before or after
///   it: where a read replaces the one before it for every device, or
///   lands in the server's own state. A device's own request reads beside
///   the others for its key, each answering its asker, and only a changed
///   key drops it.
///
/// Each read [begin]s and [KeyedRead.end]s, whatever it answers: one under
/// way is kept until then.
final class KeyedReads<K, A> {
  KeyedReads(this.atNow);

  /// What [key] is at now; a key at nothing of its own, as a project's
  /// listing, is at null always.
  final A Function(K key) atNow;

  /// The reads under way, by key.
  final _live = <K, Set<KeyedRead<K, A>>>{};

  final _newest = <K, KeyedRead<K, A>>{};

  /// A read for [key] at [at], what its asker took it at, such as the head
  /// a review's file was found at. With [newest], its key's newest: the
  /// one before it is dropped.
  KeyedRead<K, A> begin(K key, {required A at, bool newest = false}) {
    final read = KeyedRead<K, A>._(this, key, at);
    (_live[key] ??= {}).add(read);
    if (newest) {
      _newest[key]?._drop();
      _newest[key] = read;
    }
    return read;
  }

  /// [key]'s newest read, under way and landing still; null for none.
  KeyedRead<K, A>? newestOf(K key) => switch (_newest[key]) {
    final read? when read.lands => read,
    _ => null,
  };

  /// The keys [where] holds may have moved, as their owner tells when it
  /// tells what it is now, such as a review its devices: each of their
  /// reads under way whose key is elsewhere is dropped.
  void changed(bool Function(K key) where) {
    for (final key in [..._live.keys.where(where)]) {
      for (final read in [...?_live[key]]) {
        read.lands;
      }
    }
  }

  /// Drops every read of [key] under way, what it was for let go or moved.
  void drop(K key) {
    for (final read in [...?_live[key]]) {
      read._drop();
    }
  }

  /// [read] ended or was dropped: it's under way no more.
  void _forget(KeyedRead<K, A> read) {
    final live = _live[read.key];
    if (live != null && live.remove(read) && live.isEmpty) {
      _live.remove(read.key);
    }
    if (identical(_newest[read.key], read)) _newest.remove(read.key);
  }
}

/// One read of [KeyedReads], for [key] at [at].
final class KeyedRead<K, A> {
  KeyedRead._(this._reads, this.key, this.at);

  final KeyedReads<K, A> _reads;

  /// What it's for.
  final K key;

  /// What its key was at as it began, the one check of it its read takes.
  final A at;

  final _dropped = Completer<void>();

  /// Whether its answer lands now: it wasn't dropped, and its key is at
  /// [at] still. A key found elsewhere drops it, for good.
  bool get lands {
    if (_dropped.isCompleted) return false;
    if (_reads.atNow(key) == at) return true;
    _drop();
    return false;
  }

  /// Done once it's dropped: by a newer read for its key, its key let go,
  /// or its key seen elsewhere ([lands], [KeyedReads.changed]). What its
  /// work under way listens to, to stop where it is, as an ask's
  /// cancel or the git it runs (S229).
  Future<void> get whenDropped => _dropped.future;

  /// It ended, its answer applied or not: it's under way no more, so a
  /// newer read for its key, or its key moving, drops none.
  void end() => _reads._forget(this);

  void _drop() {
    if (!_dropped.isCompleted) _dropped.complete();
    _reads._forget(this);
  }
}
