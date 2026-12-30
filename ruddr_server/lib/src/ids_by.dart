import 'dart:collection';

/// The ids of rows held in memory, by a key each row has or hasn't, as the
/// units of a member, or the decisions on a topic: those of one key are
/// found without a look at the others, however many there are. Whoever
/// holds the rows tells each write ([moved]), so there's nothing to
/// rebuild.
final class IdsBy<K> {
  final _ids = <K, SplayTreeSet<int>>{};

  /// Every key a row has.
  Iterable<K> get keys => _ids.keys;

  /// The ids of [key], the lowest first; none for a key no row has.
  Iterable<int> of(K key) => _ids[key] ?? const <int>[];

  /// Row [id] was written: it [had] those keys, none for a new one, and
  /// [has] these, none for one removed.
  void moved(int id, Set<K> had, Set<K> has) {
    for (final key in had) {
      if (has.contains(key)) continue;
      final left = _ids[key]?..remove(id);
      if (left != null && left.isEmpty) _ids.remove(key);
    }
    for (final key in has) {
      if (!had.contains(key)) (_ids[key] ??= SplayTreeSet()).add(id);
    }
  }

  void clear() => _ids.clear();
}
