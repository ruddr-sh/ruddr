import 'dart:typed_data';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// One chat's history, live stream and draft (SPEC §6, §12.3, §12.4).
/// Errors are [AgentException]s.
class ChatEndpoint extends Endpoint {
  /// The page of the chat's history ending at [before], or its newest.
  Future<ChatPage> page(Session session, int chatId, {String? before}) =>
      RuddrServices.chats.page(chatId, before: before);

  /// `resync` first, then live items, status and turns.
  Stream<ChatEvent> watch(Session session, int chatId) async* {
    yield* RuddrServices.chats.watch(chatId);
  }

  /// Replaces chat [chatId]'s draft with [text], empty text clearing it:
  /// the last write wins, from any device. Answers with the draft stored
  /// and its number, which the chat's watchers get as a `draft` event.
  Future<ChatDraft> setDraft(Session session, int chatId, String text) =>
      RuddrServices.agents.setDraft(chatId, text);

  /// The bytes of chat [chatId]'s image [imageId], one a message of yours
  /// carried (S72), as its item's `images` names it: from the chat's own
  /// folder, never any other path; `notFound` for one that isn't there.
  Future<ByteData> image(Session session, int chatId, String imageId) =>
      RuddrServices.agents.image(chatId, imageId);
}
