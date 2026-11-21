import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/thread.dart';
import 'open_chat.dart';
import 'thread_state.dart';

/// How many chats' pages the phone keeps at most, the first in the list:
/// fewer than a desktop's, with less memory to spare (L186).
const phonePages = 10;

/// How many of the chats opened last the window keeps whole, on the
/// desktop and on the phone (L194).
const keptOnDesktop = 30;
const keptOnPhone = phonePages;

/// Whether the app runs on a phone's system, which keeps less.
bool get _onPhone => switch (defaultTargetPlatform) {
  TargetPlatform.android || TargetPlatform.iOS => true,
  _ => false,
};

/// The chats the window keeps whole, the one opened last last (L194): the
/// [keptOnDesktop] opened last, or [keptOnPhone] on the phone, but those
/// archived or gone from the list. Each one's thread stays as it was left,
/// with all it read, where its view stood, and its stream, which keeps it
/// up with what comes while it's away ([threadProvider]).
final keptChatsProvider = NotifierProvider<KeptChats, List<ChatId>>(
  KeptChats.new,
);

class KeptChats extends Notifier<List<ChatId>> {
  @override
  List<ChatId> build() {
    final most = _onPhone ? keptOnPhone : keptOnDesktop;
    ref.listen(openChatIdProvider, (_, open) {
      if (open == null) return;
      final kept = [
        for (final chat in state)
          if (chat != open) chat,
        open,
      ];
      state = kept.length > most ? kept.sublist(kept.length - most) : kept;
    });
    ref.listen(chatsProvider, (_, listed) {
      final chats = listed.value;
      if (chats == null) return;
      final stays = {
        for (final chat in chats)
          if (!chat.archived) chat.id,
      };
      if (state.every(stays.contains)) return;
      state = [
        for (final chat in state)
          if (stays.contains(chat)) chat,
      ];
    });
    return [?ref.read(openChatIdProvider)];
  }
}

/// The newest page of each chat in the list, as the window keeps it
/// (chat.md, *An active chat opens at once*; L186, L194): read ahead as the
/// chat comes into the list and as each of its turns ends while it's
/// closed, with the pages before it to where its turn began when it doesn't
/// say where its turns stand (K2), and while it's open, kept as its thread
/// draws it, from the top of its view down, with where its view stands
/// (L191). Opening one draws it at once, where you left it, then checks
/// with the server. A chat lets its page go once it's archived or gone from
/// the list.
class NewestPages {
  NewestPages({this.most});

  /// How many chats' pages it keeps at most, the first in the list; null
  /// for no bound.
  final int? most;

  final _pages = <ChatId, ThreadPage>{};

  /// The chats it keeps pages of, as the list last said.
  final _listed = <ChatId>{};

  /// How many times each chat's page was kept, which a fetch on its way
  /// reads to know a thread kept a newer one meanwhile.
  final _kept = <ChatId, int>{};

  /// How many pages read back before each chat's newest told no turn's
  /// start, when that's what it holds (K2).
  final _withoutStart = <ChatId, int>{};

  /// [chat]'s newest page, when one is kept.
  ThreadPage? of(ChatId chat) => _pages[chat];

  /// How many of the pages [chat]'s kept page holds, read back from its
  /// newest, told no turn's start ([Thread.pagesWithoutStart]).
  int withoutStartOf(ChatId chat) =>
      _pages.containsKey(chat) ? _withoutStart[chat] ?? 0 : 0;

  /// The chats whose pages it keeps.
  Iterable<ChatId> get chats => _pages.keys;

  /// Whether [chat] is one it keeps a page of, as the list last said.
  bool keeps(ChatId chat) => _listed.contains(chat);

  /// Where [chat]'s view stood as it was left, kept with its page (L191).
  ThreadPlace? placeOf(ChatId chat) =>
      _pages.containsKey(chat) ? _places[chat] : null;

  final _places = <ChatId, ThreadPlace?>{};

  /// Keeps [page] as [chat]'s newest, while it [keeps] it, and [place] as
  /// where its view stands, when its thread says; a fetch says none, and
  /// leaves the place kept as it was.
  void keep(ChatId chat, ThreadPage page, {Object? place = _unsaid}) =>
      _keep(chat, page, place: place);

  void _keep(
    ChatId chat,
    ThreadPage page, {
    Object? place = _unsaid,
    int withoutStart = 0,
  }) {
    if (!_listed.contains(chat)) return;
    _kept[chat] = (_kept[chat] ?? 0) + 1;
    _pages[chat] = page;
    _withoutStart[chat] = withoutStart;
    if (!identical(place, _unsaid)) _places[chat] = place as ThreadPlace?;
  }

  /// Keeps [page], [chat]'s newest as a fetch brought it, after what the
  /// page kept before held above it, from the top of its view (L191),
  /// when the two meet; else in its place. [withoutStart] of the pages it
  /// read back told no turn's start.
  void _fetched(ChatId chat, ThreadPage page, {int withoutStart = 0}) {
    final had = _pages[chat];
    final first = page.items.firstOrNull;
    final meets = switch ((had, first)) {
      (final had?, final first?) when page.before != null =>
        had.items.indexWhere((item) => item.id == first.id),
      _ => -1,
    };
    if (had == null || meets <= 0) {
      return _keep(chat, page, withoutStart: withoutStart);
    }
    _keep(
      chat,
      ThreadPage(
        items: [...had.items.take(meets), ...page.items],
        before: had.before,
        answers: page.answers,
        lead: had.lead,
      ),
      withoutStart: _withoutStart[chat] ?? 0,
    );
  }

  /// Takes [listed] as the chats it keeps pages of now: those that left
  /// let their pages go.
  void _listedAre(Set<ChatId> listed) {
    _listed
      ..clear()
      ..addAll(listed);
    _pages.removeWhere((chat, _) => !listed.contains(chat));
    _kept.removeWhere((chat, _) => !listed.contains(chat));
    _withoutStart.removeWhere((chat, _) => !listed.contains(chat));
    _places.removeWhere((chat, _) => !listed.contains(chat));
  }
}

/// How long after the chat list first comes the window starts reading
/// chats' pages ahead, leaving the server to what the window opens on
/// first.
const fetchAfter = Duration(seconds: 2);

/// What [NewestPages.keep] takes for a place its caller doesn't say.
const _unsaid = Object();

/// [chat]'s newest page from [backend], and the pages before it to where
/// its turn began, as one, when it doesn't say where its turns stand: what
/// its first item's turn holds waits undrawn for that start (K2), so it's
/// read ahead too. Up to [startPages] pages back that tell no turn's start,
/// as many as the thread reads before it draws what it holds as yours; and
/// how many pages in a row it holds that tell none, as the thread counts
/// them ([Thread.pagesWithoutStart]).
Future<(ThreadPage, int)> _readAhead(Backend backend, ChatId chat) async {
  var page = await backend.page(chat);
  var withoutStart = turnStartIn(page.items) == null ? 1 : 0;
  bool waits(ThreadPage page) =>
      page.lead == null &&
      page.before != null &&
      (turnStartIn(page.items) ?? 1) > 0;
  while (waits(page) && withoutStart < startPages) {
    final older = await backend.page(chat, before: page.before);
    final tells = turnStartIn(older.items) != null;
    page = ThreadPage(
      items: [...older.items, ...page.items],
      before: older.before,
      answers: {...older.answers, ...page.answers},
      lead: switch ((older.lead, page.lead)) {
        (final lead?, final newer?) => PageLead(
          yours: lead.yours,
          turnEnded: lead.turnEnded,
          yourCalls: {...lead.yourCalls, ...newer.yourCalls},
        ),
        (final lead, _) => lead,
      },
    );
    if (tells || older.lead != null) return (page, 0);
    withoutStart++;
  }
  return (page, page.lead == null ? withoutStart : 0);
}

/// The window's [NewestPages], fed from the chat list: each chat's page is
/// read ahead as it comes into the list and as a turn of its ends while
/// it's closed, one at a time, the newest news first, from [fetchAfter]
/// after the list first comes, and let go as it leaves the list or is
/// archived (L194). A chat whose thread the window holds, as the one open
/// and those it keeps whole ([keptChatsProvider]), keeps its own. The phone
/// keeps the first [phonePages] in the list, about 1 MB, and keeps them
/// through the system's memory warnings, which Android sends on every trip
/// to another app (L191).
final newestPagesProvider = Provider<NewestPages>((ref) {
  final pages = NewestPages(most: _onPhone ? phonePages : null);
  final backend = ref.watch(backendProvider);
  // When each listed chat's last turn had ended as its page was last asked
  // for.
  final fetchedAt = <ChatId, DateTime?>{};
  // The chats whose pages wait to be fetched, in order.
  final waiting = <ChatId>{};
  var fetching = false;
  var gone = false;
  var begun = false;
  Timer? start;
  List<Chat> chats = const [];

  /// Whether the window holds [chat]'s thread, which keeps its own.
  bool held(ChatId chat) =>
      ref.read(openChatIdProvider) == chat ||
      ref.read(threadProvider(chat).exists);

  Future<void> fetchWaiting() async {
    if (fetching || start != null) return;
    fetching = true;
    try {
      while (waiting.isNotEmpty && !gone) {
        final chat = waiting.first;
        waiting.remove(chat);
        if (!pages.keeps(chat) || held(chat)) continue;
        final kept = pages._kept[chat] ?? 0;
        try {
          final (page, withoutStart) = await _readAhead(backend, chat);
          // A thread that kept its own meanwhile holds a newer one.
          if (!gone && (pages._kept[chat] ?? 0) == kept && !held(chat)) {
            pages._fetched(chat, page, withoutStart: withoutStart);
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
    final listed = <ChatId>[
      for (final chat in chats)
        if (!chat.archived) chat.id,
    ];
    final keeps = {...listed.take(pages.most ?? listed.length)};
    pages._listedAre(keeps);
    fetchedAt.removeWhere((chat, _) => !keeps.contains(chat));
    waiting.removeWhere((chat) => !keeps.contains(chat));
    for (final chat in chats) {
      if (!keeps.contains(chat.id)) continue;
      // The thread the window holds keeps its own as it draws it, and
      // once it goes, it is fetched again only once a turn of its ends.
      if (held(chat.id)) {
        fetchedAt[chat.id] = chat.turnEndedAt;
        continue;
      }
      // As it comes into the list, and as each of its turns ends while
      // closed.
      if (!fetchedAt.containsKey(chat.id) ||
          fetchedAt[chat.id] != chat.turnEndedAt) {
        fetchedAt[chat.id] = chat.turnEndedAt;
        waiting.add(chat.id);
      }
    }
    unawaited(fetchWaiting());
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
  });
  return pages;
});
