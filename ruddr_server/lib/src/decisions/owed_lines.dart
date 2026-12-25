import '../generated/protocol.dart';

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

/// The runs chats' agents are owed (S682; Routines), each a message whole,
/// typed in by itself.
abstract interface class OwedRuns implements OwedLines {
  /// Run [id] as it goes into its chat's agent now, as [owedTo] has it, or
  /// in other words where its routine starts its chat fresh and it can't
  /// (S705). Null when it doesn't go in now, as where its chat starts fresh
  /// first, whose new session takes it once it's ready.
  Future<String?> textOf(int id);
}

/// The lines owed that say an agent's review can't be read (S712; Wakes):
/// a PR's opens once GitHub says what it is, and its code comes in after,
/// so what only its fetch finds is said to its agent then.
abstract interface class UnreadReviews implements OwedLines {
  /// Owes chat [chatId]'s agent that its review on [topic] can't be read,
  /// in the words [why]: once for each [cause] [since] it last asked you to
  /// look at it, or ever with none, after a restart too, whatever words the
  /// same cause comes in next.
  Future<void> unread(
    int chatId,
    String topic,
    String why, {
    required UnreadCause cause,
    DateTime? since,
  });
}
