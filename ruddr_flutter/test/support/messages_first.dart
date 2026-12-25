import 'package:ruddr_client/ruddr_client.dart' as wire;

import 'wire_fixtures.dart';

// What the server sends of a chat you open before the chats' models' stream
// has brought it (S728): its messages first, by a call of its own, and on
// the stream the word that the copy there holds them all.

/// [model], a chat's, as the server answers for it with its messages first:
/// every other part on its way with the stream's copy, which says that it
/// caught up by [key].
wire.ChatModel messagesFirst(wire.ChatModel model, {required String key}) =>
    model.copyWith(
      follows: [
        for (final part in wire.ChatModelPart.values)
          if (part != wire.ChatModelPart.unknown) part,
      ],
      answerKey: key,
    );

/// The stream's copy of chat [chat] caught up with the answer that [key]
/// names, the parts that [follows] names still on their way.
wire.ChatModelEvent caughtUpWith(
  int chat, {
  required String key,
  List<wire.ChatModelPart> follows = const [],
}) => wire.ChatModelEvent(
  kind: wire.ChatModelEventKind.follows,
  chatId: chat,
  follows: follows,
  answerKey: key,
);

/// The records of the page of chat [chat]'s history read at [before], all
/// in on the stream.
wire.ChatModelEvent pageRecordsIn(int chat, {required String before}) =>
    wire.ChatModelEvent(
      kind: wire.ChatModelEventKind.follows,
      chatId: chat,
      follows: [],
      before: before,
    );

/// The chats' list with Search first, then Retry fix.
wire.ChatListEvent get searchThenRetryFix => wire.ChatListEvent(
  kind: wire.ChatListEventKind.snapshot,
  rows: [
    retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8'),
    retryFixRow(),
  ],
);
