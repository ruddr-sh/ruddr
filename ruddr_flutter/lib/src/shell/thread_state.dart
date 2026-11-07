import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'time.dart';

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
    // The chat's Allow?s and its agent's stops are the window's own pieces
    // of the thread, kept as long as the window is.
    ref.listen(
      attentionsProvider.select((all) => all[chat] ?? const <ThreadItem>[]),
      (_, pieces) => _attend(pieces),
    );
    unawaited(_loadNewest(backend));
    return Thread(
      items: _place(const [], ref.read(attentionsProvider)[chat] ?? const []),
    );
  }

  /// [items] with the window's own [pieces] in place of those they had, each
  /// where its time puts it.
  static List<ThreadItem> _place(
    List<ThreadItem> items,
    List<ThreadItem> pieces,
  ) {
    final placed = <ThreadItem>[];
    final waiting = [...pieces]..sort((a, b) => a.at.compareTo(b.at));
    var next = 0;
    for (final item in items) {
      if (item is Asked || item is Stopped) continue;
      while (next < waiting.length && waiting[next].at.isBefore(item.at)) {
        placed.add(waiting[next++]);
      }
      placed.add(item);
    }
    return [...placed, ...waiting.skip(next)];
  }

  /// Takes the chat's pieces as they changed: each that came opens in, once
  /// the newest page is in.
  void _attend(List<ThreadItem> pieces) {
    final known = {for (final item in state.items) item.id};
    state = state.copyWith(
      items: _place(state.items, pieces),
      arrived: {
        ...state.arrived,
        if (state.loaded)
          for (final piece in pieces)
            if (!known.contains(piece.id)) piece.id,
      },
    );
  }

  Future<void> _loadNewest(Backend backend) async {
    final page = await backend.page(chat);
    if (!ref.mounted) return;
    _before = page.before;
    // What arrived while the page loaded is newer than it, or a newer take
    // on one of its items.
    final arrived = {for (final item in state.items) item.id: item};
    state = state.copyWith(
      items: _place([
        for (final item in _once(page.items)) arrived.remove(item.id) ?? item,
        ...arrived.values,
      ], ref.read(attentionsProvider)[chat] ?? const []),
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
      items: _place([
        for (final item in _once(page.items))
          if (!known.contains(item.id)) item,
        ...state.items,
      ], ref.read(attentionsProvider)[chat] ?? const []),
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

/// The Allow?s answered from this window, each by its chat and its id. An
/// answer goes once (SPEC §10): it holds from the press on, before the
/// server has it, and while its card is built again, as you come back to
/// its chat or from its screen. Only one that failed is given back.
final answersProvider = NotifierProvider<Answers, Set<(ChatId, String)>>(
  Answers.new,
);

class Answers extends Notifier<Set<(ChatId, String)>> {
  @override
  Set<(ChatId, String)> build() => const {};

  /// Takes an answer to [chat]'s Allow? [approval]: false when it has one.
  bool take(ChatId chat, String approval) {
    if (state.contains((chat, approval))) return false;
    state = {...state, (chat, approval)};
    return true;
  }

  /// Gives back the answer to [chat]'s Allow? [approval], as when answering
  /// failed.
  void release(ChatId chat, String approval) =>
      state = {...state}..remove((chat, approval));
}

/// The window's own pieces of each chat's thread: its Allow?s and its
/// agent's stops, which the transcript doesn't hold (SPEC §10). Each lasts as
/// long as the window, and one that went stays, as gone, so a chat you come
/// back to still shows them.
final attentionsProvider =
    NotifierProvider<Attentions, Map<ChatId, List<ThreadItem>>>(Attentions.new);

class Attentions extends Notifier<Map<ChatId, List<ThreadItem>>> {
  /// The id of the stop each chat's agent is in, while it lasts.
  final _stops = <ChatId, String>{};

  /// How many stops were drawn, which numbers the next.
  var _made = 0;

  @override
  Map<ChatId, List<ThreadItem>> build() {
    ref.listen(chatsProvider, (_, chats) {
      if (chats.value case final chats?) state = _attend(state, chats);
    });
    return switch (ref.read(chatsProvider).value) {
      final chats? => _attend(const {}, chats),
      null => const {},
    };
  }

  /// [pieces] with [chats]' Allow?s and stops as they are now.
  Map<ChatId, List<ThreadItem>> _attend(
    Map<ChatId, List<ThreadItem>> pieces,
    List<Chat> chats,
  ) => {
    for (final chat in chats)
      if (_piecesOf(pieces[chat.id] ?? const [], chat) case final next
          when next.isNotEmpty)
        // A chat whose pieces stay as they were keeps them, so that its
        // thread hears of no change.
        chat.id: _same(pieces[chat.id], next) ? pieces[chat.id]! : next,
  };

  /// Whether [was] and [next] draw the same pieces.
  static bool _same(List<ThreadItem>? was, List<ThreadItem> next) {
    if (was == null || was.length != next.length) return false;
    for (var index = 0; index < next.length; index++) {
      if (_drawn(was[index]) != _drawn(next[index])) return false;
    }
    return true;
  }

  /// What a piece draws, as a value to compare.
  static Object _drawn(ThreadItem piece) => switch (piece) {
    Asked(:final approval, :final went, :final unansweredSince) => (
      approval.id,
      approval.kind,
      approval.tool,
      approval.summary,
      approval.screen,
      approval.requestedAt,
      went,
      unansweredSince,
    ),
    Stopped(:final id, :final at, :final stop, :final screen, :final went) => (
      id,
      at,
      stop,
      screen,
      went,
    ),
    _ => piece.id,
  };

  /// [items], [chat]'s pieces so far, with its Allow?s and stop as they are
  /// now: each one that came follows the rest, and each one that went stays,
  /// as gone.
  List<ThreadItem> _piecesOf(List<ThreadItem> items, Chat chat) {
    final now = ref.read(clockProvider).now();
    final asked = {
      for (final approval in chat.approvals) approval.id: approval,
    };
    // Claude's own dialog stands for the stop it caused.
    final stopped = chat.stopNeedsYou;
    final stop = _stops[chat.id];
    final next = [
      for (final item in items)
        switch (item) {
          Asked(went: false, :final approval, :final unansweredSince) =>
            switch (asked.remove(approval.id)) {
              final asking? => Asked(asking, unansweredSince: unansweredSince),
              null => Asked(
                approval,
                wentAt: now,
                unansweredSince: unansweredSince,
              ),
            },
          Stopped(went: false) when item.id == stop =>
            stopped
                ? Stopped(
                    id: item.id,
                    at: item.at,
                    stop: chat.stop ?? AgentStop.error,
                    screen: chat.attention,
                  )
                : Stopped(
                    id: item.id,
                    at: item.at,
                    stop: item.stop,
                    screen: item.screen,
                    went: true,
                  ),
          _ => item,
        },
    ];
    if (!stopped) _stops.remove(chat.id);
    for (final approval in asked.values) {
      next.add(
        Asked(
          approval,
          unansweredSince: approval.kind == ApprovalKind.dialog
              ? _unansweredSince(chat.id, next, now)
              : null,
        ),
      );
    }
    if (stopped && !_stops.containsKey(chat.id)) {
      final id = 'stop:${_made++}';
      _stops[chat.id] = id;
      next.add(
        Stopped(
          id: id,
          at: chat.since ?? now,
          stop: chat.stop ?? AgentStop.error,
          screen: chat.attention,
        ),
      );
    }
    return next;
  }

  /// When the hook's Allow? that Claude's own dialog follows was asked: the
  /// chat's latest, which went within the minute before with no answer from
  /// you, as the hook gives up and Claude shows its dialog (SPEC §10,
  /// *Timeout*). Null when there is none, or when you answered it: a dialog
  /// after your answer is an ask of its own.
  DateTime? _unansweredSince(
    ChatId chat,
    List<ThreadItem> pieces,
    DateTime now,
  ) {
    final hook = pieces.reversed
        .whereType<Asked>()
        .where((piece) => piece.approval.kind == ApprovalKind.hook)
        .firstOrNull;
    final wentAt = hook?.wentAt;
    if (hook == null || wentAt == null) return null;
    if (ref.read(answersProvider).contains((chat, hook.approval.id))) {
      return null;
    }
    if (now.difference(wentAt) > const Duration(minutes: 1)) return null;
    return hook.approval.requestedAt;
  }
}
