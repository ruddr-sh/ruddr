import 'dart:async';

/// What the server keeps of its reads, by key, bounded by their size
/// (S172, S195): a review's texts ([BlobTexts]) and its code
/// ([LanguageServers.codeOf]), each read once, then from memory.
///
/// Each entry is kept as it's read, and counted once its size is told;
/// one told none, or whose read fails, is let go, and read again next
/// time. The least recently asked go once those counted hold more than
/// [most], but the most recently asked, and those still being read never.
final class KeptBySize<K, E> {
  KeptBySize({required this.most});

  /// The most kept, in what sizes count: characters for a text.
  final int most;

  /// The entries kept, the least recently asked first.
  final _kept = <K, E>{};

  /// The size of each entry read, by key.
  final _sizes = <K, int>{};
  var _size = 0;

  /// The key most recently asked.
  K? _newest;

  /// Whether an entry is kept for [key], read or being read.
  bool holds(K key) => _kept.containsKey(key);

  /// The entry kept for [key], the most recently asked now; null for none.
  E? asked(K key) {
    final kept = _kept.remove(key);
    if (kept != null) {
      _kept[key] = kept;
      _newest = key;
    }
    return kept;
  }

  /// Keeps [entry] for [key], the most recently asked, counted once [size]
  /// tells its size, the least recently asked going while those counted
  /// hold more than [most]; let go when it tells none, or fails.
  void keep(K key, E entry, Future<int?> size) {
    _forget(key);
    _kept[key] = entry;
    _newest = key;
    unawaited(
      size.then<void>(
        (size) {
          if (!identical(_kept[key], entry)) return;
          if (size == null) {
            _kept.remove(key);
            return;
          }
          _sizes[key] = size;
          _size += size;
          _trim();
        },
        onError: (Object _) {
          if (identical(_kept[key], entry)) _kept.remove(key);
        },
      ),
    );
  }

  /// Lets [key]'s entry go, and its size with it.
  void _forget(K key) {
    _kept.remove(key);
    _size -= _sizes.remove(key) ?? 0;
  }

  /// Lets the least recently asked entries read go while they hold more
  /// than [most], all but the most recently asked.
  void _trim() {
    if (_size <= most) return;
    final going = <K>[];
    var size = _size;
    for (final MapEntry(:key, value: _) in _kept.entries) {
      if (size <= most) break;
      if (key == _newest) continue;
      final kept = _sizes[key];
      if (kept == null) continue;
      going.add(key);
      size -= kept;
    }
    going.forEach(_forget);
  }
}
