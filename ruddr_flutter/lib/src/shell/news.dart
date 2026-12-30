import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals, setEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/call_words.dart' show conversationNamed;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../widgets/avatar.dart' show AvatarMark;
import 'calls.dart' show appInSightProvider;
import 'chat_models.dart' show chatCurrentProvider;
import 'in_turn.dart' show Opens;
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'team.dart';
import 'threads_open.dart' show useOpenThread;

// What's news that needs you (round 2 of design page 2, rlist): the list's
// dot on a chat, its one dot (needs-you/p2 E, n19): what still waits shows
// in its counts.

/// The chat the chat area holds, while it holds one: a new chat once its
/// chat started, and none while a project's view shows over the chat it
/// leaves open.
final selectedChatProvider = Provider<ChatId?>((ref) {
  if (ref.watch(openPageProvider) != null) return null;
  if (ref.watch(newChatProvider) case final draft?) return draft.started;
  return ref.watch(openChatIdProvider);
});

/// The chats whose threads are on screen, as [SeesChat] tells them, the
/// latest last.
final chatsOnScreenProvider = NotifierProvider<ChatsOnScreen, List<ChatId>>(
  ChatsOnScreen.new,
);

class ChatsOnScreen extends Notifier<List<ChatId>> {
  @override
  List<ChatId> build() => const [];

  /// [chat]'s thread came on screen.
  void show(ChatId chat) {
    if (!ref.mounted) return;
    state = [...state, chat];
  }

  /// [chat]'s thread left the screen.
  void hide(ChatId chat) {
    if (!ref.mounted) return;
    final at = state.lastIndexOf(chat);
    if (at < 0) return;
    state = [...state]..removeAt(at);
  }
}

/// The chat you see (round 2 of design page 2, rlist 4 and 5; A67b's
/// review): the chat area's, only while its thread is on screen, with you
/// in front ([appInSightProvider]: a window that has the focus, with you at
/// the PC, or a phone in front), and neither covered, as by a decision or a
/// page over it, nor under another screen.
final shownChatProvider = Provider<ChatId?>(
  (ref) => _shownOf(
    ref.watch(selectedChatProvider),
    inSight: ref.watch(appInSightProvider),
    onScreen: ref.watch(chatsOnScreenProvider),
  ),
);

/// [selected], while the app is [inSight] and its thread [onScreen].
ChatId? _shownOf(
  ChatId? selected, {
  required bool inSight,
  required List<ChatId> onScreen,
}) => selected != null && inSight && onScreen.contains(selected)
    ? selected
    : null;

/// Whether what stands over a chat's thread covers it, as the views that
/// can say: the window's body, while a decision or a page has the whole
/// window or the chat's place, and the phone's stack, while a screen of its
/// own stands over the chat, as its agent's, a page, its pages or a
/// decision (A67b's review: named, not read from a route's opacity).
class ThreadCover extends InheritedWidget {
  const ThreadCover({super.key, required this.covered, required super.child});

  final bool covered;

  /// Whether [context]'s thread is covered.
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThreadCover>()?.covered ??
      false;

  @override
  bool updateShouldNotify(ThreadCover oldWidget) =>
      covered != oldWidget.covered;
}

/// Tells [chatsOnScreenProvider] that [chat]'s thread, [child], is on screen
/// while it is: while nothing covers it ([ThreadCover]), and once all of it
/// is there as it opens ([Opens]), never in one you left before. Whether the
/// app is in sight at all is [appInSightProvider]'s. Its calls go by the same
/// ([useOpenThread]; A674), and from the moment you leave it by none: one you
/// left stays built, out of sight (A131, A181), nothing over it to say so but
/// that the chat area holds another ([selectedChatProvider]).
class SeesChat extends HookConsumerWidget {
  const SeesChat({super.key, required this.chat, required this.child});

  /// The chat, or null for a new chat whose agent hasn't started.
  final ChatId? chat;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = this.chat;
    final shows = useValueListenable(Opens.showsOf(context));
    final onScreen = chat != null && shows && !ThreadCover.of(context);
    final screen = ref.read(chatsOnScreenProvider.notifier);
    useEffect(() {
      if (!onScreen) return null;
      // After the tree builds, which no provider changes in.
      scheduleMicrotask(() => screen.show(chat));
      return () => scheduleMicrotask(() => screen.hide(chat));
    }, [onScreen, chat]);
    final open =
        onScreen &&
        ref.watch(selectedChatProvider.select((selected) => selected == chat));
    useOpenThread(
      ref,
      open ? conversationNamed(chat.value) : null,
      drawn: open && ref.watch(chatCurrentProvider(chat)),
      holds: () =>
          ref.read(selectedChatProvider) == chat &&
          ref.read(chatCurrentProvider(chat!)),
    );
    return child;
  }
}

/// Tells the server you see a chat as it shows, as it stops showing (S82's
/// chats.seen), and as each news of its team comes while it shows, so that
/// its row's seenAt, on every device, is when you last saw it: news you
/// were there to read dots it on none of them (round 2, rback 2, "Its chat
/// gets the dot if it isn't open"; A512). That news is what [newsIn] would
/// mark here if the chat weren't the one shown, told once each, never its
/// agent's lines. The first two say which (S520): the server reads a chat
/// that shows first as it starts, which news moves nothing of. A call that
/// doesn't go is let go: the next one tells it, as the one that says what
/// shows once the server is back in reach. Each says the latest news the
/// window had of the chat's team as it went ([_latestForYou]), so that what
/// comes while it's on its way is news still (S830). What comes while a chat
/// shows with nobody there ([AppInSight.attended]) is news too, until you
/// are (S838).
///
/// Nothing of a chat is seen before it's drawn, whichever way it comes: one
/// that shows is told once its messages are as the server has them
/// ([chatCurrentProvider]), and what its row tells of it while they aren't, as
/// after a drop, is seen once they are again (A619).
final chatSeenProvider = Provider<void>((ref) {
  final attended = ref.watch(appInSightProvider.notifier).attended;
  // The latest news of the chat the server last heard you see that you were
  // there for, its messages drawn.
  DateTime? read;
  Future<void> see(ChatId id, {bool? shows}) async {
    final upTo = read;
    try {
      await ref.read(backendProvider).seeChat(id, shows: shows, upTo: upTo);
    } on Object catch (error, stack) {
      debugPrint('chats.seen for $id: $error\n$stack');
    }
  }

  // What the server last heard you see, and when the latest of the news it
  // heard you saw there came: a row told again before the server's echo, or
  // from a server whose clock is ahead of this device's, still holds that
  // news. Whether you're in front is told at once, though no frame comes,
  // as in the background, where what depends on it waits for one.
  ChatId? told;
  DateTime? toldNews;
  void tell({bool? inSight}) {
    final showing = _shownOf(
      ref.read(selectedChatProvider),
      inSight: inSight ?? ref.read(appInSightProvider),
      onScreen: ref.read(chatsOnScreenProvider),
    );
    if (told case final shown? when shown != showing) {
      told = null;
      unawaited(see(shown, shows: false));
    }
    if (showing == null || !ref.read(chatCurrentProvider(showing))) return;
    final chats = ref.read(chatsProvider).value;
    final there = attended.value;
    final news = there
        ? _latestNewsOf(showing, chats, ref.read(decisionsProvider).value)
        : null;
    if (told == null) {
      told = showing;
      toldNews = news;
      read = there ? _latestForYou(showing, chats) : _noNews;
      unawaited(see(showing, shows: true));
    } else if (there) {
      read = _latestForYou(showing, chats);
      if (news != null && (toldNews?.isBefore(news) ?? true)) {
        toldNews = news;
        unawaited(see(showing));
      }
    }
  }

  void turned() => tell();
  attended.addListener(turned);
  ref.onDispose(() => attended.removeListener(turned));

  ref
    ..listen(shownChatProvider, (_, _) => tell(), fireImmediately: true)
    ..listen(_shownCurrentProvider, (_, _) => tell())
    ..listen(appInSightProvider, (_, inSight) => tell(inSight: inSight))
    ..listen(chatsProvider, (_, _) => tell())
    ..listen(decisionsProvider, (_, _) => tell());
});

/// [chatCurrentProvider] of the chat you see; false for none.
final _shownCurrentProvider = Provider<bool>(
  (ref) => switch (ref.watch(shownChatProvider)) {
    final chat? => ref.watch(chatCurrentProvider(chat)),
    null => false,
  },
);

/// Whether [chat]'s team has news that needs you as [chats] and [decisions]
/// have it: for the chat or a member's, its machine's event for you since
/// you last saw that chat ([Chat.forYouAt]; shell.md, *One event for you,
/// from the agent's machine*), none before its first, the app keeping no
/// reading of its own. From a server before it, its row carrying nothing of
/// its machine's, as it was (round 2, rlist 4 to 7): an answer to a
/// message of yours, a decision that came to wait on you, an Allow? that
/// came, once it reaches you, or its agent's message in the thread its row
/// names (threads.md, *The list's dot*). Seeing the chat clears it,
/// whatever still waits there, which Needs you holds (the owner,
/// 2026-11-17; decisions.md; L158). A member's counts since the later of
/// when you saw its chat and its coordinator's, so that seeing the
/// coordinator's clears it; from a server before the machine's event, its
/// Allow? counts from its request, as nothing tells when its forward came.
/// A chat you never saw has news for any. The chat [shown], which you see,
/// has none of its own, and while a coordinator's shows, its members' are
/// none either. A stop marks a chat apart ([teamMarkOf]).
bool newsIn(
  Chat chat,
  List<Chat> chats,
  List<Decision>? decisions, {
  ChatId? shown,
}) {
  if (chat.id == shown) return false;
  return _newsOf(
    chat,
    membersOf(chat, chats),
    decisions,
    shown: shown,
  ).isNotEmpty;
}

/// Whether something called you after [from] and by [to], and still waited
/// for you at [to] (A599): news of a chat, or of a member's, that [newsIn]
/// marks, each chat last seen by then, on any device, when [seenOf] says.
bool calledBetween(
  DateTime from,
  DateTime to,
  List<Chat> chats,
  List<Decision>? decisions, {
  required DateTime? Function(Chat chat) seenOf,
}) => _teamsOf(chats).any(
  (team) => _newsOf(
    team.chat,
    team.members,
    decisions,
    seenOf: seenOf,
  ).any((at) => at != null && at.isAfter(from) && !at.isAfter(to)),
);

/// Each of [chats] with its members among them ([membersOf]), all found in one
/// pass, however many chats there are.
Iterable<({Chat chat, List<Chat> members})> _teamsOf(List<Chat> chats) {
  final byId = {for (final chat in chats) chat.id: chat};
  return chats.map(
    (chat) => (
      chat: chat,
      members: [for (final member in chat.members) ?byId[member.chat]],
    ),
  );
}

/// When you last saw [chat], on any device, as its row has it.
DateTime? _seenAt(Chat chat) => chat.seenAt;

/// When each news of [chat]'s team, its [members], came that [newsIn] marks it
/// for, null for one that doesn't say, each chat last seen when [seenOf] says.
Iterable<DateTime?> _newsOf(
  Chat chat,
  List<Chat> members,
  List<Decision>? decisions, {
  ChatId? shown,
  DateTime? Function(Chat chat) seenOf = _seenAt,
}) sync* {
  for (final each in [chat, ...members]) {
    if (each.id == shown) continue;
    final member = each.id != chat.id;
    final seen = member ? _later(seenOf(each), seenOf(chat)) : seenOf(each);
    bool after(DateTime? at) => seen == null || at == null || at.isAfter(seen);

    // Once its row carries its machine's reading, that alone: none before
    // its first event for you.
    if (each.machineAtWork != null || each.forYouAt != null) {
      if (each.forYouAt case final forYou? when after(forYou)) yield forYou;
      continue;
    }
    if (each.answeredAt case final answered? when after(answered)) {
      yield answered;
    }
    if (each.newsThread case final thread? when after(thread.agentAt)) {
      yield thread.agentAt;
    }
    final approvals = member ? each.approvalsReachingYou : each.approvals;
    for (final approval in approvals) {
      if (after(approval.requestedAt)) yield approval.requestedAt;
    }
    for (final decision in decisions ?? const <Decision>[]) {
      final since = decision.onYouSince;
      if (decision.chat == each.id && decision.needsYou && after(since)) {
        yield since;
      }
    }
  }
}

/// When the latest news of chat [id]'s team came that [newsIn] would mark it
/// for if it didn't show; null for none.
DateTime? _latestNewsOf(
  ChatId id,
  List<Chat>? chats,
  List<Decision>? decisions,
) {
  final chat = chats?.where((each) => each.id == id).firstOrNull;
  if (chat == null) return null;
  return _newsOf(chat, membersOf(chat, chats!), decisions).fold(null, _later);
}

/// When the latest event for you of chat [id]'s team came, as [chats] have
/// it, the server's own time ([Chat.forYouAt]), seen or not: the start of
/// time for none yet, and for a chat not listed yet, as the app starts. Null
/// where its row, from a server before its machine's reading, doesn't say.
DateTime? _latestForYou(ChatId id, List<Chat>? chats) {
  final chat = chats?.where((each) => each.id == id).firstOrNull;
  if (chat == null) return _noNews;
  if (chat.machineAtWork == null && chat.forYouAt == null) return null;
  return [
    chat,
    ...membersOf(chat, chats!),
  ].map((each) => each.forYouAt).fold(_noNews, _later);
}

/// The start of time: when the latest news came of a chat with none.
final _noNews = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

/// The later of [one] and [other], either when the other is null.
DateTime? _later(DateTime? one, DateTime? other) {
  if (one == null) return other;
  if (other == null) return one;
  return one.isAfter(other) ? one : other;
}

/// What marks the rows of the window's chats past what each chat says of
/// itself ([rowMarkOf]): those whose team has [news] that needs you
/// ([newsIn]), and those with an agent of their team [stopped]
/// ([teamMarkOf]). The same as another that marks the same ones.
@immutable
class RowCalls {
  const RowCalls({required this.news, required this.stopped});

  final Set<ChatId> news;
  final Set<ChatId> stopped;

  /// Those of [chats] alone.
  RowCalls among(Set<ChatId> chats) => RowCalls(
    news: news.intersection(chats),
    stopped: stopped.intersection(chats),
  );

  @override
  bool operator ==(Object other) =>
      other is RowCalls &&
      setEquals(other.news, news) &&
      setEquals(other.stopped, stopped);

  @override
  int get hashCode => Object.hash(
    Object.hashAllUnordered(news),
    Object.hashAllUnordered(stopped),
  );
}

/// What marks the window's rows now, told only as a mark does: each row, and
/// the list that orders them, reads its own here. A chat's new row has its own
/// team's marks read again, and no other's, however many there are (A661).
final rowCallsProvider = Provider<RowCalls>(
  (ref) => ref
      .watch(_callsRead)
      .read(
        ref.watch(chatsProvider).value ?? const [],
        ref.watch(decisionsProvider).value,
        shown: ref.watch(shownChatProvider),
      ),
);

final _callsRead = Provider((ref) => _CallsRead());

/// The marks of the window's rows as they were read last, and what they were
/// read of, so that only the teams of which something changed are read again.
class _CallsRead {
  final _chats = ChatsKept();
  List<Decision>? _decisions;
  ChatId? _shown;
  var _calls = const RowCalls(news: {}, stopped: {});

  /// The chats each is a member of the team of, by the members their rows
  /// name; and those members, by the chat.
  final _teams = <ChatId, Set<ChatId>>{};
  final _members = <ChatId, List<Member>>{};

  /// What marks the rows of [chats], as [decisions] and the chat [shown] have
  /// them: the same as before where nothing of it changed.
  RowCalls read(
    List<Chat> chats,
    List<Decision>? decisions, {
    required ChatId? shown,
  }) {
    final changed = _chats.take(chats);
    changed.forEach(_team);
    if (shown != _shown) changed.addAll([?shown, ?_shown]);
    final rows = identical(decisions, _decisions)
        ? {
            for (final id in changed) ...[id, ...?_teams[id]],
          }
        : {...changed, for (final chat in chats) chat.id};
    _decisions = decisions;
    _shown = shown;
    final news = <ChatId>{}, stopped = <ChatId>{};
    for (final id in rows) {
      final chat = _chats[id];
      if (chat == null) continue;
      final members = [for (final member in chat.members) ?_chats[member.chat]];
      if (teamMarkOf(chat, members) == AvatarMark.stop) stopped.add(id);
      if (id != shown &&
          _newsOf(chat, members, decisions, shown: shown).isNotEmpty) {
        news.add(id);
      }
    }
    if (rows.every(
      (id) =>
          news.contains(id) == _calls.news.contains(id) &&
          stopped.contains(id) == _calls.stopped.contains(id),
    )) {
      return _calls;
    }
    return _calls = RowCalls(
      news: _calls.news.difference(rows)..addAll(news),
      stopped: _calls.stopped.difference(rows)..addAll(stopped),
    );
  }

  /// Chat [id]'s members as its row names them now.
  void _team(ChatId id) {
    final now = _chats[id]?.members ?? const <Member>[];
    final was = _members[id] ?? const <Member>[];
    if (listEquals(was, now)) return;
    for (final member in was) {
      _teams[member.chat]?.remove(id);
    }
    for (final member in now) {
      (_teams[member.chat] ??= {}).add(id);
    }
    _members[id] = now;
  }
}

/// Whether chat [ChatId]'s team has news that needs you ([newsIn]), as the
/// window has it now: what the list's dot marks.
final chatNewsProvider = Provider.family<bool, ChatId>(
  (ref, id) =>
      ref.watch(rowCallsProvider.select((calls) => calls.news.contains(id))),
);
