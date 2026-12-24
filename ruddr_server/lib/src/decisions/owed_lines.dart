/// One of the lines a chat's agent is owed from beside the decisions: as
/// it's typed in, with its time, and the id its source keeps it by.
typedef OwedLine = ({int id, DateTime at, String line});

/// A source of lines a chat's agent is owed beside your notes and answers
/// (decisions.md): a member's asks, to its coordinator (S55), a unit's
/// steps, to its members and its coordinator (S79), the wakes agents
/// asked for (S157), and a skill changed since a session loaded it
/// (S289). Each line goes once, with your notes: typed in as a
/// line of the `<ruddr-watch>` message (DecisionService); a routine's run
/// alone is a message whole, typed in by itself, as it opens a turn
/// (S682).
abstract interface class OwedLines {
  /// The chats owed a new line, as it comes: it's typed in.
  Stream<int> get owed;

  /// Whether chat [chatId]'s agent is owed a line now.
  bool owes(int chatId);

  /// The lines chat [chatId]'s agent is owed now, as they're typed in.
  List<OwedLine> owedTo(int chatId);

  /// Keeps that the lines [ids] went into their chats' agents.
  Future<void> given(Iterable<int> ids);
}
