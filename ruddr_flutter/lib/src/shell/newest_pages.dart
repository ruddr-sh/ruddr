import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'open_chat.dart';
import 'time.dart';

/// How long after it last ran a chat that isn't working or waiting on you
/// stays active, its newest page kept (chat.md, *An active chat opens at
/// once*).
const activeFor = Duration(hours: 1);

/// How many active chats' pages the phone keeps at most, the most recently
/// kept: fewer than a desktop's, with less memory to spare (L186).
const phonePages = 10;

/// Whether [chat] is active at [now]: working, waiting on you, or run in the
/// last [activeFor], and not archived.
bool activeAt(Chat chat, DateTime now) {
  if (chat.archived) return false;
  if (chat.state == AgentState.working ||
      chat.approvalsReachingYou.isNotEmpty ||
      chat.stopReachesYou) {
    return true;
  }
  final ran = _ranAt(chat);
  return ran != null && now.difference(ran) < activeFor;
}

/// When [chat] last ran: its latest news, or its last turn's end.
DateTime? _ranAt(Chat chat) => switch ((chat.latestAt, chat.turnEndedAt)) {
  (final latest?, final ended?) => latest.isAfter(ended) ? latest : ended,
  (final latest?, null) => latest,
  (null, final ended?) => ended,
  (null, null) => null,
};

/// The newest page of each active chat, as the window keeps it (chat.md,
/// *An active chat opens at once*; L186): fetched as the chat becomes
/// active and as each of its turns ends while it's closed, and while it's
/// open, kept as its thread draws it, from the top of its view down, with
/// where its view stands (L191). Opening one draws it at once, where you
/// left it, then checks with the server. A chat lets its page go once it's
/// quiet for [activeFor], archived, or gone from the list.
class NewestPages {
  NewestPages({this.most});

  /// How many pages it keeps at most, the most recently kept; null for no
  /// bound.
  final int? most;

  final _pages = <ChatId, ThreadPage>{};

  /// The chats active as the list last said.
  final _active = <ChatId>{};

  /// How many times each chat's page was kept, which a fetch on its way
  /// reads to know a thread kept a newer one meanwhile.
  final _kept = <ChatId, int>{};

  /// [chat]'s newest page, when it's active and one is kept.
  ThreadPage? of(ChatId chat) => _pages[chat];

  /// The chats whose pages it keeps.
  Iterable<ChatId> get chats => _pages.keys;

  /// Whether [chat] is active, as the list last said: whether it keeps a
  /// page of it.
  bool keeps(ChatId chat) => _active.contains(chat);

  /// Where [chat]'s view stood as it was left, kept with its page (L191).
  ThreadPlace? placeOf(ChatId chat) =>
      _pages.containsKey(chat) ? _places[chat] : null;

  final _places = <ChatId, ThreadPlace?>{};

  /// Keeps [page] as [chat]'s newest, while [chat] is active, and [place]
  /// as where its view stands, when its thread says; a fetch says none,
  /// and leaves the place kept as it was.
  void keep(ChatId chat, ThreadPage page, {Object? place = _unsaid}) {
    if (!_active.contains(chat)) return;
    _kept[chat] = (_kept[chat] ?? 0) + 1;
    _pages
      ..remove(chat)
      ..[chat] = page;
    if (!identical(place, _unsaid)) _places[chat] = place as ThreadPlace?;
    if (most case final most?) {
      while (_pages.length > most) {
        _places.remove(_pages.keys.first);
        _pages.remove(_pages.keys.first);
      }
    }
  }

  /// Keeps [page], [chat]'s newest as a fetch brought it, after what the
  /// page kept before held above it, from the top of its view (L191),
  /// when the two meet; else in its place.
  void _fetched(ChatId chat, ThreadPage page) {
    final had = _pages[chat];
    final first = page.items.firstOrNull;
    final meets = switch ((had, first)) {
      (final had?, final first?) when page.before != null =>
        had.items.indexWhere((item) => item.id == first.id),
      _ => -1,
    };
    if (had == null || meets <= 0) return keep(chat, page);
    keep(
      chat,
      ThreadPage(
        items: [...had.items.take(meets), ...page.items],
        before: had.before,
        answers: page.answers,
        lead: had.lead,
      ),
    );
  }

  /// Takes [active] as the chats active now: those that left let their
  /// pages go.
  void _activeAre(Set<ChatId> active) {
    _active
      ..clear()
      ..addAll(active);
    _pages.removeWhere((chat, _) => !active.contains(chat));
    _kept.removeWhere((chat, _) => !active.contains(chat));
  }
}

/// How long after the chat list first comes the window starts fetching
/// active chats' pages, leaving the server to what the window opens on
/// first.
const fetchAfter = Duration(seconds: 2);

/// What [NewestPages.keep] takes for a place its caller doesn't say.
const _unsaid = Object();

/// The window's [NewestPages], fed from the chat list: a page is fetched
/// for each chat as it becomes active and as a turn of its ends while it's
/// closed, one at a time, from [fetchAfter] after the list first comes,
/// and let go as it stops being active. The open chat's thread keeps its
/// own. The phone keeps at most [phonePages], about 1 MB, and keeps them
/// through the system's memory warnings, which Android sends on every trip
/// to another app (L191).
final newestPagesProvider = Provider<NewestPages>((ref) {
  final phone = switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };
  final pages = NewestPages(most: phone ? phonePages : null);
  final backend = ref.watch(backendProvider);
  final clock = ref.watch(clockProvider);
  // When each active chat's last turn had ended as its page was last asked
  // for.
  final fetchedAt = <ChatId, DateTime?>{};
  // The chats whose pages wait to be fetched, in order.
  final waiting = <ChatId>{};
  var fetching = false;
  var gone = false;
  var begun = false;
  Timer? start;
  Timer? next;
  List<Chat> chats = const [];

  Future<void> fetchWaiting() async {
    if (fetching || start != null) return;
    fetching = true;
    try {
      while (waiting.isNotEmpty && !gone) {
        final chat = waiting.first;
        waiting.remove(chat);
        // The open chat's thread keeps its own.
        if (!pages.keeps(chat) || ref.read(openChatIdProvider) == chat) {
          continue;
        }
        final kept = pages._kept[chat] ?? 0;
        try {
          final page = await backend.page(chat);
          // A thread that kept its own meanwhile holds a newer one.
          if (!gone && (pages._kept[chat] ?? 0) == kept) {
            pages._fetched(chat, page);
          }
        } on Object {
          // The thread asks for it again as the chat opens.
        }
      }
    } finally {
      fetching = false;
    }
  }

  void sweep() {
    next?.cancel();
    next = null;
    final now = clock.now();
    final active = <ChatId>{};
    DateTime? soonest;
    for (final chat in chats) {
      if (!activeAt(chat, now)) continue;
      active.add(chat.id);
      // One that stays active by its last run alone leaves an hour after.
      if (chat.state != AgentState.working &&
          chat.approvalsReachingYou.isEmpty &&
          !chat.stopReachesYou) {
        final leaves = _ranAt(chat)!.add(activeFor);
        if (soonest == null || leaves.isBefore(soonest)) soonest = leaves;
      }
    }
    pages._activeAre(active);
    fetchedAt.removeWhere((chat, _) => !active.contains(chat));
    waiting.removeWhere((chat) => !active.contains(chat));
    final open = ref.read(openChatIdProvider);
    for (final chat in chats) {
      if (!active.contains(chat.id)) continue;
      // The open chat's thread keeps its own as it draws it, and left, it
      // is fetched again only once a turn of its ends.
      if (chat.id == open) {
        fetchedAt[chat.id] = chat.turnEndedAt;
        continue;
      }
      // As it becomes active, and as each of its turns ends while closed.
      if (!fetchedAt.containsKey(chat.id) ||
          fetchedAt[chat.id] != chat.turnEndedAt) {
        fetchedAt[chat.id] = chat.turnEndedAt;
        waiting.add(chat.id);
      }
    }
    unawaited(fetchWaiting());
    if (soonest case final at?) {
      next = Timer(at.difference(now), sweep);
    }
  }

  ref.listen(chatsProvider, (_, listed) {
    if (listed.value case final value?) {
      if (!begun) {
        begun = true;
        start = Timer(fetchAfter, () {
          start = null;
          unawaited(fetchWaiting());
        });
      }
      chats = value;
      sweep();
    }
  }, fireImmediately: true);
  // A chat that opens is its thread's to keep from then on.
  ref.listen(openChatIdProvider, (_, open) {
    if (open == null) return;
    waiting.remove(open);
    for (final chat in chats) {
      if (chat.id == open && pages.keeps(open)) {
        fetchedAt[open] = chat.turnEndedAt;
      }
    }
  });
  ref.onDispose(() {
    gone = true;
    start?.cancel();
    next?.cancel();
  });
  return pages;
});
