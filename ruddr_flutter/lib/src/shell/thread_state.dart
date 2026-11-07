import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';

/// A chat's thread as the window holds it: the items read so far, the oldest
/// first, and which of them arrived while it was open.
@immutable
class Thread {
  const Thread({
    this.items = const [],
    this.arrived = const {},
    this.loaded = false,
    this.atStart = false,
    this.loadingOlder = false,
    this.pages = 0,
  });

  final List<ThreadItem> items;

  /// The ids of the items that arrived after the newest page, which open in
  /// at the end.
  final Set<String> arrived;

  /// Whether the newest page is in.
  final bool loaded;

  /// Whether the items reach back to the chat's start.
  final bool atStart;

  final bool loadingOlder;

  /// How many pages were read. Each moves reading on, even one that brought
  /// nothing new.
  final int pages;

  Thread copyWith({
    List<ThreadItem>? items,
    Set<String>? arrived,
    bool? loaded,
    bool? atStart,
    bool? loadingOlder,
    int? pages,
  }) => Thread(
    items: items ?? this.items,
    arrived: arrived ?? this.arrived,
    loaded: loaded ?? this.loaded,
    atStart: atStart ?? this.atStart,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    pages: pages ?? this.pages,
  );
}

/// The thread of each open chat: its newest page, then what arrives live,
/// and older pages as you scroll up to them (SPEC §12.4).
final threadProvider = NotifierProvider.autoDispose
    .family<ThreadNotifier, Thread, ChatId>(ThreadNotifier.new);

class ThreadNotifier extends Notifier<Thread> {
  ThreadNotifier(this.chat);

  final ChatId chat;

  /// Where the page before the oldest read ends.
  String? _before;

  @override
  Thread build() {
    final backend = ref.watch(backendProvider);
    final live = backend.watchThread(chat).listen(_arrive);
    ref.onDispose(live.cancel);
    unawaited(_loadNewest(backend));
    return const Thread();
  }

  Future<void> _loadNewest(Backend backend) async {
    final page = await backend.page(chat);
    if (!ref.mounted) return;
    _before = page.before;
    // What arrived while the page loaded is newer than it, or a newer take
    // on one of its items.
    final arrived = {for (final item in state.items) item.id: item};
    state = state.copyWith(
      items: [
        for (final item in _once(page.items)) arrived.remove(item.id) ?? item,
        ...arrived.values,
      ],
      loaded: true,
      atStart: page.before == null,
      pages: state.pages + 1,
    );
  }

  /// [items] with each id once (SPEC §12.4): where it first comes, as it
  /// last comes.
  static Iterable<ThreadItem> _once(List<ThreadItem> items) =>
      {for (final item in items) item.id: item}.values;

  void _arrive(List<ThreadItem> items) {
    final next = [...state.items];
    final arrived = {...state.arrived};
    for (final item in items) {
      final at = next.indexWhere((old) => old.id == item.id);
      if (at >= 0) {
        next[at] = item;
      } else {
        next.add(item);
        if (state.loaded) arrived.add(item.id);
      }
    }
    state = state.copyWith(items: next, arrived: arrived);
  }

  /// Reads the page before the oldest item, unless the thread reaches the
  /// chat's start or a page is on its way. One that fails is read again the
  /// next time.
  Future<void> loadOlder() async {
    if (!state.loaded || state.atStart || state.loadingOlder) return;
    state = state.copyWith(loadingOlder: true);
    final ThreadPage page;
    try {
      page = await ref.read(backendProvider).page(chat, before: _before);
    } catch (_) {
      if (ref.mounted) state = state.copyWith(loadingOlder: false);
      rethrow;
    }
    if (!ref.mounted) return;
    _before = page.before;
    final known = {for (final item in state.items) item.id};
    state = state.copyWith(
      items: [
        for (final item in _once(page.items))
          if (!known.contains(item.id)) item,
        ...state.items,
      ],
      atStart: page.before == null,
      loadingOlder: false,
      pages: state.pages + 1,
    );
  }
}
