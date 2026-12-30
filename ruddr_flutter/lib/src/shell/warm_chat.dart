import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import 'decisions_state.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import '../widgets/primary_key.dart';
import '../widgets/sliver_mouse_region.dart';

/// How long the pointer rests on a chat's row before the chat warms (chat/p1,
/// B; A65).
const warmRest = Duration(milliseconds: 100);

/// A chat warmed as the pointer rests on its row with Ctrl held, for its
/// preview (chat/p1, B; A65; L141): its view, drawn from its model whole
/// in its first frame (A131), and its panel, its page loaded out of sight,
/// at the places and sizes they open at. Each is known by a
/// key of its own, by which both move into the chat area and the side panel
/// as the chat opens, as they stood. Each rest warms one anew.
final class Warm {
  Warm(this.chat);

  final ChatId chat;

  /// What its panel belongs to ([panelOwnerProvider]): its chat.
  Object? get owner => chat;

  /// The chat's view's key, its panel's, its Threads' lane's, and that of its
  /// Threads in either.
  final view = GlobalKey(debugLabel: 'A warm chat');
  final panel = GlobalKey(debugLabel: 'A warm panel');
  final lane = GlobalKey(debugLabel: 'A warm lane');
  final threads = GlobalKey(debugLabel: "A warm chat's threads");
}

/// The chat that warms, one at a time, and the one that opened from it.
@immutable
class Warmth {
  const Warmth({
    this.warm,
    this.page = false,
    this.opened,
    this.kept = false,
    this.peeking = false,
    this.held,
  });

  /// The chat that warms, or null while none does.
  final Warm? warm;

  /// Whether [warm]'s panel's page shows. Its thread is drawn whole from
  /// its model from its first frame (A131), and waits for nothing.
  final bool page;

  /// The warm chat that opened, its view and its panel known by its keys
  /// for as long as it stays open; null once another opens.
  final Warm? opened;

  /// Whether [opened] opened from its preview, which it keeps as it showed:
  /// nothing in the window moves as it opens.
  final bool kept;

  /// Whether Ctrl is held, which alone shows [warm] as its preview (L141).
  final bool peeking;

  /// While Ctrl is held, the chat whose preview showed last, which stays on
  /// screen as the pointer goes on between rows or to another, until that
  /// one's stands still (L141); null otherwise.
  final Warm? held;

  Warmth _warming(Warm? warm, {Warm? held}) => Warmth(
    warm: warm,
    opened: opened,
    kept: kept,
    peeking: peeking,
    held: held,
  );

  Warmth _holding(Warm? held) => Warmth(
    warm: warm,
    page: page,
    opened: opened,
    kept: kept,
    peeking: peeking,
    held: held,
  );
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
    // The primary key, Ctrl or ⌘ on macOS, held or let go, as the keyboard
    // has it after each key (L141).
    final keyboard = HardwareKeyboard.instance..addHandler(_key);
    ref.onDispose(() => keyboard.removeHandler(_key));
    return Warmth(peeking: primaryHeld(keyboard));
  }

  /// Shows the warm chat while Ctrl is held, and brings yours back as it's
  /// let go, the preview it held with it; the key goes on to what has the
  /// focus. Pressed while the pointer rests on a row, it warms that row's
  /// chat.
  bool _key(KeyEvent event) {
    final peeking = primaryHeld();
    if (peeking != state.peeking) {
      state = Warmth(
        warm: state.warm,
        page: state.page,
        opened: state.opened,
        kept: state.kept,
        peeking: peeking,
      );
      if (peeking && state.warm == null) {
        if (_resting case final chat?) rest(chat);
      }
    }
    return false;
  }

  /// The chat whose row the pointer rests on, warm or not.
  ChatId? _resting;

  /// Warms [chat], in place of the one that warms, as the pointer rests on
  /// its row, or presses it, while Ctrl is held: its preview's (L141). Ctrl
  /// not held, it warms none: every chat in the list opens at once from
  /// what the window kept of it (L194), and building one out of sight
  /// would take a frame of the pointer's way across the list. Not the chat
  /// the chat area shows, which comes back in place of a preview held. With
  /// Ctrl held, the preview on screen stays until [chat]'s shows, at once
  /// but for its panel's page, and the one held shows again at once.
  void rest(ChatId chat) {
    _resting = chat;
    if (!state.peeking) return;
    final Object? owner = chat;
    if (state.warm?.chat == chat) return;
    if (ref.read(panelOwnerProvider) == owner) {
      if (state.held != null) drop();
      return;
    }
    if (state.held case final held? when held.chat == chat) {
      state = Warmth(
        warm: held,
        page: true,
        opened: state.opened,
        kept: state.kept,
        peeking: state.peeking,
      );
      return;
    }
    state = state._warming(Warm(chat), held: _shown());
  }

  /// Lets [chat] go, as the pointer leaves its row: its view, its reads
  /// and its page's web view; with Ctrl held, its preview, once on screen,
  /// stays, held.
  void leave(ChatId chat) {
    if (_resting == chat) _resting = null;
    if (state.warm?.chat != chat) return;
    if (!state.peeking) return drop();
    state = state._warming(null, held: _shown());
  }

  /// Lets [chat] go once its row has left the rail, as a chat that leaves
  /// the list does, which no pointer can leave any more, its preview held
  /// too; out of the frame that took the row away, in which nothing it
  /// shows may change.
  void rowGone(ChatId chat) => scheduleMicrotask(() {
    if (!ref.mounted) return;
    if (_resting == chat) _resting = null;
    if (state.held?.chat == chat) state = state._holding(null);
    if (state.warm?.chat == chat) {
      state = state._warming(null, held: state.held);
    }
  });

  /// Lets the chat that warms go, and the preview held, as a key brings
  /// yours back, or the pointer leaves the list.
  void drop() {
    if (state.warm != null || state.held != null) {
      state = state._warming(null);
    }
  }

  /// Tells that [warm]'s page shows in its panel.
  void pageShows(Warm warm) {
    if (state.warm != warm || state.page) return;
    _stands(
      Warmth(
        warm: warm,
        page: true,
        opened: state.opened,
        kept: state.kept,
        peeking: state.peeking,
        held: state.held,
      ),
    );
  }

  /// [warmth], the preview held let go once its warm chat's shows in its
  /// place.
  void _stands(Warmth warmth) {
    final warm = warmth.warm!;
    final panel = ref.read(sidePanelsProvider)[warm.owner];
    state = warmth.held != null && _previewOf(warmth, panel) == warm
        ? warmth._holding(null)
        : warmth;
  }

  /// The chat whose preview shows, as [previewProvider] has it.
  Warm? _shown() => _shownOf(state, switch (state.warm) {
    final warm? => ref.read(sidePanelsProvider)[warm.owner],
    null => null,
  });

  /// As the chat area comes to show the warm chat, it opens as it stood,
  /// kept as its preview showed it; anything else it shows lets the one
  /// that opened go.
  void _shows() {
    final shows = _chatShown();
    final warm = state.warm;
    if (warm != null && warm.chat == shows) {
      final panel = ref.read(sidePanelsProvider)[warm.owner];
      state = Warmth(
        opened: warm,
        kept: _shownOf(state, panel) == warm,
        peeking: state.peeking,
      );
    } else if (state.opened case final opened? when opened.chat != shows) {
      state = Warmth(
        warm: warm,
        page: state.page,
        peeking: state.peeking,
        held: state.held,
      );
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

/// The list of chats the pointer is over, Chats' or a project's own, its
/// rows or its archived ones ([OverList]); null while it's elsewhere, or out
/// of the window (L532).
final listPointerProvider = NotifierProvider<ListPointer, Object?>(
  ListPointer.new,
);

class ListPointer extends Notifier<Object?> {
  @override
  Object? build() => null;

  /// The pointer comes over [list].
  void enters(Object list) => state = list;

  /// The pointer leaves [list], or [list] goes from under it; another it
  /// came over first keeps it.
  void leaves(Object list) {
    if (ref.mounted && state == list) state = null;
  }
}

/// Whether the list names what each chat runs on, its agent's mark on each
/// avatar and its model and effort in each row's line (picker.md, *The list
/// names it on a hover, and with Ctrl*): while Ctrl is held and the pointer
/// is over the list (L532). Held anywhere else, as for a shortcut while you
/// type, Ctrl changes nothing in the list, and builds none of its rows.
final namesRunsOnProvider = Provider<bool>(
  (ref) =>
      ref.watch(warmChatProvider.select((warm) => warm.peeking)) &&
      ref.watch(listPointerProvider) != null,
);

/// What of the list of chats [child] is, its rows or its archived ones:
/// the pointer over it tells [listPointerProvider], as it comes, as it
/// leaves, and as [child] goes from under it (L532). Its rows are a sliver,
/// for which [OverList.sliver] is.
class OverList extends ConsumerStatefulWidget {
  const OverList({super.key, required this.child}) : _sliver = false;

  const OverList.sliver({super.key, required Widget sliver})
    : child = sliver,
      _sliver = true;

  final Widget child;
  final bool _sliver;

  @override
  ConsumerState<OverList> createState() => _OverListState();
}

class _OverListState extends ConsumerState<OverList> {
  late final ListPointer _pointer;

  @override
  void initState() {
    super.initState();
    _pointer = ref.read(listPointerProvider.notifier);
  }

  @override
  void dispose() {
    // Out of the frame that takes it away, in which no provider may change.
    final pointer = _pointer;
    scheduleMicrotask(() => pointer.leaves(this));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget._sliver
      ? SliverMouseRegion(
          onEnter: (_) => _pointer.enters(this),
          onExit: (_) => _pointer.leaves(this),
          sliver: widget.child,
        )
      : MouseRegion(
          onEnter: (_) => _pointer.enters(this),
          onExit: (_) => _pointer.leaves(this),
          child: widget.child,
        );
}

/// The warm chat the window shows in place of yours, as its preview (design
/// page 6, *A chat on hover*, A), while Ctrl is held (L141): at once, its
/// thread drawn from its model (A131), but while its panel shows a page,
/// once the page shows, and until then the preview held, if any; null
/// while none shows. A
/// chat whose panel has the whole window warms but shows none, as it would
/// cover the row you rest on.
final previewProvider = Provider<Warm?>((ref) {
  final warmth = ref.watch(warmChatProvider);
  final warm = warmth.warm;
  return _shownOf(
    warmth,
    warm == null
        ? null
        : ref.watch(sidePanelsProvider.select((panels) => panels[warm.owner])),
  );
});

/// The chat whose preview shows, [warmth]'s warm chat's panel [panel]: none
/// but while Ctrl is held, and then the warm chat once it shows, else the
/// one held.
Warm? _shownOf(Warmth warmth, SidePanel? panel) {
  if (!warmth.peeking) return null;
  return _previewOf(warmth, panel) ?? warmth.held;
}

/// [warmth]'s warm chat once it shows as its preview, its panel [panel].
Warm? _previewOf(Warmth warmth, SidePanel? panel) {
  final warm = warmth.warm;
  if (warm == null) return null;
  if (panel != null && panel.fillsWindow) return null;
  if (panel?.pageShown != null && !warmth.page) return null;
  return warm;
}

/// What stands under it is [warm]'s view or panel, warm out of sight or in
/// its preview: its page tells it as it shows, a page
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
