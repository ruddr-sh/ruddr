import '../generated/protocol.dart';
import 'adapter.dart' show lineForm, turnStartOf;
import 'turn_failures.dart';

export 'turn_failures.dart' show TurnFailure;

/// What one transcript line means to the chat (SPEC §9.4, §9.5): at most one
/// chat item, or a mark the live tail follows.
sealed class TranscriptEntry {
  const TranscriptEntry();

  /// The message with images its line is, when its line names none of them, as
  /// Claude's: what Ruddr keeps of those it typed tells which they are (S919).
  /// Null for any other.
  ImagedLine? get imaged => null;

  /// Whether it's its agent's lone `·` ([agentWords]), by which it says that it
  /// has nothing more for you (S941), whatever else its line tells.
  bool get saysNothing => false;

  /// What its line tells came to a subagent of its agent's, whatever it draws,
  /// for an agent whose lines tell it beside its calls, as Codex's (S975). Null
  /// for any other.
  SubagentActivity? get subagent => null;
}

/// What an agent's record says a subagent came to: [started], [interacted] as
/// its agent sent it a message or a task, [interrupted] as its agent stopped its
/// turn, or [completed], each time a turn of its is over. One of Codex's that
/// failed has none known.
enum SubagentStep { started, interacted, interrupted, completed }

/// One of them (S975; [TranscriptEntry.subagent]): the [id] of the call that
/// made it, or of the subagent's turn that completed; the subagent's [thread],
/// which it goes by; its [name], short, since its task is encrypted; its
/// [model], told as it starts; and when, [at].
typedef SubagentActivity = ({
  String id,
  SubagentStep step,
  String thread,
  String name,
  String? model,
  DateTime at,
});

/// A message with images as Claude's line [id] holds it, written [at] (S919):
/// its [text], the placeholders of its images in it, and how many [images] it
/// has, null where its line doesn't tell, as a command's. [prompt] names it for the line of its images' paths ([ImageSources]);
/// one taken [midTurn] has none. A command's reads as [text], its name first.
typedef ImagedLine = ({
  String id,
  DateTime at,
  String text,
  int? images,
  String? prompt,
  bool midTurn,
});

/// A line with nothing for the chat. The server's typed note is one, with
/// [typedAt]: a message that went in, which starts its agent's turn
/// ([turnStartOf]).
final class Skipped extends TranscriptEntry {
  const Skipped({
    this.typedAt,
    this.sentAs,
    this.takenIn,
    this.ran,
    this.imaged,
    this.saysNothing = false,
    this.job,
    this.subagent,
  });

  @override
  final SubagentActivity? subagent;

  @override
  final ImagedLine? imaged;

  @override
  final bool saysNothing;

  /// The job whose end it tells, by the name [ItemEntry.leaves] gave it, for an
  /// agent that draws none (S941): Antigravity's task.
  final String? job;

  /// When the server's typed note it is went in (S211), a watch line, a
  /// mail's or a unit's step; null for any other line.
  final DateTime? typedAt;

  /// The message it is, as its agent recorded it, when it is one that went
  /// in (S220): the server's typed note, for every agent (S296), which
  /// proves the turn ask that typed it ([noteLineOf]).
  final SentAs? sentAs;

  /// The server's typed note it is, taken into the turn under way, as
  /// Claude's queued command's line records it (S296): its text as sent,
  /// and when the line was written. It starts no turn ([typedAt]), and
  /// takes nothing out of the queue ([sentAs]), which its `remove` did: it
  /// proves the turn ask that typed it ([noteLineOf]).
  final ({String text, DateTime at})? takenIn;

  /// The command it is, which its agent ran itself, beginning no turn, as it
  /// was typed, and when its line was written (S740): Claude's `/context`.
  /// What proves the message of yours that typed it, and all it asked for.
  final ({String text, DateTime at})? ran;
}

/// The server's typed note [entry]'s line holds, which draws nothing
/// (S296): its text as its agent recorded it, and when it went in or was
/// taken into the turn under way. What proves the turn ask that typed it,
/// as a drawn message's line proves one; null for any other line.
({String text, DateTime at})? noteLineOf(TranscriptEntry entry) =>
    switch (entry) {
      Skipped(:final typedAt?, :final sentAs?) => (
        text: sentAs.text,
        at: typedAt,
      ),
      Skipped(:final takenIn?) => takenIn,
      _ => null,
    };

/// What a message's line is in its agent's own queue (S220): the text its
/// `enqueue` recorded, as its adapter finds it in the line, such as
/// Claude's line of another session's message, which holds it between
/// words of its own. The line is the queued message's way in: it takes
/// that message out of the queue ([takes]). A message's words are its
/// identity there: two queued with the same words are the same to it.
final class SentAs {
  const SentAs(this.text);

  final String text;

  /// Whether this line is the message queued as [queued]: the same words,
  /// as a line and what was typed are compared ([lineForm], S340).
  bool takes(String queued) => lineForm(text) == lineForm(queued);
}

/// The message [entry]'s line is in its agent's own queue (S220), when it
/// is one that went in.
SentAs? sentAsOf(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final sentAs) || Skipped(:final sentAs) => sentAs,
  _ => null,
};

/// A line drawn as [item].
final class ItemEntry extends TranscriptEntry {
  const ItemEntry(
    this.item, {
    this.transient = false,
    this.context,
    this.peer,
    this.images,
    this.after = const [],
    this.notes = const [],
    this.placed = false,
    this.failure,
    this.startsTurn = false,
    this.typedIn = false,
    this.sentAs,
    this.endsTurn = false,
    this.callsInTranscript = false,
    this.callCut = false,
    this.endsSession,
    this.pollsSession,
    this.pollsCell,
    this.parentLine,
    this.endsCall,
    this.imaged,
    this.leaves,
    this.subagent,
  });

  final ChatItem item;

  @override
  final SubagentActivity? subagent;

  /// The job its line says runs on past its call, by the name its end gives it
  /// ([Skipped.job]), for an agent whose end names no call (S941): Antigravity's
  /// task.
  final String? leaves;

  @override
  final ImagedLine? imaged;

  /// The id of the line its agent wrote it after, as its line names its
  /// parent (S549): Claude's informational line's `parentUuid`, which a
  /// usage limit's API error line is the parent of; null for any other.
  final String? parentLine;

  /// The transient call its line ends as it draws [item], as an output that
  /// tells something of its own, Codex's of the call that met its goal
  /// (S534): every reader takes that call's end as an output's that draws
  /// nothing.
  final CallEnded? endsCall;

  /// The session whose command its line's record ends, as Codex's
  /// CommandExecution names its `process_id` (S58): one a call left
  /// running, its output naming it ([CallEnded.session]), whose ended
  /// line this record takes the place of (S321).
  final String? endsSession;

  /// The session whose command its line's call polls, as Codex's
  /// write_stdin names its `session_id` (S58): one a call left running,
  /// whose command the poll waits on (S321).
  final String? pollsSession;

  /// The cell its line's call polls, as Codex's `wait` names its `cell_id`
  /// (S360): an `exec` script still running past its yield, whose output,
  /// as each poll's, is its exec call's.
  final String? pollsCell;

  /// Whether the call ids its items carry are its transcript's alone, as
  /// Antigravity's, made of its steps' indices, which start again in each
  /// conversation (S259, round 2): a reader that knows which transcript its
  /// line is in gives each its transcript's key after it ([inTranscript]),
  /// so a result answers its own conversation's call, never another's.
  final bool callsInTranscript;

  /// Whether the result it holds is of a call cut short (S732), as
  /// Antigravity writes one as its terminal ends: the call runs no more,
  /// and never came to its end, so a pause that cut it names it as its agent
  /// is back (TranscriptService.callsAtEnd).
  final bool callCut;

  /// Whether its line ends its turn as it draws [item] (S259), as
  /// Antigravity's reply does: a planner's step that calls no tool, its
  /// executor's normal completion, with no line of its own for the end.
  /// [turnEndIn] reads it as a [TurnFinished] at [item]'s time, on its
  /// [failure] when it tells one.
  final bool endsTurn;

  /// The message its line is, as its agent's own queue recorded it, when
  /// it is one that went in (S220): yours, another agent's, or a
  /// background task's notice.
  final SentAs? sentAs;

  /// Whether its line is a message that went into its agent (S211): yours,
  /// another agent's, or a note hc or the server typed, which starts its
  /// turn ([turnStartOf]). A message Claude takes into the turn under way,
  /// its queued command's attachment, isn't one: it goes on in that turn.
  final bool typedIn;

  /// Whether its line begins a turn nothing typed, as Claude's background
  /// task's notice does once Claude takes it at its prompt, labelled
  /// `task-notification` (compaction.md, At rest): that turn holds rest
  /// until its end, as a typed one does.
  final bool startsTurn;

  /// The failure the line tells as it ends its turn short (S146): Claude's
  /// API error line, which draws its words as the agent's.
  final TurnFailure? failure;

  /// Whether [item]'s line carries no id of its own, as Claude's
  /// frame-link (S105): a reader that knows where the line lies, a page or
  /// the live tail, gives [item] its line's place after its id
  /// ([placedAt]), so each such line draws an item of its own, under the
  /// same id however it's read.
  final bool placed;

  /// The items drawn right after [item], in order, from the same line:
  /// the other messages that Claude's box joined into one (L103, S697),
  /// when [item] is your words of it or its first; each file but the first
  /// a Codex patch changed (L220), when [item] is its first's line.
  final List<ChatItem> after;

  /// The server's typed notes that Claude's box joined to what its line
  /// draws (S697), each as it was sent: they draw nothing, and prove the
  /// turn asks that typed them ([noteLinesOf]).
  final List<String> notes;

  /// The images a message of yours holds, when it holds any (S72): [item]
  /// draws each as `[image]` after its words until the server finds the
  /// chat's own among them.
  final MessageImages? images;

  /// This entry, drawing [item] instead, and a message that went in or not
  /// as [typedIn] says, when it says.
  ItemEntry drawing(ChatItem item, {bool? typedIn}) => ItemEntry(
    item,
    transient: transient,
    context: context,
    peer: peer,
    images: images,
    after: after,
    notes: notes,
    placed: placed,
    failure: failure,
    startsTurn: startsTurn,
    typedIn: typedIn ?? this.typedIn,
    sentAs: sentAs,
    endsTurn: endsTurn,
    callsInTranscript: callsInTranscript,
    callCut: callCut,
    endsSession: endsSession,
    pollsSession: pollsSession,
    pollsCell: pollsCell,
    parentLine: parentLine,
    endsCall: endsCall,
    imaged: imaged,
    leaves: leaves,
    subagent: subagent,
  );

  /// This entry, drawing [after] after its item.
  ItemEntry followedBy(List<ChatItem> after) => ItemEntry(
    item,
    transient: transient,
    context: context,
    peer: peer,
    images: images,
    after: after,
    notes: notes,
    placed: placed,
    failure: failure,
    startsTurn: startsTurn,
    typedIn: typedIn,
    sentAs: sentAs,
    endsTurn: endsTurn,
    callsInTranscript: callsInTranscript,
    callCut: callCut,
    endsSession: endsSession,
    pollsSession: pollsSession,
    pollsCell: pollsCell,
    parentLine: parentLine,
    endsCall: endsCall,
    imaged: imaged,
    leaves: leaves,
    subagent: subagent,
  );

  /// This entry, its line's message, whose images it doesn't name, [imaged].
  ItemEntry holding(ImagedLine imaged) => ItemEntry(
    item,
    transient: transient,
    context: context,
    peer: peer,
    images: images,
    after: after,
    notes: notes,
    placed: placed,
    failure: failure,
    startsTurn: startsTurn,
    typedIn: typedIn,
    sentAs: sentAs,
    endsTurn: endsTurn,
    callsInTranscript: callsInTranscript,
    callCut: callCut,
    endsSession: endsSession,
    pollsSession: pollsSession,
    pollsCell: pollsCell,
    parentLine: parentLine,
    endsCall: endsCall,
    imaged: imaged,
    leaves: leaves,
    subagent: subagent,
  );

  /// This entry, its line the message [sentAs] in its agent's own queue
  /// (S220).
  ItemEntry sent(SentAs sentAs) => ItemEntry(
    item,
    transient: transient,
    context: context,
    peer: peer,
    images: images,
    after: after,
    notes: notes,
    placed: placed,
    failure: failure,
    startsTurn: startsTurn,
    typedIn: typedIn,
    sentAs: sentAs,
    endsTurn: endsTurn,
    callsInTranscript: callsInTranscript,
    callCut: callCut,
    endsSession: endsSession,
    pollsSession: pollsSession,
    pollsCell: pollsCell,
    parentLine: parentLine,
    endsCall: endsCall,
    imaged: imaged,
    leaves: leaves,
    subagent: subagent,
  );

  /// The other Claude session a message from it, or a message to it,
  /// names (S49): its process, and its socket, for the server to find its
  /// chat.
  final PeerSession? peer;

  /// Drawn only until its call ends ([CallEnded] with its `toolCallId`):
  /// Codex's call lines, whose CommandExecution item carries the result.
  /// One whose output names a session it left running stands ended until
  /// that session's record takes its place (S321).
  final bool transient;

  /// The agent's context the line tells, as Claude's assistant lines do.
  final ContextReading? context;
}

/// [entry], read from the line that starts at [offset] in transcript [key]:
/// a [ItemEntry.placed] item takes that place after its id, as a line too
/// large to read takes it for its stub's (S105); and its call ids take
/// [key], as [inTranscript] gives it.
TranscriptEntry placedAt(TranscriptEntry entry, String key, int offset) =>
    switch (inTranscript(entry, key)) {
      final ItemEntry entry when entry.placed => entry.drawing(
        entry.item.copyWith(id: '${entry.item.id}@$key@$offset'),
      ),
      final entry => entry,
    };

/// [entry], read from transcript [key]: an
/// [ItemEntry.callsInTranscript] entry's call ids, its calls' and its
/// results', each with [key] after it, so they're its transcript's alone.
TranscriptEntry inTranscript(TranscriptEntry entry, String key) {
  if (entry is! ItemEntry || !entry.callsInTranscript) return entry;
  ChatItem called(ChatItem item) => switch (item.toolCallId) {
    final call? => item.copyWith(toolCallId: '$call@$key'),
    null => item,
  };
  return entry.drawing(called(entry.item)).followedBy([
    for (final each in entry.after) called(each),
  ]);
}

/// The images a message of yours holds, as its line tells them (S72): its
/// [words] alone, and for each image, in order, the path its line names, as
/// Codex's `local_image` does, or null where it names none, as Claude's
/// image blocks. Claude names the paths of a message it took at rest on a
/// line of its own after it, [ImageSources] with the same [prompt]; one it
/// took mid-turn has no [prompt], and its paths are named nowhere.
final class MessageImages {
  const MessageImages({
    required this.words,
    required this.paths,
    this.prompt,
    this.places,
  });

  final String words;
  final List<String?> paths;
  final String? prompt;

  /// Where they stand among all the images its line holds, when an ask's or a
  /// routine's run's stand there too (S918); null for all of them.
  final List<int>? places;

  /// Those of [all], one for each image the line holds, that are its own.
  List<T?> ownOf<T>(List<T?> all) => switch (places) {
    final places? => [
      for (final place in places) place < all.length ? all[place] : null,
    ],
    null => all,
  };
}

/// Claude's line after a message it took at rest whose images came from
/// paths (S72, probe 17): those [paths], in order, for its message
/// [prompt]. Draws nothing.
final class ImageSources extends TranscriptEntry {
  const ImageSources({required this.prompt, required this.paths});

  final String prompt;
  final List<String> paths;
}

/// Another Claude session, as a peer message names it: its process and its
/// socket.
typedef PeerSession = ({int? pid, String? socket});

/// What a line tells of its request's tokens, as its program reads them
/// once for both of their readers (S357): those it [input], its cache's
/// included, which is its context (SPEC §22; [ContextReading]), and those
/// it [output], which its report counts besides (ChatTokensReader).
typedef RequestUsage = ({int input, int output});

/// The agent's context as a line tells it (SPEC §22): its size in
/// [tokens], and, when the line names them, the [model] it ran on and the
/// [window] it is measured against.
final class ContextReading {
  const ContextReading({
    required this.tokens,
    required this.at,
    this.model,
    this.window,
  });

  final int tokens;
  final DateTime at;

  /// Claude's model, whose auto-compact window the settings may set.
  final String? model;

  /// Codex's model window.
  final int? window;
}

/// A line that draws nothing and tells the agent's context: Codex's
/// `token_count`, or a reply of Claude's that is no item, as its lone `·`.
final class ContextEntry extends TranscriptEntry {
  const ContextEntry(this.reading, {this.saysNothing = false});

  final ContextReading reading;

  @override
  final bool saysNothing;
}

/// A call's output that draws nothing itself: it ends the transient item of
/// [callId].
final class CallEnded extends TranscriptEntry {
  const CallEnded(this.callId, {this.session, this.cell, this.at});

  final String callId;

  /// When its line was written.
  final DateTime? at;

  /// The session its output names, as Codex's `exec` prints one for a
  /// command it gave a short yield (S58): left running past the call, its
  /// call stands ended until that session's record lands
  /// ([ItemEntry.endsSession]; S321), unless that record came after the
  /// call, a command it waited on, or the call only polls one.
  final String? session;

  /// The cell its output says still runs, as Codex's `exec` and `wait` say
  /// `Script running with cell ID <n>` (S360): its script, yielded, runs
  /// on, polled by `wait` ([ItemEntry.pollsCell]); null for an output that
  /// says it ended.
  final String? cell;
}

/// The transcript's end-of-turn marker (§9.6): Claude's
/// `system/turn_duration`, Codex's `event_msg/task_complete`.
final class TurnFinished extends TranscriptEntry {
  const TurnFinished({
    required this.at,
    this.duration,
    this.failure,
    this.before = 0,
  });

  final DateTime at;
  final Duration? duration;

  /// Why the turn it ends failed, when it did (S146): Codex's
  /// `task_complete` with an `error`.
  final TurnFailure? failure;

  /// How many of the messages above its line it comes before (S674): 0 for
  /// one that stands where it's written, as every agent's but one read late
  /// (TranscriptMirror.placed).
  final int before;
}

/// The end [entry] tells of a turn before the newest message above it, read
/// late ([TurnFinished.before]; S674); null for every other line. The turn its
/// line is in goes on: it's a line in it, never its end (S854, S873), so only
/// who wants that earlier turn's end asks for it, a reader that goes back
/// through [LateEnds].
TurnFinished? lateEndIn(TranscriptEntry entry) => switch (entry) {
  TurnFinished(before: > 0) => entry,
  _ => null,
};

/// Where an end read late stands that comes [before] messages ([lateEndIn]),
/// as a reader reading on has their lines start at [begun], one at least: past
/// the line above the first of them, or of those it read, where it read fewer.
int lateEndAt(List<int> begun, int before) =>
    (before > begun.length ? begun.first : begun[begun.length - before]) - 1;

/// The ends read late ([lateEndIn]) that a reader going back has passed, each
/// until it reaches where that end stands: above the first of the messages it
/// comes before.
final class LateEnds {
  /// Each with how many of those messages are still to come.
  final _above = <({TurnFinished end, int messages})>[];

  /// Whether the place of one is still to be reached.
  bool get pending => _above.isNotEmpty;

  /// Takes [entry], its line older than every one taken so far. Returns the
  /// ends that stand right above that line, the newest first.
  List<TurnFinished> take(TranscriptEntry entry) {
    if (lateEndIn(entry) case final end?) {
      _above.add((end: end, messages: end.before));
      return const [];
    }
    if (_above.isEmpty || turnStartOf(entry) == null) return const [];
    final left = [
      for (final (:end, :messages) in _above)
        (end: end, messages: messages - 1),
    ];
    _above
      ..clear()
      ..addAll(left.where((it) => it.messages > 0));
    return [
      for (final (:end, :messages) in left)
        if (messages == 0) end,
    ];
  }

  /// Lets go of those still to be reached, as their transcript starts.
  void clear() => _above.clear();
}

/// The end of the turn [entry]'s line is in, the one place every reader asks
/// (S259): a [TurnFinished] as it is, or the end of an [ItemEntry] whose line
/// ends its turn as it draws its item ([ItemEntry.endsTurn]), at its item's
/// time, on its failure; null for an entry that ends none, one that tells an
/// earlier turn's end among them ([lateEndIn]). A reader takes such an item
/// and its end both, the item first.
TurnFinished? turnEndIn(TranscriptEntry entry) => switch (entry) {
  TurnFinished(before: > 0) => null,
  TurnFinished() => entry,
  ItemEntry(endsTurn: true, :final item, :final failure) => TurnFinished(
    at: item.at,
    failure: failure,
  ),
  _ => null,
};

/// When [entry]'s line was written, as it dates itself; null for a line
/// that tells none.
DateTime? writtenAt(TranscriptEntry entry) => switch (entry) {
  ItemEntry(:final item) => item.at,
  CallEnded(:final at) || TurnAborted(:final at) => at,
  TurnFinished(:final at) || Enqueued(:final at) => at,
  ContextEntry(:final reading) => reading.at,
  _ => null,
};

/// The calls [entry]'s line ends, by their ids (S279): each result it
/// draws, its item's or one after it, answers its call ([ChatItem.
/// toolCallId]); a [CallEnded] ends its transient call, on a line that
/// draws an item too ([ItemEntry.endsCall]). Its turn's end,
/// which ends every call its turn left running, is [turnEndIn]'s.
List<String> callEndsIn(TranscriptEntry entry) => switch (entry) {
  CallEnded(:final callId) => [callId],
  ItemEntry(:final item, :final after, :final endsCall) => [
    for (final each in [item, ...after])
      if (each.kind == ChatItemKind.toolResult) ?each.toolCallId,
    ?endsCall?.callId,
  ],
  _ => const [],
};

/// Which calls run, by the one rule (S279; the coordinator's ruling on
/// S259): a call stops running at whichever comes first, its result or
/// its [CallEnded] ([callEndsIn]), its turn's end ([turnEndIn]), or the
/// chat moving past its transcript. Every reader takes it from here, and
/// keeps no check of its own.
///
/// - Reading on, oldest first, as the tail reads ([take], [turnEnded],
///   [gone]): each call runs from its line until its end, which comes
///   back as its item, no longer running, for the reader to tell in its
///   place.
/// - Reading back, newest first, as the pager and the summary read
///   ([takeNewer], [movedPast], [of]): a call is drawn as what was read
///   after it leaves it.
final class RunningCalls {
  /// The calls running, reading on, by their ids, oldest first.
  final _running = <String, ChatItem>{};

  /// Where the line that drew each of [_running] stands, as its reader tells.
  final _drawnAt = <String, int>{};

  /// Those of [_running] that run no command of their own (S58).
  final _noCommand = <String>{};

  /// Reading back: the calls whose own end was read, and whether a turn's
  /// end was, or the chat moved past the transcript being read.
  final _endedNewer = <String>{};
  var _turnEndNewer = false;

  /// Reading back: the ends read late whose place is still to be reached.
  final _late = LateEnds();

  /// Where the oldest line taken back stands; null before any. A page's
  /// look-ahead reads again what the page after it took, whose messages count
  /// once for [_late].
  int? _backTo;

  /// Whether [item] is a call drawn running.
  static bool runs(ChatItem item) =>
      item.kind == ChatItemKind.toolCall && item.running;

  static String _idOf(ChatItem call) => call.toolCallId ?? call.id;

  // Reading on.

  /// The calls running now, oldest first.
  List<ChatItem> get running => [..._running.values];

  /// Those of [running] that run a command, as a row shows them: never a
  /// poll that runs none of its own (S58).
  List<ChatItem> get commands => [
    for (final MapEntry(:key, :value) in _running.entries)
      if (!_noCommand.contains(key)) value,
  ];

  /// Takes [entry], the next line read on, [at] its offset, its [items] as
  /// the reader draws them, its item and those after it unless given: each call
  /// drawn running runs; then each call its line ends stops
  /// ([callEndsIn]), and with its turn's end ([turnEndIn]) every call
  /// running does, after what its line draws. Returns each call that
  /// stopped, oldest first, as its item, no longer running.
  List<ChatItem> take(
    TranscriptEntry entry, {
    required int at,
    List<ChatItem>? items,
  }) {
    if (entry is ItemEntry) {
      final drawn = items ?? [entry.item, ...entry.after];
      for (final item in drawn) {
        if (!runs(item)) continue;
        _running[_idOf(item)] = item;
        _drawnAt[_idOf(item)] = at;
        // A poll runs none of its own (S321: [ChatItem.noStep]).
        if (item.noStep == true) _noCommand.add(_idOf(item));
      }
    }
    final stopped = [
      for (final id in callEndsIn(entry)) ?_stop(id),
    ];
    if (turnEndIn(entry) != null) stopped.addAll(turnEnded());
    return stopped;
  }

  /// Every call running stops, as its turn ended. Returns them, oldest
  /// first, each no longer running.
  List<ChatItem> turnEnded() {
    final stopped = [
      for (final call in _running.values) call.copyWith(running: false),
    ];
    _running.clear();
    _drawnAt.clear();
    _noCommand.clear();
    return stopped;
  }

  /// Every call drawn up to [end] stops, as an earlier turn's end read late
  /// stands there ([lateEndIn]; S873): the turn that goes on after it keeps
  /// its own. Returns them, oldest first, each no longer running.
  List<ChatItem> turnEndedAt(int end) => [
    for (final id in [..._running.keys])
      if (_drawnAt[id]! <= end) ?_stop(id),
  ];

  /// Every call running stops, as the chat moved past its transcript.
  /// Returns them, oldest first, each no longer running.
  List<ChatItem> gone() => turnEnded();

  ChatItem? _stop(String id) {
    _noCommand.remove(id);
    _drawnAt.remove(id);
    return _running.remove(id)?.copyWith(running: false);
  }

  // Reading back.

  /// Takes [entry], the next line read back, [at] its offset, newer than every
  /// call drawn after it: the calls its line ends ([callEndsIn]), and its
  /// turn's end ([turnEndIn]), which every call before it, and its own, ran
  /// into; so do those before the place of an earlier turn's, read late
  /// ([LateEnds]).
  void takeNewer(TranscriptEntry entry, {required int at}) {
    _endedNewer.addAll(callEndsIn(entry));
    if (turnEndIn(entry) != null) _turnEndNewer = true;
    if (_backTo case final taken? when at >= taken) return;
    _backTo = at;
    if (_late.take(entry).isNotEmpty) _turnEndNewer = true;
  }

  /// The chat moved past the transcript read back now, or a turn's end
  /// newer than it was read: every call in it ended.
  void movedPast() => _turnEndNewer = true;

  /// Whether [item]'s own end, its result or its [CallEnded], was read
  /// after it.
  bool answered(ChatItem item) =>
      _endedNewer.contains(item.toolCallId) || _endedNewer.contains(item.id);

  /// [item], read back, as what was read after it leaves it: a call that
  /// ended, by its own end or its turn's, no longer running.
  ChatItem of(ChatItem item) => runs(item) && (_turnEndNewer || answered(item))
      ? item.copyWith(running: false)
      : item;
}

/// A turn stopped short, with no turn end of its own (S82): Codex's
/// `event_msg/turn_aborted`, as its interrupt writes it (codex/
/// interrupted.jsonl's probe). It draws nothing; the turn it stops ends
/// unanswered, as an interrupt ends it (compaction.md, At rest). Claude's
/// interrupt draws its own line ([isInterrupt]).
final class TurnAborted extends TranscriptEntry {
  const TurnAborted({this.at});

  /// When its line was written, when it tells.
  final DateTime? at;
}

/// What the session runs on from here, as the agent names it (S85; the
/// second probe of docs/probes/s85-probe.txt): Codex's
/// `event_msg/thread_settings_applied`, at each resume and turn and at once
/// after a `/model`, its model's id and its reasoning effort.
final class RunsOnEntry extends TranscriptEntry {
  const RunsOnEntry({required this.model, required this.effort});

  final String model;
  final String effort;
}

/// The context window, in tokens, the session runs with from here, as its
/// agent names it apart from its readings: Grok's `runsOn`, the `context`
/// setting of the model its store takes (S348); Claude's `/autocompact`
/// output, the auto-compact window it set or names for the model it runs
/// on (S596), written [at]. Null where it names none, as for a model that
/// takes no such setting: its count shows alone; or where it's its agent's
/// own default, whose tokens it doesn't name ([auto]), as Claude's "set to
/// auto".
final class WindowEntry extends TranscriptEntry {
  const WindowEntry(this.window, {this.at, this.auto = false});

  final int? window;

  /// When its line was written, where it says.
  final DateTime? at;

  /// Whether it's its agent's own default, its tokens those it stands for
  /// on the model the session runs on (Claude's `auto`).
  final bool auto;
}

/// The chat's title: Claude's `ai-title`, the last one wins.
final class TitleEntry extends TranscriptEntry {
  const TitleEntry(this.title);

  final String title;
}

/// A message sent while the agent works, queued (Claude's
/// `queue-operation` `enqueue`, D11): yours, one another agent sent through
/// hc, a notice: Claude Code's own of a background task's end, or hc's
/// own, or the server's typed note (§25); or Claude's own, as its
/// `/rate-limit-options` or a scheduled task, or words typed into its
/// terminal. Its enqueue names no origin: only yours as Ruddr typed it
/// shows queued (S220; ChatTail's typedByRuddr); the others hold their
/// place in the queue (SPEC §9.4).
final class Enqueued extends TranscriptEntry {
  const Enqueued({
    required this.text,
    required this.at,
    this.fromAgent = false,
    this.notice = false,
    this.taskNotice = false,
    this.beginsNoTurn = false,
    this.typedNote = false,
    this.boxLines = 1,
    this.yourWords,
    this.images,
    this.ask,
    this.joined = const [],
    this.notes = const [],
    this.mails = const [],
  });

  final String text;
  final DateTime at;

  /// Your words alone, Claude's placeholders before them, when Claude's
  /// box joined other messages to them (L103, S697): what its queued item
  /// shows then, in place of [text].
  final String? yourWords;

  /// Your images in it, by their ids, where it's known which they are: none for
  /// an ask's (S918), and those Ruddr typed (S919), null for one that isn't the
  /// chat's. [yourWords] stand as you
  /// wrote them then: what reads as a placeholder there is your own words. Null
  /// where the placeholders before them alone tell.
  final List<String?>? images;

  /// The ask of yours in it, with words of your own ([askAmong]): [whole] as it
  /// was sent, with none of its images' placeholders, and its [note]; null for
  /// none (S900, S918).
  final ({String whole, String note})? ask;

  /// What Claude's box joined into it, each message but your words as it
  /// was sent: what Up types back into the agent, as it would each alone
  /// (L103, S57, S697). None for a message that is one.
  final List<String> joined;

  /// The server's typed notes in it, each as its agent recorded it: itself,
  /// or those Claude's box joined (S697).
  final List<String> notes;

  /// Other agents' messages in it, each as it was sent, out of hc's wrapper:
  /// itself, or those Claude's box joined (S752).
  final List<String> mails;

  /// Whether another agent sent it.
  final bool fromAgent;

  /// Whether it is a notice: Claude Code's of a background task's end, or
  /// hc's own.
  final bool notice;

  /// Whether it is Claude Code's notice of a background task's end, which
  /// Up never pulls back into the input (S57's probe).
  final bool taskNotice;

  /// Whether it's the notice of a command that an interrupt killed with its
  /// turn (S708's probe, on 2.1.358): Claude keeps it for your next message,
  /// and starts no turn for it, as it does for one that finished.
  final bool beginsNoTurn;

  /// The lines it takes in Claude's input box once Up pulls it back: each
  /// of its lines, and each paste one, as `[Pasted text #1 +5 lines]`
  /// (S57's probe).
  final int boxLines;

  /// Whether it is the server's typed note of your notes and answers on a
  /// decision (isTypedNote), or several joined: never your message.
  final bool typedNote;

  /// Whether it may be yours: none of the others its words tell. Only
  /// one Ruddr typed is (S220): Claude's own, as its `/rate-limit-options`
  /// or a scheduled task, never is, and its enqueue reads as this one's.
  bool get yours => !fromAgent && !notice && !typedNote;
}

/// A message leaves the queue (S56): one Claude's `dequeue` names none of,
/// taken at the turn's end or into the turn an Esc stopped, which the line
/// it turns into tells, or the turn's end ([SentAs], S220); or, with
/// [text], the first queued of that text: taken mid-turn (`remove`), or
/// pulled back into the input to edit (`popAll`, one per message). The line
/// that draws it, if any, comes on its own.
final class Dequeued extends TranscriptEntry {
  const Dequeued({
    this.text,
    this.pulled = false,
    this.midTurn = false,
    this.deliveryId,
  });

  /// The text of the message that leaves, as its [Enqueued.text] has it;
  /// null for a `dequeue`, which names none.
  final String? text;

  /// Whether Up pulled it back into the input (`popAll`, S57): no line
  /// draws it, and it may come back as a new message.
  final bool pulled;

  /// Whether the agent took it mid-turn (`remove`): its `queued_command`
  /// line draws it, that line's id [deliveryId] when the `remove` names it
  /// (SPEC §9.4).
  final bool midTurn;

  /// The id of the line that draws a message taken mid-turn, as its
  /// `remove` names it (`deliveryId`); null when it names none.
  final String? deliveryId;
}
