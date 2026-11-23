import 'package:hooks_riverpod/hooks_riverpod.dart';

/// Follows what the server keeps of something, a project's work (S159) or
/// its artifacts (S171), while something reads it, from what it last told,
/// kept in [kept] for the window's life: a view opens on that at once, and
/// the server's snapshot brings what changed, then each change. An error
/// stands only while it has told none: what it told stays meanwhile.
/// Nothing goes to the device's disk.
abstract class KeptFollow<K, T> extends Notifier<AsyncValue<T>> {
  KeptFollow(this.key);

  /// What it follows, as a project's id.
  final K key;

  /// What each followed one last told, by its key, for the window's life.
  Map<K, T> get kept;

  /// What the server tells of it, its snapshot first.
  Stream<T> follow();

  @override
  AsyncValue<T> build() {
    final kept = this.kept;
    final told = follow().listen(
      (value) => state = AsyncData(kept[key] = value),
      onError: (Object error, StackTrace stack) {
        if (!state.hasValue) state = AsyncError(error, stack);
      },
    );
    ref.onDispose(told.cancel);
    return kept.containsKey(key)
        ? AsyncData(kept[key] as T)
        : const AsyncLoading();
  }
}
