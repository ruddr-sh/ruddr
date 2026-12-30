import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../raw_columns.dart';
import 'beside_chats.dart';

/// Where the chats' rows keep what they last read of their transcripts
/// (S301; startup.md, *The server keeps each chat row's last read*): one
/// [ChatRowRead] a chat, read back as the server starts.
abstract interface class RowReads {
  /// Every chat's kept read.
  Future<List<ChatRowRead>> load();

  /// Keeps [reads], each as its chat's, in place of the one before, all at
  /// once.
  Future<void> keep(List<ChatRowRead> reads);
}

/// The rows' reads in the database, as `run` keeps them.
final class DatabaseRowReads implements RowReads {
  DatabaseRowReads(this.withSession);

  final WithSession withSession;

  /// Those of chats deleted before a delete took them go first (S863).
  @override
  Future<List<ChatRowRead>> load() => withSession((session) async {
    await session.db.unsafeExecute(
      'DELETE FROM "${ChatRowRead.t.tableName}" '
      'WHERE ${ChatRowRead.t.chatId.quoted} IN ('
      'SELECT ${Chat.t.id.quoted} FROM "${Chat.t.tableName}" '
      'WHERE ${Chat.t.deletedAt.quoted} IS NOT NULL)',
    );
    return ChatRowRead.db.find(session);
  });

  /// In one statement, whatever their number (S811); none of a chat that
  /// went, deleted, its read gone with it (S101).
  @override
  Future<void> keep(List<ChatRowRead> reads) => withSession(
    (session) => BesideChats.write(
      session,
      reads,
      chat: ChatRowRead.t.chatId,
      inPlaceOf: ChatRowRead.t.chatId,
    ),
  );
}
