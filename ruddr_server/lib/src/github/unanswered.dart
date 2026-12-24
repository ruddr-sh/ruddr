/// The writes of Post to GitHub whose answer was lost on its way back
/// (S258's rulings; S569): GitHub may have taken each, whatever a read
/// right after shows, as its lists can lag and a 304 answers what was
/// held. So each stays unconfirmed, by what it was written for ([K]),
/// until a read shows it, which confirms it, or a later write sends what
/// it carried again, which takes its place. A read that doesn't show it
/// leaves it waiting.
///
/// Each write ([W]) carries the identities of what it sent, as the drafts
/// that went, so that the one confirmed marks those alone as gone: one
/// written since stays. What GitHub holds is known by [I], as a comment's
/// id: what another of [K]'s writes is known to have written, by its
/// answer or a read that confirmed it, is never taken for one waiting.
final class UnansweredWrites<K, W, I> {
  final _lost = <K, List<W>>{};

  /// What [K]'s writes are known to have written while one of them waits.
  final _wrote = <K, Set<I>>{};

  /// Keeps [write], one of [key]'s, whose answer was lost.
  void lost(K key, W write) => (_lost[key] ??= []).add(write);

  /// One of [key]'s writes that GitHub answered as [wrote]: no write of
  /// [key]'s waiting is that one, as it was this write's.
  void answered(K key, I wrote) {
    if (_lost.containsKey(key)) (_wrote[key] ??= {}).add(wrote);
  }

  /// Looks for each of [key]'s writes waiting, oldest first, in what
  /// GitHub holds now, by [find], which never takes what [find]'s second
  /// argument holds: what [key]'s other writes are known to have written.
  /// One it finds is told to [confirmed] with what it found, known by
  /// [wroteOf] from then on, and goes; one it doesn't find waits on.
  Future<void> settle<F extends Object>(
    K key, {
    required Future<F?> Function(W write, Set<I> wrote) find,
    required I Function(W write, F found) wroteOf,
    required Future<void> Function(W write, F found) confirmed,
  }) async {
    final waiting = _lost[key];
    if (waiting == null) return;
    final wrote = _wrote[key] ??= {};
    for (final write in [...waiting]) {
      final found = await find(write, wrote);
      if (found == null) continue;
      await confirmed(write, found);
      wrote.add(wroteOf(write, found));
      waiting.remove(write);
    }
    _forgetEmpty(key);
  }

  /// [key]'s writes waiting that [carries] says a write sent now carries
  /// again: they go, as it takes their place.
  void resent(K key, bool Function(W write) carries) {
    final waiting = _lost[key];
    if (waiting == null) return;
    waiting.removeWhere(carries);
    _forgetEmpty(key);
  }

  /// Forgets [key] once none of its writes waits, and what its writes
  /// wrote with it.
  void _forgetEmpty(K key) {
    if (_lost[key]?.isEmpty ?? true) {
      _lost.remove(key);
      _wrote.remove(key);
    }
  }
}
