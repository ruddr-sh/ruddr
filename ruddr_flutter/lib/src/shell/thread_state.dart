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
    this.fromQueue = const {},
    this.taken = const {},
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

  /// The queued message that each message the agent took was, by id: it is
  /// drawn where that one was, and doesn't open in again.
  final Map<String, String> fromQueue;

  /// The queued messages the agent took whose message hasn't come yet, by id,
  /// with their text, the oldest first: it can come in a later change.
  final Map<String, String> taken;

  Thread copyWith({
    List<ThreadItem>? items,
    Set<String>? arrived,
    bool? loaded,
    bool? atStart,
    bool? loadingOlder,
    int? pages,
    Map<String, String>? fromQueue,
    Map<String, String>? taken,
  }) => Thread(
    items: items ?? this.items,
    arrived: arrived ?? this.arrived,
    loaded: loaded ?? this.loaded,
    atStart: atStart ?? this.atStart,
    loadingOlder: loadingOlder ?? this.loadingOlder,
    pages: pages ?? this.pages,
    fromQueue: fromQueue ?? this.fromQueue,
    taken: taken ?? this.taken,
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

  void _arrive(ThreadChange change) {
    final gone = change.gone.toSet();
    // The queued messages that went, which come again where the agent took
    // them, in this change or a later one.
    final taken = <String, String>{
      ...state.taken,
      for (final item in state.items)
        if (item case YourMessage(
          queued: true,
          :final id,
          :final text,
        ) when gone.contains(id))
          id: text,
    };
    // A queued message the agent took stays queued until its message comes,
    // which then takes its place.
    final next = [
      for (final item in state.items)
        if (!gone.contains(item.id) || taken.containsKey(item.id)) item,
    ];
    final arrived = {...state.arrived};
    final fromQueue = {...state.fromQueue};
    for (final item in change.items) {
      final at = next.indexWhere((old) => old.id == item.id);
      if (at >= 0) {
        next[at] = item;
        continue;
      }
      next.add(item);
      final took = switch (item) {
        YourMessage(queued: false, :final text) =>
          taken.entries.where((queued) => queued.value == text).firstOrNull,
        _ => null,
      };
      if (took != null) {
        taken.remove(took.key);
        next.removeWhere((old) => old.id == took.key);
        fromQueue[item.id] = took.key;
      } else if (state.loaded) {
        arrived.add(item.id);
      }
    }
    state = state.copyWith(
      items: next,
      arrived: arrived,
      fromQueue: fromQueue,
      taken: taken,
    );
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

/// The queued messages whose chat's stop key was pressed, by chat. Interrupt
/// and send presses it once while they wait (SPEC §9.6): a second Esc would
/// open Claude's rewind. It holds while the chat is closed, too.
final interruptsProvider =
    NotifierProvider<Interrupts, Map<ChatId, Set<String>>>(Interrupts.new);

class Interrupts extends Notifier<Map<ChatId, Set<String>>> {
  @override
  Map<ChatId, Set<String>> build() => const {};

  /// Takes a press of [chat]'s stop key for the messages [waiting]: false
  /// when it was already pressed for one of them.
  bool press(ChatId chat, Set<String> waiting) {
    if (waiting.any((state[chat] ?? const {}).contains)) return false;
    state = {...state, chat: waiting};
    return true;
  }

  /// Gives [chat]'s press back, as when pressing failed.
  void release(ChatId chat) => state = {...state}..remove(chat);
}
