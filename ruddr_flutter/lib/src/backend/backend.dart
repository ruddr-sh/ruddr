import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/chat.dart';
import '../model/thread.dart';

/// What the window reads from the server (SPEC §12.3), behind one interface.
abstract interface class Backend {
  /// Every chat: the list now, then the list again after each change.
  Stream<List<Chat>> watchChats();

  /// A page of [chat]'s thread: its newest, or the one that ends where
  /// [before] says.
  Future<ThreadPage> page(ChatId chat, {String? before});

  /// What [chat]'s thread gains and loses from now on, after the messages
  /// queued now, which no page holds: each new item, each item that changes,
  /// such as a call whose result came, and each queued message the agent
  /// took.
  Stream<ThreadChange> watchThread(ChatId chat);

  /// Sends [text] to [chat]'s agent, straight in even while it works: it
  /// takes it at its next step (shell.md, *Send as in the TUI*).
  Future<void> send(ChatId chat, String text);

  /// Presses [chat]'s agent's stop key, which ends its turn: what you queued
  /// goes in as its next one (SPEC §9.4).
  Future<void> interrupt(ChatId chat);

  /// Starts [kind]'s agent in [folder] with [task] as its first message, in a
  /// new chat whose avatar is drawn from [seed], and returns that chat.
  Future<ChatId> launch({
    required AgentKind kind,
    required String folder,
    required String task,
    required String seed,
  });
}

/// The backend the app runs on, which `main` sets.
final backendProvider = Provider<Backend>(
  (ref) => throw UnimplementedError('The app sets its backend at startup.'),
);

/// Every chat. Until the first list arrives, and while the backend fails,
/// there are none to show.
final chatsProvider = StreamProvider<List<Chat>>(
  (ref) => ref.watch(backendProvider).watchChats(),
);
