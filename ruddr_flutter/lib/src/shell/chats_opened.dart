import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/chat.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import 'news.dart' show selectedChatProvider;
import 'open_chat.dart';

/// The chats opened in the window, the newest first, which Ctrl+Tab goes
/// back through (navigation.md, *Ctrl+Tab goes back to the chat you had
/// open before*; A370): each chat as it opens, any way it does, from the
/// list, a mention, Needs you or a key, comes first, but while Ctrl+Tab's
/// walk through them holds the order still; one archived or deleted drops
/// out, and comes back only as it opens again.
final chatsOpenedProvider = NotifierProvider<ChatsOpened, List<ChatId>>(
  ChatsOpened.new,
);

/// A walk through the chats opened, Ctrl held since its first Tab: the
/// order as it found it, and the chat it opened last.
final class _Walk {
  _Walk(this.order, this.at);

  final List<ChatId> order;

  /// Where in [order] the walk stands: the chat it opened last, or the one
  /// the chat area showed as it began; null while it began with none.
  int? at;

  ChatId? get reached => switch (at) {
    final at? => order[at],
    null => null,
  };
}

class ChatsOpened extends Notifier<List<ChatId>> {
  _Walk? _walk;

  @override
  List<ChatId> build() {
    ref.listen(openChatIdProvider, (_, chat) {
      if (chat == null) return;
      if (_walk case final walk? when walk.reached == chat) return;
      // A chat opened another way, as a click on its row, ends the walk.
      letGo();
      _first(chat);
    });
    ref.listen(chatsProvider, (before, now) {
      final chats = now.value;
      if (chats == null) return;
      // Those the list had open before and has no more: archived, or
      // deleted. One it never had yet, as a new chat's as it starts, stays.
      final open = {
        for (final chat in chats)
          if (!chat.archived) chat.id,
      };
      final gone = {
        for (final chat in before?.value ?? const <Chat>[])
          if (!chat.archived && !open.contains(chat.id)) chat.id,
      };
      if (gone.isEmpty) return;
      state = [
        for (final chat in state)
          if (!gone.contains(chat)) chat,
      ];
    });
    ref.onDispose(_stop);
    return [?ref.read(openChatIdProvider)];
  }

  void _first(ChatId chat) => state = [
    chat,
    for (final each in state)
      if (each != chat) each,
  ];

  /// Opens the chat [by] steps on from the one the chat area shows in the
  /// order: 1 one further back, as Ctrl+Tab, and -1 one toward the newest,
  /// as Ctrl+Shift+Tab, past either end around to the other. Held, each
  /// further Tab steps on from the one it opened, the order still, until
  /// Ctrl is let go. With no chat in the chat area, as a
  /// project's Overview shows, Ctrl+Tab opens the newest and Ctrl+Shift+Tab
  /// the oldest. An archived chat, and one deleted, is passed over; with no
  /// other chat to open, nothing. Each opens as its row in the list opens
  /// it, its composer taking the keys. The desktop's alone: on the phone's
  /// app, nothing, whatever its screen's size (navigation.md).
  void step(int by) {
    if (ref.read(onPhoneProvider)) return;
    final open = _openChats();
    if (open == null) return;
    final walk = _walk ?? _begin();
    final order = walk.order;
    final from = walk.reached;
    var at = walk.at;
    for (var tries = 0; tries < order.length; tries++) {
      at = switch (at) {
        final at? => (at + by) % order.length,
        null => by > 0 ? 0 : order.length - 1,
      };
      final chat = order[at];
      if (chat == from) return;
      if (!open.contains(chat)) continue;
      walk.at = at;
      if (_walk == null) {
        _walk = walk;
        HardwareKeyboard.instance.addHandler(_heard);
      }
      ref.read(openChatIdProvider.notifier).open(chat, fromRail: true);
      return;
    }
  }

  /// The chats the list holds, but those archived; null while it loads.
  Set<ChatId>? _openChats() => switch (ref.read(chatsProvider).value) {
    final chats? => {
      for (final chat in chats)
        if (!chat.archived) chat.id,
    },
    null => null,
  };

  /// A walk from the chat the chat area shows.
  _Walk _begin() {
    final order = List.of(state);
    final shown = ref.read(selectedChatProvider);
    final at = shown == null ? -1 : order.indexOf(shown);
    return _Walk(order, at < 0 ? null : at);
  }

  /// Ctrl is let go, or pressed anew in a page's view before its first Tab,
  /// as the page's script hands it on (`SiteKey.ctrlDown`): the walk ends,
  /// the chat it reached the newest, unless it was archived or deleted
  /// meanwhile, which keeps it out of the order.
  void letGo() {
    if (_walk == null) return;
    final reached = _walk!.reached;
    _stop();
    if (reached != null && (_openChats()?.contains(reached) ?? true)) {
      _first(reached);
    }
  }

  /// Ends the walk once Ctrl is let go, or once a key goes without it, or
  /// once Ctrl goes down anew after a release the window didn't hear, as
  /// one in a page's view, whose Ctrl+Tab its view hands on.
  bool _heard(KeyEvent event) {
    final again =
        event is KeyDownEvent &&
        !event.synthesized &&
        (event.logicalKey == LogicalKeyboardKey.controlLeft ||
            event.logicalKey == LogicalKeyboardKey.controlRight);
    if (again || !HardwareKeyboard.instance.isControlPressed) letGo();
    return false;
  }

  void _stop() {
    if (_walk == null) return;
    _walk = null;
    HardwareKeyboard.instance.removeHandler(_heard);
  }
}
