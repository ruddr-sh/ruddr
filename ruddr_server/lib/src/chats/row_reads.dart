import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';

/// Where the chats' rows keep what they last read of their transcripts
/// (S301; startup.md, *The server keeps each chat row's last read*): one
/// [ChatRowRead] a chat, read back as the server starts.
abstract interface class RowReads {
  /// Every chat's kept read.
  Future<List<ChatRowRead>> load();

  /// Keeps [read] as its chat's, in place of the one before.
  Future<void> keep(ChatRowRead read);
}

/// The rows' reads in the database, as `run` keeps them.
final class DatabaseRowReads implements RowReads {
  DatabaseRowReads(this.withSession);

  final WithSession withSession;

  @override
  Future<List<ChatRowRead>> load() =>
      withSession((session) => ChatRowRead.db.find(session));

  @override
  Future<void> keep(ChatRowRead read) => withSession((session) async {
    final kept = await ChatRowRead.db.findFirstRow(
      session,
      where: (t) => t.chatId.equals(read.chatId),
    );
    if (kept == null) {
      await ChatRowRead.db.insertRow(session, read.copyWith(id: null));
    } else {
      await ChatRowRead.db.updateRow(session, read.copyWith(id: kept.id));
    }
  });
}
