import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// One chat's history and live stream (SPEC §12.3, §12.4). Errors are
/// [AgentException]s.
class ChatEndpoint extends Endpoint {
  /// The page of the chat's history ending at [before], or its newest.
  Future<ChatPage> page(Session session, int chatId, {String? before}) =>
      CommandServices.chats.page(chatId, before: before);

  /// `resync` first, then live items, status and turns.
  Stream<ChatEvent> watch(Session session, int chatId) async* {
    yield* CommandServices.chats.watch(chatId);
  }
}
