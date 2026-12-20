import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import 'bring_in.dart';
import 'new_chat.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'window_frame.dart';

/// The chat a window opens with, which `main` sets from what started the
/// app: the one Reopen had open in the window it replaced, or none.
final startChatProvider = Provider<ChatId?>((ref) => null);

/// Which chat the window has open. None opens at launch, but the one the
/// window it replaced had open ([startChatProvider]).
final openChatIdProvider = NotifierProvider<OpenChat, ChatId?>(OpenChat.new);

class OpenChat extends Notifier<ChatId?> {
  @override
  ChatId? build() => ref.read(startChatProvider);

  /// Opens [chat] in the window, leaving a new chat, a screen, a project's
  /// view and Bring in. The chat opens before the new chat goes, so that a new
  /// chat's view carries on as its chat's, never for a moment shown by
  /// neither. [fromRail], as its row in the list or in Needs you opens it,
  /// and Ctrl+Tab (A370), puts you in its composer on the desktop, to type
  /// at once; on the phone the keyboard would cover the thread (chat.md,
  /// *Opening a chat puts you in its composer*).
  void open(ChatId chat, {bool fromRail = false}) {
    state = chat;
    ref
        .read(typeInProvider.notifier)
        ._ask(
          fromRail && ref.read(windowFrameProvider) != null
              ? TypeIn._(chat)
              : null,
        );
    ref.read(newChatProvider.notifier).leave();
    ref.read(openScreenProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
    ref.read(bringInProvider.notifier).leave();
    ref.read(rolesViewProvider.notifier).leave();
  }

  /// Opens none, as a new chat takes the chat area.
  void close() {
    ref.read(openScreenProvider.notifier).close();
    ref.read(typeInProvider.notifier)._ask(null);
    state = null;
  }
}

/// An ask that [chat]'s composer take the keys, or the box of its thread
/// [thread]. Each is one of its own, so that a second click on the open
/// chat's row asks again.
final class TypeIn {
  TypeIn._(this.chat, [this.thread]);

  final ChatId chat;

  /// The chat's thread whose box takes the keys; null for its composer.
  final ChatThreadId? thread;
}

/// Where the keys go as the open chat shows: into its composer, once its
/// row in the rail opened it on the desktop ([OpenChat.open]), or into the
/// box what you queued came back to on the phone ([editQueued]), until
/// another chat opens; null while none is asked.
final typeInProvider = NotifierProvider<TypeInChat, TypeIn?>(TypeInChat.new);

class TypeInChat extends Notifier<TypeIn?> {
  @override
  TypeIn? build() => null;

  /// Asks [chat]'s composer to take the keys, or the box of its thread
  /// [thread], as a tap on a queued line does on the phone ([editQueued]).
  void ask(ChatId chat, {ChatThreadId? thread}) => _ask(TypeIn._(chat, thread));

  void _ask(TypeIn? ask) => state = ask;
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
