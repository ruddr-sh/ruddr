/// One of the lines a chat's agent is owed from beside the decisions: as a
/// watch prints it, with its time, and the id its source keeps it by.
typedef OwedLine = ({int id, DateTime at, String line});

/// A source of lines a chat's agent is owed beside your notes and answers
/// (decisions.md): a member's asks, to its coordinator (S55), and a unit's
/// steps, to its members and its coordinator (S79). Each line goes once,
/// with your notes: through a watch that waits for it, else typed in as a
/// line of the `<ruddr-watch>` message (DecisionService).
abstract interface class OwedLines {
  /// The chats owed a new line, as it comes: their watch gives it, else
  /// it's typed in.
  Stream<int> get owed;

  /// Whether chat [chatId]'s agent is owed a line now.
  bool owes(int chatId);

  /// The lines chat [chatId]'s agent is owed now, as a watch prints them.
  List<OwedLine> owedTo(int chatId);

  /// Keeps that the lines [ids] went into their chats' agents.
  Future<void> given(Iterable<int> ids);
}
