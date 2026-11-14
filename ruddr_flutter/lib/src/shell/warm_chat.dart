import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import 'decisions_state.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';

/// How long the pointer rests on a chat's row before the chat warms (chat/p1,
/// B; A65).
const warmRest = Duration(milliseconds: 100);

/// A chat warmed out of sight as the pointer rests on its row (chat/p1, B;
/// A65): its view, its thread read and drawn, and its panel, its page
/// loaded, built at the places and sizes they open at. Each is known by a
/// key of its own, by which both move into the chat area and the side panel
/// as the chat opens, as they stood. Each rest warms one anew.
final class Warm {
  Warm(this.chat);

  final ChatId chat;

  /// What its panel belongs to ([panelOwnerProvider]): its chat.
  Object? get owner => chat;

  /// The chat's view's key, and its panel's.
  final view = GlobalKey(debugLabel: 'A warm chat');
  final panel = GlobalKey(debugLabel: 'A warm panel');
}

/// The chat that warms, one at a time, and the one that opened from it.
@immutable
class Warmth {
  const Warmth({
    this.warm,
    this.thread = false,
    this.page = false,
    this.opened,
    this.kept = false,
  });

  /// The chat that warms, or null while none does.
  final Warm? warm;

  /// Whether [warm]'s thread stands still, read and drawn, and whether its
  /// panel's page shows.
  final bool thread;
  final bool page;

  /// The warm chat that opened, its view and its panel known by its keys
  /// for as long as it stays open; null once another opens.
  final Warm? opened;

  /// Whether [opened] opened from its preview, which it keeps as it showed:
  /// nothing in the window moves as it opens.
  final bool kept;

  Warmth _warming(Warm? warm) => Warmth(warm: warm, opened: opened, kept: kept);
}

/// The chat warmed as the pointer rests on its row, and the one that opened
/// from it ([Warmth]).
final warmChatProvider = NotifierProvider<WarmChat, Warmth>(WarmChat.new);

class WarmChat extends Notifier<Warmth> {
  @override
  Warmth build() {
    // What the chat area shows ([panelOwnerProvider]) changes as one of
    // these does, each told at once, in the frame the chat area builds:
    // the chat open, a project's view the rail leaves for it, or a new chat
    // leaving it. The chat open already stays open as Projects' view goes.
    ref
      ..listen(openChatIdProvider, (_, _) => _shows())
      ..listen(railProvider, (_, _) => _shows())
      ..listen(newChatProvider, (_, _) => _shows());
    return const Warmth();
  }

  /// Warms [chat], in place of the one that warms, as the pointer rests on
  /// its row, or presses it; not the chat the chat area shows.
  void rest(ChatId chat) {
    final Object? owner = chat;
    if (state.warm?.chat == chat || ref.read(panelOwnerProvider) == owner) {
      return;
    }
    state = state._warming(Warm(chat));
  }

  /// Lets [chat] go, as the pointer leaves its row: its view, its reads
  /// and its page's web view.
  void leave(ChatId chat) {
    if (state.warm?.chat == chat) drop();
  }

  /// Lets [chat] go once its row has left the rail, as a chat that leaves
  /// the list does, which no pointer can leave any more; out of the frame
  /// that took the row away, in which nothing it shows may change.
  void rowGone(ChatId chat) => scheduleMicrotask(() {
    if (ref.mounted) leave(chat);
  });

  /// Lets the chat that warms go, as a key brings yours back.
  void drop() {
    if (state.warm != null) state = state._warming(null);
  }

  /// Tells that [warm]'s thread stands still, read and drawn.
  void threadStands(Warm warm) {
    if (state.warm != warm || state.thread) return;
    state = Warmth(
      warm: warm,
      thread: true,
      page: state.page,
      opened: state.opened,
      kept: state.kept,
    );
  }

  /// Tells that [warm]'s page shows in its panel.
  void pageShows(Warm warm) {
    if (state.warm != warm || state.page) return;
    state = Warmth(
      warm: warm,
      thread: state.thread,
      page: true,
      opened: state.opened,
      kept: state.kept,
    );
  }

  /// As the chat area comes to show the warm chat, it opens as it stood,
  /// kept as its preview showed it; anything else it shows lets the one
  /// that opened go.
  void _shows() {
    final shows = _chatShown();
    final warm = state.warm;
    if (warm != null && warm.chat == shows) {
      final panel = ref.read(sidePanelsProvider)[warm.owner];
      state = Warmth(opened: warm, kept: _previewOf(state, panel) == warm);
    } else if (state.opened case final opened? when opened.chat != shows) {
      state = Warmth(warm: warm, thread: state.thread, page: state.page);
    }
  }

  /// The chat the chat area shows, as [panelOwnerProvider] has it, read from
  /// the states it follows as they are now: told of one of them, the
  /// provider itself may still hold what it was. None while a new chat or a
  /// project's view has the chat area.
  ChatId? _chatShown() {
    if (ref.read(newChatProvider) != null) return null;
    final rail = ref.read(railProvider);
    if (rail.view == RailView.projects && rail.page != null) return null;
    return ref.read(openChatIdProvider);
  }
}

/// The warm chat the window shows in place of yours, as its preview (design
/// page 6, *A chat on hover*, A): once what loaded stands still, its thread
/// and, while its panel shows a page, the page; null while none shows. A
/// chat whose panel has the whole window warms but shows none, as it would
/// cover the row you rest on.
final previewProvider = Provider<Warm?>((ref) {
  final warmth = ref.watch(warmChatProvider);
  final warm = warmth.warm;
  if (warm == null) return null;
  return _previewOf(
    warmth,
    ref.watch(sidePanelsProvider.select((panels) => panels[warm.owner])),
  );
});

/// [warmth]'s warm chat once it shows as its preview, its panel [panel].
Warm? _previewOf(Warmth warmth, SidePanel? panel) {
  final warm = warmth.warm;
  if (warm == null || !warmth.thread) return null;
  if (panel != null && panel.expanded) return null;
  if (panel?.pageShown != null && !warmth.page) return null;
  return warm;
}

/// What stands under it is [warm]'s view or panel, warm out of sight or in
/// its preview: its thread and its page tell it as they stand still, a page
/// tells where it stands only once it opens, and nothing in it is seen.
class WarmScope extends InheritedWidget {
  const WarmScope({super.key, required this.warm, required super.child});

  final Warm warm;

  /// The warm chat [context] stands in, which it hears it leave as it
  /// opens.
  static Warm? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WarmScope>()?.warm;

  /// The warm chat [context] stands in now, as what it builds tells it.
  static Warm? here(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WarmScope>()?.warm;

  @override
  bool updateShouldNotify(WarmScope oldWidget) => warm != oldWidget.warm;
}
