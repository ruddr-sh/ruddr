import '../generated/protocol.dart';

/// One of the lines a chat's agent is owed from beside the decisions: as
/// it's typed in, with its time, and the id its source keeps it by.
typedef OwedLine = ({int id, DateTime at, String line});

/// Where one of yours stands among all its agent is given
/// (DecisionService): when you sent it, as you wrote it or with the Send it
/// waited for (S81, S967); its place in that Send's batch, -1 for none; when
/// you wrote it; and its place in the order the server took yours since it
/// started, 0 for one from before.
typedef YoursStand = ({DateTime sent, int place, DateTime wrote, int taken});

/// One of yours a chat's agent is owed, a note, an answer, a write on a page
/// or a question on its state: where it stands among them ([YoursStand]); its
/// line as it's typed in, before its images; their paths; the command
/// that answers it, which ends its line, as an answer's settle does (L332);
/// and what stands under it all, as the draft for GitHub you edited there
/// (S979; ChatImages.watchLineWith).
typedef OwedOfYours = ({
  YoursStand stand,
  String line,
  List<String> paths,
  String? then,
  String? below,
});

/// Your questions on the chats' state (StateService), which go in with your
/// notes and answers, in their order, and wake a chat's agent as those do
/// (S893; DecisionService).
abstract interface class OwedQuestions {
  /// Whether chat [chatId]'s agent is owed one now.
  bool owes(int chatId);

  /// Those chat [chatId]'s agent is owed now, each block's in its order;
  /// and by block's row, the number of the latest of them. With [before], those
  /// you asked before then alone (S967).
  ({List<OwedOfYours> lines, Map<int, int> upTo}) owedTo(
    int chatId, {
    DateTime? before,
  });

  /// Keeps that each block's up to the number [upTo] names went into its
  /// chat's agent.
  Future<void> given(Map<int, int> upTo);
}

/// A source of lines a chat's agent is owed beside your notes and answers
/// (decisions.md): a member's asks, to its coordinator (S55), a unit's
/// steps, to its members and its coordinator (S79), and the wakes agents
/// asked for (S157). Each line goes once, with your notes: typed in as a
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

  /// As [OwedLines.given]; with [due], of runs due then alone: one due since is
  /// another run, owed still.
  @override
  Future<void> given(Iterable<int> ids, {DateTime? due});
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
