import '../agents/agent_service.dart' show WithSession;
import '../generated/protocol.dart';
import '../transcripts/goal_book.dart';

/// The goals each chat's agent met that only its agent's own store says so of
/// (S534; [MetGoal]), each a line that closes its goal in its chat's thread: a
/// row as the chat's goal is read, once the turn that met it is over
/// ([GoalStand]'s `met`), and kept in memory for the thread's reads.
final class MetGoals {
  MetGoals({
    required this.withSession,
    required this.tellLine,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final WithSession withSession;

  /// Shows a line in chat `chatId`'s thread now (AgentService.tellLine).
  final void Function(int chatId, ChatItem line) tellLine;
  final void Function(String message) _log;

  final _byChat = <int, List<MetGoal>>{};

  /// Reads the rows kept.
  Future<void> start() async {
    final rows = await withSession(
      (session) => MetGoal.db.find(session, orderBy: (t) => t.at),
    );
    _byChat.clear();
    for (final row in rows) {
      (_byChat[row.chatId] ??= []).add(row);
    }
  }

  /// Chat [chatId]'s lines of them, oldest first.
  List<ChatItem> linesOf(int chatId) => [
    for (final row in _byChat[chatId] ?? const <MetGoal>[]) _lineOf(row),
  ];

  /// Keeps chat [chatId]'s goal [met], once, and shows its line, but for one a
  /// turn went by since: an open thread takes what comes at its end, and that
  /// line's place is before it, where the thread's next read has it. One the
  /// database refuses is logged, and kept as the chat's goal is next read.
  Future<void> take(int chatId, UnsaidMet met) async {
    final (:goal, :closesAt, :since) = met;
    final rows = _byChat[chatId] ??= [];
    if (rows.any((row) => row.metAt == goal.at)) return;
    final MetGoal row;
    try {
      row = await withSession(
        (session) => MetGoal.db.insertRow(
          session,
          MetGoal(
            chatId: chatId,
            metAt: goal.at,
            at: closesAt,
            durationMs: goal.workedMs,
            tokens: goal.tokens,
          ),
        ),
      );
    } on Object catch (error) {
      _log('could not keep chat $chatId\'s goal met: $error');
      return;
    }
    rows.add(row);
    if (!since) tellLine(chatId, _lineOf(row));
  }

  /// Forgets chats [ids], deleted, whose rows went with them (S101).
  void forgetChats(Iterable<int> ids) => ids.forEach(_byChat.remove);

  /// [row]'s line, the server's own, no line of a transcript's.
  static ChatItem _lineOf(MetGoal row) => goalNotice(
    id: 'goal-met:${row.id}',
    at: row.at,
    line: GoalLine(
      step: GoalStep.met,
      loop: false,
      by: GoalActor.agent,
      durationMs: row.durationMs,
      tokens: row.tokens,
    ),
  ).copyWith(fromTranscript: null);
}
