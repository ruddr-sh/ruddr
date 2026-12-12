import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../widgets/pointer_gate.dart';
import 'decisions_state.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'phone_decision.dart';
import 'rail_state.dart';
import 'roles_view.dart' show rolesViewProvider;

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
  const InputWhileShown({super.key, required this.shows, required this.child});

  /// Whether the chat area shows the view, from the new chat, the open chat,
  /// its screen, the chats' list and their keys, the project's view open,
  /// and the decision the phone shows over them, or the page or the chat's
  /// pages (L56).
  final bool Function(WidgetRef ref) shows;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = shows(ref);
    final gate = useMemoized(() => InputGate(open: shown))..open = shown;
    useEffect(() => gate.dispose, [gate]);
    void moved() => gate.open = shows(ref);

    ref
      ..listen(newChatProvider, (_, _) => moved())
      ..listen(openChatIdProvider, (_, _) => moved())
      ..listen(openScreenProvider, (_, _) => moved())
      ..listen(chatsProvider, (_, _) => moved())
      ..listen(chatKeysProvider, (_, _) => moved())
      ..listen(openPageProvider, (_, _) => moved())
      ..listen(phoneDecisionProvider, (_, _) => moved())
      ..listen(sidePanelProvider, (_, _) => moved());
    return gate.guard(child);
  }
}

/// What lets the keyboard, clicks and taps into a view only while it's
/// [open]: once it closes, nothing in the view has the keyboard or takes it
/// back, no click or tap reaches the view or what it shows elsewhere, as its
/// menus and sheets ([PointerGate.around]), and a press under way in any of
/// them comes to nothing. What hears your keys outside the focus and the
/// window's hits, as a handler on the whole keyboard or Android's Back,
/// asks [takesInput] first.
class InputGate {
  InputGate({required bool open})
    : _keyboard = FocusNode(
        debugLabel: 'Input gate',
        canRequestFocus: false,
        skipTraversal: true,
        descendantsAreFocusable: open,
      ),
      _pointer = PointerGate()..open = open;

  final FocusNode _keyboard;
  final PointerGate _pointer;

  bool get open => _pointer.open;

  /// Opens the gate, or closes it at once, its view's focus let go and its
  /// presses under way cancelled.
  set open(bool value) {
    _keyboard.descendantsAreFocusable = value;
    _pointer.open = value;
  }

  /// [child] behind the gate.
  Widget guard(Widget child) => Focus.withExternalFocusNode(
    focusNode: _keyboard,
    includeSemantics: false,
    child: PointerGateScope(gate: _pointer, child: _pointer.guard(child)),
  );

  void dispose() {
    _keyboard.dispose();
    _pointer.dispose();
  }
}

/// Whether your keys and clicks reach the view at [context]: whether the
/// focus could go there, as every gate around it says, an [InputGate]'s,
/// an [ExcludeFocus]'s and the sign-in's crossing's among them. What hears
/// them outside the focus and the window's hits acts only while they do:
/// a handler on the whole keyboard, and Android's Back.
bool takesInput(BuildContext context) {
  final node = Focus.maybeOf(context, scopeOk: true, createDependency: false);
  return node == null ||
      node.descendantsAreFocusable &&
          node.ancestors.every((each) => each.descendantsAreFocusable);
}
