import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Follows what the server keeps of something, a project's work (S159),
/// its artifacts (S171), a page's view or a decision's (S527), while
/// something reads it, from what it last told, kept in [kept] for the
/// window's life: a view opens on that at once, and the server's snapshot
/// brings what changed, then each change. An error stands only while it
/// has told none that [ended]: what it told stays meanwhile, unless it was
/// a reading still going on, which the error ends. Nothing goes to the
/// device's disk from here: a phone keeps what was told of the open decisions
/// you opened on it (`Backend.decisionsKept`; A619).
abstract class KeptFollow<K, T> extends Notifier<AsyncValue<T>> {
  KeptFollow(this.key);

  /// What it follows, as a project's id.
  final K key;

  /// What each followed one last told, by its key, for the window's life.
  Map<K, T> get kept;

  /// What the server tells of it, its snapshot first.
  Stream<T> follow();

  /// Whether [value], told, is the reading's end, rather than what it has
  /// read so far, as a project's pull requests told before their `read`
  /// (S159): an error after one that didn't end stands, so that the view
  /// says its reading failed rather than waiting on it.
  bool ended(T value) => true;

  /// What [key]'s own is of now, where that moves under the same key, as a
  /// project's issues are its repository's (A493): as it moves, what was
  /// told of the other is none of it, and it's told anew ([told]), [kept]
  /// being its own too. None for what never moves so.
  Object? get of => null;
  Object? _of;

  /// Whether the server has told it since it opened: false while what it
  /// holds is what it kept from before, or nothing yet; a watch opened
  /// again as what it reads moves, such as a page's new version, keeps it.
  /// What a view does once as it opens, on what the server holds now,
  /// waits for it, as a version that came while you were away fades in
  /// (L260); what it draws doesn't (loading.md, *What it read rises in as
  /// the face goes*). Its first telling tells whoever listens, even one
  /// equal to what it kept.
  bool get told => _told;
  var _told = false;

  /// Whether it was built again, as what it reads moved, since whoever
  /// listens last heard it: they hear it, what it last told standing while
  /// the server tells it again, as a stream's provider read again does.
  var _again = false;
  var _built = false;

  /// Try again, after a reading that failed: it's read anew, nothing kept
  /// of that one standing meanwhile.
  void readAgain() {
    kept.remove(key);
    ref.invalidateSelf();
  }

  @override
  AsyncValue<T> build() {
    _again = _built;
    final of = this.of;
    if (_built && of != _of) _told = false;
    _of = of;
    _built = true;
    final kept = this.kept;
    final told = follow().listen(
      (value) {
        final first = !_told;
        _told = true;
        final now = AsyncData<T>(kept[key] = value);
        if (first && now == state) {
          ref.notifyListeners();
        } else {
          state = now;
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!state.hasValue || !ended(state.requireValue)) {
          state = AsyncError(error, stack);
        }
      },
    );
    ref.onDispose(told.cancel);
    return kept.containsKey(key)
        ? AsyncData(kept[key] as T)
        : const AsyncLoading();
  }

  @override
  bool updateShouldNotify(AsyncValue<T> previous, AsyncValue<T> next) {
    final again = _again;
    _again = false;
    return again || previous != next;
  }
}
