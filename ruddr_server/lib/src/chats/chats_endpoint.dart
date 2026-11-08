import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The rail's rows (SPEC §12.3).
class ChatsEndpoint extends Endpoint {
  /// Every chat, the most recently active first, then each change.
  Stream<ChatListEvent> watchList(Session session) =>
      CommandServices.chatList.watchList();
}
