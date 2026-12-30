import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_thread.dart';
import '../model/pairing.dart';
import '../widgets/keys_ask.dart';
import 'bring_in.dart';
import 'chat_menu.dart' show chatActionsProvider;
import 'decisions_state.dart' show sidePanelProvider;
import 'first_minutes.dart' show firstMinutesKnownProvider;
import 'new_chat.dart';
import 'pairing_state.dart' show appPairingProvider;
import 'phone_line.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'window_frame.dart';

/// The chat a window opens with, which `main` sets from what started the
/// app: the one the last window had open, as a Reopen handed it over or as
/// that window kept it (A490), or none.
final startChatProvider = Provider<ChatId?>((ref) => null);

/// Whether [startChatProvider]'s chat was archived already as it was left.
final startChatArchivedProvider = Provider<bool>((ref) => false);

/// Where the new chat a window opens with starts, which `main` sets as it
/// sets [startChatProvider]: the last window had one open that you never
/// began (L633); null for none.
final startNewChatProvider = Provider<NewChatPlace?>((ref) => null);

/// The chat the window opens with, on its way until the server listed the
/// chats, whose model is read meanwhile, or [NewChat.id] for a new one
/// ([startNewChatProvider]); null once it came in, or won't, and once you
/// went elsewhere before it did.
final comingChatProvider = NotifierProvider<ComingChat, ChatId?>(
  ComingChat.new,
);

class ComingChat extends Notifier<ChatId?> {
  @override
  ChatId? build() => ref.read(startNewChatProvider) != null
      ? NewChat.id
      : ref.read(startChatProvider);

  void _settle() => state = null;
}

/// Which chat the window has open. The one the last window had open
/// ([startChatProvider]) comes in as a click brings it, once the server
/// listed the chats: none until then, and none where it's gone, or archived
/// since (opens-on/p1 A). A new chat you left open opens again as it does,
/// once the server listed a chat (L633): with none, a first start's minutes
/// and your running agents come before it ([firstMinutesProvider]).
final openChatIdProvider = NotifierProvider<OpenChat, ChatId?>(OpenChat.new);

class OpenChat extends Notifier<ChatId?> {
  @override
  ChatId? build() {
    if (ref.read(comingChatProvider) == null) return null;
    ref
      ..listen(chatsProvider, (_, _) => _come(), fireImmediately: true)
      ..listen(projectsProvider, (_, _) => _come());
    return null;
  }

  /// Brings in the chat on its way, once the server listed the chats, and
  /// the projects where one's view stands over it, or a new one starts in
  /// one, as a click would: after what the lists changed, never while the
  /// window builds with them.
  void _come() {
    bool listed() =>
        ref.read(chatsProvider).hasValue &&
        (ref.read(startRailProvider).page == null &&
                ref.read(startNewChatProvider) == null ||
            ref.read(projectsProvider).hasValue);
    if (ref.read(comingChatProvider) == null || !listed()) return;
    scheduleMicrotask(() {
      if (!ref.mounted) return;
      final comes = ref.read(comingChatProvider);
      if (comes == null) return;
      ref.read(comingChatProvider.notifier)._settle();
      final chats = ref.read(chatsProvider).value ?? const <Chat>[];
      if (comes == NewChat.id) {
        if (chats.isEmpty) return;
        ref
            .read(newChatProvider.notifier)
            .open(at: ref.read(startNewChatProvider));
        return;
      }
      final chat = chats.where((chat) => chat.id == comes).firstOrNull;
      if (chat == null) return;
      if (chat.archived && !ref.read(startChatArchivedProvider)) return;
      state = comes;
    });
  }

  /// Opens [chat] in the window, leaving a new chat, a screen, a project's
  /// view and Bring in; on the phone, over the screen that shows, and in
  /// place of what stands over its own thread ([PhoneLine]). The chat opens before the new chat goes, so that a new chat's view
  /// carries on as its chat's, never for a moment shown by neither. [fromRail], as its row in the list or in Needs you opens it,
  /// and Ctrl+Tab (A370), puts you in its composer on the desktop, to type
  /// at once; on the phone the keyboard would cover the thread (chat.md,
  /// *Opening a chat puts you in its composer*).
  void open(ChatId chat, {bool fromRail = false}) =>
      ref.opening(() => _open(chat, fromRail: fromRail), thread: chat);

  void _open(ChatId chat, {required bool fromRail}) {
    ref.read(comingChatProvider.notifier)._settle();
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
    ref.read(comingChatProvider.notifier)._settle();
    ref.read(openScreenProvider.notifier).close();
    ref.read(typeInProvider.notifier)._ask(null);
    state = null;
  }

  /// Shows [chat] again, or none, as the phone's Back goes back to where it
  /// was open ([PhoneLine.back]), leaving the rest to it.
  void backTo(ChatId? chat) {
    ref.read(comingChatProvider.notifier)._settle();
    ref.read(typeInProvider.notifier)._ask(null);
    state = chat;
  }
}

/// An ask that [chat]'s composer take the keys, or the box of its thread
/// [thread]. Each is one of its own, so that a second click on the open
/// chat's row asks again.
final class TypeIn extends KeysAsk {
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
/// (the shell page, emergency), or null while none is. One at rest with no
/// process ([Chat.asleep]) starts as its screen opens, whatever opens it: its
/// Resume is asked, and its terminal shows once it joins.
final openScreenProvider = NotifierProvider<OpenScreen, ChatId?>(
  OpenScreen.new,
);

class OpenScreen extends Notifier<ChatId?> {
  @override
  ChatId? build() => null;

  /// Shows [chat]'s agent's screen, as Open screen on its card does; on the
  /// phone, over the screen that shows, in place of what its chat held.
  void open(ChatId chat) => ref.opening(() {
    if (ref.read(phoneFrameProvider).stands) {
      ref.read(sidePanelProvider.notifier).close();
    }
    state = chat;
    _starts(chat);
  });

  /// Shows [chat]'s again, or none, as the phone's Back goes back to where
  /// it was open ([PhoneLine.back]).
  void backTo(ChatId? chat) {
    state = chat;
    if (chat != null) _starts(chat);
  }

  /// Asks [chat]'s Resume, where it's at rest with no process.
  void _starts(ChatId chat) {
    final row = ref
        .read(chatsProvider)
        .value
        ?.where((each) => each.id == chat)
        .firstOrNull;
    if (row == null || !row.asleep || row.resuming) return;
    ref.read(chatActionsProvider).resume(chat);
  }

  /// Goes back to the chat.
  void close() => state = null;
}

/// The open chat, or null while none is.
final openChatProvider = Provider<Chat?>((ref) {
  final id = ref.watch(openChatIdProvider);
  final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
  return chats.where((chat) => chat.id == id).firstOrNull;
});

/// What a window with no chat open leaves you to do (L620).
enum NoneOpen {
  /// Nothing yet: what it opens with may still come in by itself.
  comes,

  /// Nothing before you open your keyring, which asks for its password
  /// (A542).
  locked,

  /// To choose a chat of the list's, a new one you left with words among
  /// them ([draftRowsProvider]), or start a new one.
  choose,

  /// To start a new chat, the list holding none.
  start,
}

/// What the window leaves you to do while it has no chat open: nothing
/// said before it knows (loading.md, *No empty state before the view
/// knows*). It doesn't while the server hasn't listed the chats, while the
/// one the last window had open is on its way, and, with no chat at all,
/// while a first start's minutes, your running agents or the new chat they
/// go on to may still take its place.
final noneOpenProvider = Provider<NoneOpen>((ref) {
  final chats = ref.watch(chatsProvider).value;
  if (chats == null && ref.watch(appPairingProvider) == AppPairing.locked) {
    return NoneOpen.locked;
  }
  if (chats == null || ref.watch(comingChatProvider) != null) {
    return NoneOpen.comes;
  }
  if (chats.isNotEmpty || ref.watch(draftRowsProvider).isNotEmpty) {
    return NoneOpen.choose;
  }
  return ref.watch(firstMinutesKnownProvider) &&
          !ref.watch(bringInLooksProvider)
      ? NoneOpen.start
      : NoneOpen.comes;
});
