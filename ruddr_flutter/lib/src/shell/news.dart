import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'team.dart';
import 'window_frame.dart';

// What's news that needs you (round 2 of design page 2, rlist): the list's
// dot on a chat, and the dot on a row of Needs you or Not blocking.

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

/// Whether you can see the app at all: its desktop window has the focus,
/// or, with no window, as on the phone, the app is in front. Read from the
/// window and the binding as they change, not from a build: a phone in the
/// background builds nothing.
final appInSightProvider = NotifierProvider<AppInSight, bool>(AppInSight.new);

class AppInSight extends Notifier<bool> with WidgetsBindingObserver {
  @override
  bool build() {
    if (ref.watch(windowFrameProvider)?.focused case final focused?) {
      void changed() => state = focused.value;
      focused.addListener(changed);
      ref.onDispose(() => focused.removeListener(changed));
      return focused.value;
    }
    final binding = WidgetsBinding.instance..addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    final now = binding.lifecycleState;
    return now == null || now == AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      this.state = state == AppLifecycleState.resumed;
}

/// The chat you see (round 2 of design page 2, rlist 4 and 5; A67b's
/// review): the chat area's, only while its thread is on screen, in a
/// window that has the focus or a phone in front, and neither covered, as
/// by a decision or a page over it, nor under another screen.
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
/// while it is: while nothing covers it ([ThreadCover]). Whether the app is
/// in sight at all is [appInSightProvider]'s.
class SeesChat extends HookConsumerWidget {
  const SeesChat({super.key, required this.chat, required this.child});

  /// The chat, or null for a new chat whose agent hasn't started.
  final ChatId? chat;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chat = this.chat;
    final onScreen = chat != null && !ThreadCover.of(context);
    final screen = ref.read(chatsOnScreenProvider.notifier);
    useEffect(() {
      if (!onScreen) return null;
      // After the tree builds, which no provider changes in.
      scheduleMicrotask(() => screen.show(chat));
      return () => scheduleMicrotask(() => screen.hide(chat));
    }, [onScreen, chat]);
    return child;
  }
}

/// Tells the server you see a chat as it shows and as it stops showing
/// (S82's chats.seen), so that its row's seenAt, on every device, is when
/// you last saw it: news that comes while it shows leaves no dot (round 2,
/// rback 2, "Its chat gets the dot if it isn't open"). A call that doesn't
/// go is let go: the next one tells it.
final chatSeenProvider = Provider<void>((ref) {
  Future<void> see(ChatId id) async {
    try {
      await ref.read(backendProvider).seeChat(id);
    } on Object catch (error, stack) {
      debugPrint('chats.seen for $id: $error\n$stack');
    }
  }

  // What the server last heard you see. The window's focus and the phone's
  // lifecycle are told at once, though no frame comes, as in the
  // background, where what depends on them waits for one.
  ChatId? told;
  void tell({bool? inSight}) {
    final showing = _shownOf(
      ref.read(selectedChatProvider),
      inSight: inSight ?? ref.read(appInSightProvider),
      onScreen: ref.read(chatsOnScreenProvider),
    );
    if (showing == told) return;
    if (told case final shown?) unawaited(see(shown));
    if (showing != null) unawaited(see(showing));
    told = showing;
  }

  ref
    ..listen(shownChatProvider, (_, _) => tell(), fireImmediately: true)
    ..listen(appInSightProvider, (_, inSight) => tell(inSight: inSight));
});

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
  final team = [chat, ...membersOf(chat, chats)];
  for (final each in team) {
    if (each.id == shown) continue;
    final member = each.id != chat.id;
    final seen = member ? _later(each.seenAt, chat.seenAt) : each.seenAt;
    bool after(DateTime? at) => seen == null || at == null || at.isAfter(seen);

    // Once its row carries its machine's reading, that alone: none before
    // its first event for you.
    if (each.machineAtWork != null || each.forYouAt != null) {
      if (each.forYouAt case final forYou? when after(forYou)) return true;
      continue;
    }
    if (each.answeredAt case final answered? when after(answered)) {
      return true;
    }
    if (each.newsThread case final thread? when after(thread.agentAt)) {
      return true;
    }
    final approvals = member ? each.approvalsReachingYou : each.approvals;
    if (approvals.any((approval) => after(approval.requestedAt))) {
      return true;
    }
    for (final decision in decisions ?? const <Decision>[]) {
      if (decision.chat == each.id &&
          decision.needsYou &&
          after(decision.waitsSince ?? decision.openedAt)) {
        return true;
      }
    }
  }
  return false;
}

/// The later of [one] and [other], either when the other is null.
DateTime? _later(DateTime? one, DateTime? other) {
  if (one == null) return other;
  if (other == null) return one;
  return one.isAfter(other) ? one : other;
}

/// Whether chat [ChatId]'s team has news that needs you ([newsIn]), as the
/// window has it now: what the list's dot marks.
final chatNewsProvider = Provider.family<bool, ChatId>((ref, id) {
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  final chat = chats.where((each) => each.id == id).firstOrNull;
  if (chat == null) return false;
  return newsIn(
    chat,
    chats,
    ref.watch(decisionsProvider).value,
    shown: ref.watch(shownChatProvider),
  );
});

/// A row of Needs you, or of Not blocking with [notBlocking], by the chat it
/// stands for: the one the list shows, a member's coordinator's.
typedef NeedRowKey = ({ChatId chat, bool notBlocking});

/// The rows of Needs you and Not blocking whose count an agent's action
/// changed (round 2, rlist 10; the owner, as A67b's answer 2 has it: "the
/// counter changed due to an agent action"): a decision it opened, one its
/// reply put back on you, or one it settled, moved or closed. A count you
/// change yourself, by answering or writing to a decision, makes none. Each
/// row keeps its dot until you rest on it or open it ([NeedDots.seen]). It
/// is this device's, kept while the app runs.
final needDotsProvider = NotifierProvider<NeedDots, Set<NeedRowKey>>(
  NeedDots.new,
);

class NeedDots extends Notifier<Set<NeedRowKey>> {
  /// What waited on you or went on without you as last heard, by id.
  Map<DecisionId, Decision>? _listed;

  @override
  Set<NeedRowKey> build() {
    ref.listen(
      decisionsProvider,
      (_, decisions) => _heard(decisions.value),
      fireImmediately: true,
    );
    return const {};
  }

  /// Clears row [row]'s dot, as you rest on it or open it.
  void seen(NeedRowKey row) {
    if (!state.contains(row)) return;
    state = {...state}..remove(row);
  }

  void _heard(List<Decision>? decisions) {
    if (decisions == null) return;
    final listed = {
      for (final decision in decisions)
        if (_rowOf(decision) != null) decision.id: decision,
    };
    final last = _listed;
    _listed = listed;
    // The first list is where things stand: nothing changed yet.
    if (last == null) return;
    final now = {for (final decision in decisions) decision.id: decision};
    final dots = {...state};
    for (final MapEntry(key: id, value: was) in last.entries) {
      final row = _rowOf(was)!;
      switch (listed[id]) {
        // It moved from one part to the other.
        case final decision? when _rowOf(decision) != row:
          dots
            ..add(row)
            ..add(_rowOf(decision)!);
        case _?:
          break;
        // You answered it or wrote to it: it waits on its agent.
        case null when now[id]?.onAgent ?? false:
          break;
        case null:
          dots.add(row);
      }
    }
    for (final MapEntry(key: id, value: decision) in listed.entries) {
      if (!last.containsKey(id)) dots.add(_rowOf(decision)!);
    }
    if (!setEquals(dots, state)) state = dots;
  }

  /// The row [decision] counts in, Needs you's or Not blocking's, by the
  /// chat the list shows for its own; null while it counts in neither.
  NeedRowKey? _rowOf(Decision decision) {
    if (!decision.onYou) return null;
    final notBlocking = switch (decision.state) {
      DecisionState.waiting => false,
      DecisionState.notBlocking => true,
      DecisionState.settled ||
      DecisionState.built ||
      DecisionState.withdrawn => null,
    };
    if (notBlocking == null) return null;
    final chats = ref.read(chatsProvider).value ?? const <Chat>[];
    final chat = chats.where((each) => each.id == decision.chat).firstOrNull;
    return (
      chat: chat == null ? decision.chat : listedChatOf(chat, chats).id,
      notBlocking: notBlocking,
    );
  }
}
