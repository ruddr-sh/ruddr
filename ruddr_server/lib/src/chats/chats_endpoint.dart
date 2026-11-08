import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The rail's rows (SPEC §12.3), and the chats' names (§19). Errors are
/// [AgentException]s.
class ChatsEndpoint extends Endpoint {
  /// Every chat, the most recently active first, then each change.
  Stream<ChatListEvent> watchList(Session session) =>
      RuddrServices.chatList.watchList();

  /// Names chat [chatId] [name], yours: its row shows it over its agent's
  /// titles, on every device. Null or blank clears it, and the latest title
  /// shows again. The last call wins.
  Future<void> rename(Session session, int chatId, String? name) =>
      RuddrServices.agents.rename(chatId, name);
}
