import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import 'new_chat.dart';
import 'open_chat.dart';

/// Whether the chat area shows the view of the chat known by [known], the
/// key its new chat had or its id: its thread, which a new chat's composer
/// takes the place of, or with [screen] its agent's screen in the thread's
/// place. A chat's thread and its screen each ask it for themselves, from
/// what decides what the chat area shows.
bool chatAreaShows(WidgetRef ref, Object? known, {bool screen = false}) {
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

/// A view of the chat area, a chat or its agent's screen, whose [child] has
/// the keyboard only while [shows] says the chat area shows it. From the
/// moment it starts to leave, however it leaves, nothing in it has the
/// keyboard or takes it back. [shows] reads what decides what the chat area
/// shows, which tells each change at once, before the frame in which the
/// view starts to fade, so that no key pressed in between goes to a chat on
/// its way out.
class KeyboardWhileShown extends HookConsumerWidget {
  const KeyboardWhileShown({
    super.key,
    required this.shows,
    required this.child,
  });

  /// Whether the chat area shows the view, from the new chat, the open chat,
  /// its screen, the chats' list and their keys.
  final bool Function(WidgetRef ref) shows;

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyboard = useFocusNode(
      debugLabel: 'Keyboard while shown',
      canRequestFocus: false,
      skipTraversal: true,
      descendantsAreFocusable: shows(ref),
    );
    void moved() => keyboard.descendantsAreFocusable = shows(ref);
    ref
      ..listen(newChatProvider, (_, _) => moved())
      ..listen(openChatIdProvider, (_, _) => moved())
      ..listen(openScreenProvider, (_, _) => moved())
      ..listen(chatsProvider, (_, _) => moved())
      ..listen(chatKeysProvider, (_, _) => moved());
    return Focus.withExternalFocusNode(
      focusNode: keyboard,
      includeSemantics: false,
      child: child,
    );
  }
}
