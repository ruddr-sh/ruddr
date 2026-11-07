import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';

/// Which chat the window has open. None opens at launch.
final openChatIdProvider = NotifierProvider<OpenChat, ChatId?>(OpenChat.new);

class OpenChat extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Opens [chat] in the window.
  void open(ChatId chat) => state = chat;
}

/// The open chat, or null while none is.
final openChatProvider = Provider<Chat?>((ref) {
  final id = ref.watch(openChatIdProvider);
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return chats.where((chat) => chat.id == id).firstOrNull;
});
