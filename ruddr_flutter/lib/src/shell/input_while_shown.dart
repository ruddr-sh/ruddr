import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../widgets/pointer_gate.dart';
import 'decisions_state.dart';
import 'keys_place.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'phone_line.dart' show phoneTopProvider;
import 'rail_state.dart';
import 'roles_view.dart' show rolesViewProvider;
import 'system_drops.dart' show DropArea;

/// Whether the chat area shows the view of the chat known by [known], the
/// key its new chat had or its id: its thread, which a new chat's composer
/// takes the place of, or with [screen] its agent's screen in the thread's
/// place, and no project's view in its place. A chat's thread and its
/// screen each ask it for themselves, from what decides what the chat area
/// shows.
bool chatAreaShows(WidgetRef ref, Object? known, {bool screen = false}) {
  // A project's view shows over the chat it leaves open, and Roles and
  // teams over the new chat whose Role opened it on the phone, in the chat
  // area's place on the desktop.
  if (ref.read(openPageProvider) != null) return false;
  if (ref.read(rolesViewProvider) != null) return false;
  if (ref.read(newChatProvider) case final draft?) {
    return !screen && draft.key == known;
  }
  final id = ref.read(openChatIdProvider);
  final listed =
      ref.read(chatsProvider).value?.any((chat) => chat.id == id) ?? false;
  return listed &&
      (ref.read(chatKeysProvider)[id] ?? id) == known &&
      screen == (ref.read(openScreenProvider) == id);
}

/// A view of the chat area, a chat or its agent's screen, whose [child]
/// takes the keyboard, clicks and taps only while [shows] says the chat area
/// shows it. From the moment it starts to leave, however it leaves, nothing
/// in it has the keyboard or takes it back, no click or tap reaches it or
/// what it shows elsewhere, as its menus and sheets, and a press under way
/// in any of them comes to nothing: what's under the pointer is the view
/// that comes. [shows] reads what decides what the chat area shows, which
/// tells each change at once, before the frame in which the view starts to
/// fade, so that nothing pressed or clicked in between goes to a chat on
/// its way out.
class InputWhileShown extends HookConsumerWidget {
  const InputWhileShown({
    super.key,
    required this.shows,
    this.takesDrops = false,
    required this.child,
  });

  /// Whether the chat area shows the view, from the new chat, the open chat,
  /// its screen, the chats' list and their keys, the project's view open,
  /// and the screen the phone shows over them ([phoneTopProvider]).
  final bool Function(WidgetRef ref) shows;

  /// Whether what's dropped anywhere on it goes in its box ([DropArea]; A541).
  final bool takesDrops;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = shows(ref);
    final keyboard = useFocusNode(
      debugLabel: 'Input while shown',
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: shown,
    );
    final pointer = useMemoized(PointerGate.new)..open = shown;
    useEffect(() => pointer.dispose, [pointer]);
    void moved() {
      final shown = shows(ref);
      // What stood over it closed.
      if (shown && !pointer.open) ref.read(keysPlaceProvider).closed();
      keyboard.descendantsAreFocusable = shown;
      pointer.open = shown;
    }

    ref
      ..listen(newChatProvider, (_, _) => moved())
      ..listen(openChatIdProvider, (_, _) => moved())
      ..listen(openScreenProvider, (_, _) => moved())
      ..listen(chatsProvider, (_, _) => moved())
      ..listen(chatKeysProvider, (_, _) => moved())
      ..listen(openPageProvider, (_, _) => moved())
      ..listen(phoneTopProvider, (_, _) => moved())
      ..listen(sidePanelProvider, (_, _) => moved());
    return Focus.withExternalFocusNode(
      focusNode: keyboard,
      includeSemantics: false,
      child: PointerGateScope(
        gate: pointer,
        child: pointer.guard(takesDrops ? DropArea(child: child) : child),
      ),
    );
  }
}
