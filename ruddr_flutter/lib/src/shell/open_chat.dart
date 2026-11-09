import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import 'new_chat.dart';
import 'rail_state.dart';

/// Which chat the window has open. None opens at launch.
final openChatIdProvider = NotifierProvider<OpenChat, ChatId?>(OpenChat.new);

class OpenChat extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Opens [chat] in the window, leaving a new chat, a screen and a
  /// project's view. The chat opens before the new chat goes, so that a new
  /// chat's view carries on as its chat's, never for a moment shown by
  /// neither.
  void open(ChatId chat) {
    state = chat;
    ref.read(newChatProvider.notifier).leave();
    ref.read(openScreenProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
  }

  /// Opens none, as a new chat takes the chat area.
  void close() {
    ref.read(openScreenProvider.notifier).close();
    state = null;
  }
}

/// The chat whose agent's screen the chat area shows in place of its thread
/// (the shell page, emergency), or null while none is.
final openScreenProvider = NotifierProvider<OpenScreen, ChatId?>(
  OpenScreen.new,
);

class OpenScreen extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Shows [chat]'s agent's screen, as Open screen on its card does.
  void open(ChatId chat) => state = chat;

  /// Goes back to the chat.
  void close() => state = null;
}

/// The open chat, or null while none is.
final openChatProvider = Provider<Chat?>((ref) {
  final id = ref.watch(openChatIdProvider);
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return chats.where((chat) => chat.id == id).firstOrNull;
});
