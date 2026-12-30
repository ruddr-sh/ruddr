import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../generated/protocol.dart';
import '../reads_aside.dart' show CouldNot, LoopTurns, ReadsOver, readOnLoop;
import '../server_clock.dart';
import 'adapter.dart';
import 'answered.dart';
import 'entry.dart';
import 'file_tail.dart';
import 'launch_reads.dart' show BackgroundCommand, VersionNamed;
import 'line_machine.dart';
import 'packed_transcript.dart';
import 'pager.dart';
import 'thread_routing.dart';
import 'transcript_place.dart';
import 'turn_opener.dart';
import 'whole_at.dart';
import 'whose_turns.dart';
import 'words_to_you.dart';

/// What the live tail of a chat tells (SPEC §9.3).
sealed class TailEvent {
  const TailEvent();
}

/// New items, oldest first, and the ids of items that went: queued messages
/// the agent took, Esc put back or Up pulled back, and Codex calls that
/// ended. [pulledIds] names again those Up pulled back into Claude's input
/// (`popAll`, S57), which no line draws. [ended] holds the calls that
/// stopped running (S279; [RunningCalls]), each as its item, no longer
/// running, to settle in its place wherever it's held: never a new line.
/// [places] tells where the line that draws each new one stands, by its id
/// (S674); none for one sent again.
final class TailItems extends TailEvent {
  const TailItems(
    this.items,
    this.removedIds, {
    this.pulledIds = const [],
    this.ended = const [],
    this.places = const {},
  });

  final Map<String, TranscriptPlace> places;

  final List<ChatItem> items;
  final List<String> removedIds;
  final List<String> pulledIds;
  final List<ChatItem> ended;
}

/// The calls its transcript's open turn runs as the tail starts on it,
/// oldest first, as its read back found them (S279; [RunningCalls]),
/// told before any line it reads on: those that run a command, as a row
/// shows them, never a poll that runs none (S58). None for a transcript
/// it reads from its start.
final class TailCallsRunning extends TailEvent {
  const TailCallsRunning(this.calls);

  final List<ChatItem> calls;
}

/// A message left the agent's own queue: taken, or with [pulled], pulled
/// back into Claude's input by Up (S57). Taken mid-turn, its `remove` tells
/// it; taken at a prompt, the line it turns into, or the `dequeue` that
/// leaves Claude's queue empty, or by the turn's end, when Claude has taken
/// its whole queue (S220).
final class TailDequeued extends TailEvent {
  const TailDequeued(this.message, {required this.pulled, this.line});

  final QueuedMessage message;
  final bool pulled;

  /// The id of the line that told it, `<key>@<offset>` as for any line
  /// with no id of its own: what a proof of it spends once (S207).
  final String? line;
}

/// Whose a message in the agent's own queue is, as Ruddr knows it (S220).
enum QueuedFrom {
  /// Yours, as Ruddr typed it: its queued item shows it.
  you,

  /// Another agent's, through hc or from another Claude session.
  agent,

  /// Ruddr's own: hc's notice, or the server's typed note or resume.
  ruddr,

  /// Claude Code's notice of a background task's end.
  task,

  /// None Ruddr typed: Claude's own, as its `/rate-limit-options` or a
  /// scheduled task, or words typed into its terminal. Its enqueue names no
  /// origin, so it never shows, and nothing types it into the agent again.
  unknown,
}

/// One message in the agent's own queue, as its `enqueue` recorded it.
final class QueuedMessage {
  QueuedMessage({
    required this.text,
    this.at,
    this.item,
    this.taskNotice = false,
    this.beginsNoTurn = false,
    this.boxLines = 1,
    this.joined = const [],
    this.from = QueuedFrom.unknown,
    this.place,
    this.ask,
  });

  /// Where its enqueue stands (S674).
  final TranscriptPlace? place;

  /// Whose it is (S220).
  final QueuedFrom from;

  /// Whether it goes into the agent again once its queue goes: yours,
  /// another agent's or Ruddr's own, never a task's notice nor one Ruddr
  /// didn't type (S220): Up's and a restart's at a limit.
  bool get typedAgain =>
      from == QueuedFrom.you ||
      from == QueuedFrom.agent ||
      from == QueuedFrom.ruddr;

  /// Its text as it was sent (SPEC §9.4), another agent's wrapper and all.
  final String text;

  /// When its enqueue was written, for any message: yours, another
  /// agent's or a notice (S207).
  final DateTime? at;

  /// The messages that Claude's box joined into it, but your words (L103,
  /// S697), each as it was sent; none for a message that is one.
  final List<String> joined;

  /// The messages in it that aren't yours, each as it was sent: those
  /// [joined], or it alone. What goes into the agent again goes in as each
  /// of them, whose line proves each (S697): Up's and a restart's.
  List<String> get others =>
      item == null && joined.isEmpty ? typedNotesIn(text) : joined;

  /// The ask of yours in it, with words of your own and the note that went with
  /// them ([Enqueued.ask]; S900); null for none: a restart types it into its
  /// agent again whole, as it was sent, never its parts by themselves.
  final ({String whole, String note})? ask;

  /// Its queued item, for one of yours; null for another agent's, or a
  /// notice, a background task's or hc's, or the server's typed note, or
  /// one Ruddr didn't type.
  final ChatItem? item;

  /// Whether it is Claude Code's notice of a background task's end, which
  /// Up never pulls back.
  final bool taskNotice;

  /// Whether it begins no turn by itself ([Enqueued.beginsNoTurn]).
  final bool beginsNoTurn;

  /// The lines it takes in Claude's input box once pulled back.
  final int boxLines;
}

/// What a tail asks of the images of your queued messages (S72): Claude
/// names no path for them, so the transcript service's reader finds them
/// among those of the messages the server typed.
abstract interface class QueuedImages {
  /// [enqueued], its line at [place], by which its images are, where Ruddr typed
  /// it ([Enqueued.images]; S919).
  Enqueued known(Enqueued enqueued, TranscriptPlace place);

  /// [item], your queued message, showing its images, [ids] where they're known.
  ChatItem queued(ChatItem item, {List<String?>? ids});

  /// [message] left the queue, as [by] tells.
  void left(QueuedMessage message, Dequeued by);

  /// What [read] gives of a line read out of its order, as a tail reads back from
  /// where it starts: none of the images noted typed is taken as that line's,
  /// which only the lines in their order tell.
  T outOfOrder<T>(T Function() read);
}

/// The transcript marked a turn finished (§9.6).
final class TailTurnFinished extends TailEvent {
  const TailTurnFinished({
    required this.at,
    required this.place,
    this.duration,
    this.answered = false,
    this.yours = false,
    this.failed = false,
    this.earlier = false,
  });

  final DateTime at;

  /// Whether it's an earlier turn's, read late ([lateEndIn]; S873): the turn
  /// under way goes on, and so does all that began or stopped since.
  final bool earlier;

  /// Where its line stands (S674), as each event's that a line tells.
  final TranscriptPlace place;
  final Duration? duration;

  /// Whether the turn it ends failed (S146), as Codex's failed turn ends:
  /// [TailTurnFailed] told why, just before it.
  final bool failed;

  /// Whether the turn answered you (S82; TurnAnswers): it holds a message
  /// of yours with the agent's words after it, or a note of yours, and ends with
  /// words to you ([WordsToYou]; S941), or the end of a job left in such a turn
  /// began it; its lines from before the tail started included.
  final bool answered;

  /// Whether it answered you with no message of yours in it (S941): by a note of
  /// yours, or by a job.
  final bool yours;
}

/// The transcript began a turn nothing typed at [at], as Claude's
/// background task's notice does ([ItemEntry.startsTurn]): it holds rest
/// until its [TailTurnFinished] (compaction.md, At rest).
final class TailTurnStarted extends TailEvent {
  const TailTurnStarted({required this.at, required this.place});

  final DateTime at;
  final TranscriptPlace place;
}

/// A line that starts its agent's turn was read at [at] ([turnStartOf];
/// S211, AgentRecord.atWork): each such line as the tail reads it, and,
/// as it follows a transcript, the turn under way's newest when one is
/// open there, as after a restart.
final class TailTurnBegan extends TailEvent {
  const TailTurnBegan({
    required this.at,
    required this.place,
    this.yours = false,
  });

  final DateTime at;
  final TranscriptPlace place;

  /// Whether a message of yours starts it ([startsYours]; S685), or, as it
  /// follows a transcript, one of the lines that began its open turn.
  final bool yours;
}

/// The server's typed note, which draws no line, went into its agent, was
/// taken into the turn under way, or, [queued], waits in Claude's own
/// queue (S296): its [text] as its agent recorded it, and when its line
/// was written ([at]). What proves the turn ask that typed it, as a drawn
/// message's line proves one, known by its line's place [line], which a
/// proof spends once (S207). So does a command of yours its agent ran itself,
/// [whole], which draws no line either, and began no turn (S740), and another
/// agent's message in Claude's own queue, a [mail], which its line draws once
/// it leaves it (S752).
final class TailNoteIn extends TailEvent {
  const TailNoteIn({
    required this.text,
    required this.at,
    required this.line,
    required this.place,
    this.queued = false,
    this.whole = false,
    this.mail = false,
  });

  final String text;
  final DateTime at;
  final TranscriptPlace place;
  final String line;
  final bool queued;

  /// Whether it's all its message asked for, a command with no turn of its
  /// own.
  final bool whole;

  /// Whether it's another agent's: what the server held of it goes with its
  /// own line.
  final bool mail;
}

/// Codex's interrupt stopped its turn, with no turn's end of its own
/// ([TurnAborted]): it ends there, as Claude's interrupt line ends its own
/// (compaction.md, At rest).
final class TailTurnInterrupted extends TailEvent {
  const TailTurnInterrupted({required this.at, required this.place});

  final DateTime at;
  final TranscriptPlace place;
}

/// A turn ended short (S146; agents.md, Auto resume), as [failure] tells
/// why: Claude's API error line, after its item, or Codex's failed turn's
/// end, before its [TailTurnFinished].
final class TailTurnFailed extends TailEvent {
  const TailTurnFailed(
    this.failure, {
    this.place,
    this.unasked = false,
    this.yours = false,
  });

  final TurnFailure failure;

  /// Whether nobody asked anything of its agent in it (S782): what Ruddr had
  /// for the agent is all that began it ([TurnLines]), so nothing of it
  /// is resumed. False where none of its lines says who began it.
  final bool unasked;

  /// Whether a message of yours went into it (S855): what's said of its end
  /// answers you.
  final bool yours;

  /// Where its line stands; null for a failure hc told, no line of it.
  final TranscriptPlace? place;
}

/// The agent named the chat.
final class TailTitle extends TailEvent {
  const TailTitle(this.title);

  final String title;
}

/// What names the chat's live line changed, as its one machine decides it
/// from the transcript's lines ([ChatTail.step]; S255, S336): [step], its
/// agent's words, a call, a poll's command, Thinking or Working, and the
/// thread whose turn it is; none outside a turn. Told as the line that
/// changed it is read, after the items of the lines before it and before
/// all it tells itself: its items, the call it runs, its turn's start or
/// its end; or as its agent went back to work ([ChatTail.wentToWork]).
final class TailWords extends TailEvent {
  const TailWords(this.step);

  final ChatStep? step;

  /// Its agent's words for what it does now, its newest progress note in
  /// the turn under way until its next step, or none.
  String? get words => wordsOf(step);
}

/// The words [step] names the line by, or none.
String? wordsOf(ChatStep? step) =>
    step?.kind == ChatStepKind.words ? step!.text : null;

/// The agent wrote to its transcript, any line, drawn or not; [at] is when
/// its latest line was written: the file's modification time once the tail
/// has read to its end, never when the tail read it.
final class TailWrote extends TailEvent {
  const TailWrote(this.at);

  final DateTime at;
}

/// The agent's context, as the newest reading among the lines read tells
/// it (SPEC §22), after the items flushed with it. A compaction among them
/// tells its own, newer, by its item.
final class TailContext extends TailEvent {
  const TailContext(this.reading, {required this.place});

  final ContextReading reading;
  final TranscriptPlace place;
}

/// What the session runs on from here, as its agent named it (S85):
/// [RunsOnEntry]'s.
final class TailRunsOn extends TailEvent {
  const TailRunsOn({required this.model, required this.effort});

  final String model;
  final String effort;
}

/// The context window the session runs with from here, none included
/// (S348): [WindowEntry]'s, written [at] where its line says (S596).
final class TailWindow extends TailEvent {
  const TailWindow(this.window, {this.at, this.auto = false});

  final int? window;
  final DateTime? at;

  /// Whether it's its agent's own default ([WindowEntry.auto]).
  final bool auto;
}

/// Lines of one of the chat's threads (S94; [ThreadRouting]): the span of
/// [kind] that starts at [start] in the transcript at [path], from a
/// message of yours at [at], to [end], or on while its turn goes on. A
/// span that goes on comes again with its end once its run ends.
final class TailThreadSpan extends TailEvent {
  const TailThreadSpan({
    required this.path,
    required this.threadId,
    required this.start,
    required this.at,
    required this.kind,
    this.end,
  });

  final String path;
  final int threadId;
  final int start;
  final int? end;
  final DateTime at;
  final ThreadSpanKind kind;
}

/// A loop's stop its agent made, its own line [stop], in a turn that a
/// message of yours, [yours], opened or went into (S531; goals.md): told
/// before the items that draw it. Where that message is a Stop of yours,
/// the line is that Stop's, by you (SendOnce).
final class TailLoopStop extends TailEvent {
  const TailLoopStop({required this.yours, required this.stop});

  final String yours;
  final String stop;
}

/// The version of its program the newest of the lines read names, and
/// when (S147; TranscriptAdapter.versionOf): told before what else those
/// lines tell, so a turn's end among them comes with it.
final class TailVersion extends TailEvent {
  const TailVersion(this.named);

  final VersionNamed named;
}

/// The tail moved to another transcript: a `/clear`, a resume.
final class TailSwitched extends TailEvent {
  const TailSwitched({
    required this.key,
    required this.path,
    required this.fromEnd,
    this.moved = false,
  });

  final String key;
  final String path;

  /// Whether the tail reads it from its end, as a resumed session's or any
  /// after the first: what it held before is no line the tail tells
  /// (S474). A session's first is read from its start.
  final bool fromEnd;

  /// Whether it's the session the tail was on, its transcript in another
  /// file now (S778): one line may stand there that no tail told, where it
  /// was named in a file that wasn't there.
  final bool moved;
}

/// Whether Ruddr typed the message whose enqueue recorded [words] at [at],
/// its line at [place] ([ChatTail.typedByRuddr]), with as many [images] of
/// yours, null where the placeholders in its words tell ([Enqueued.images]).
typedef TypedByRuddr =
    bool Function(
      String words,
      DateTime at,
      TranscriptPlace place, {
      int? images,
    });

/// The live tail of one chat: its current transcript's new lines as chat
/// events, through its agent's adapter, moving to each new transcript.
///
/// A message of yours sent mid-turn, as Ruddr typed it ([typedByRuddr]),
/// shows as a queued item (`queued`, id `live:q:…`, since only the live
/// tail brings it, §12.3) from its `enqueue` until it leaves the queue
/// (§9.4, S220): by its `remove` or `popAll`, which name it, by the line it
/// turns into, which holds its text, once Claude's `dequeue`s, which name
/// none, took as many as its queue holds, or by the turn's end, by which
/// Claude has taken its whole queue. The line that draws it where it went
/// in comes on its own, with its own id.
/// Any other message holds its place in the queue but never shows: another
/// agent's comes only where it went in, and one Ruddr didn't type, as
/// Claude's own, only as its line draws it.
final class ChatTail {
  /// Follows the transcript at [path], named [key] in item ids, or nothing
  /// until [switchTo] when there is none yet.
  ChatTail({
    required this.adapter,
    String? key,
    String? path,
    void Function(String message)? log,
    this.onClose,
    this.queuedImages,
    this.threadOf,
    this.typedByRuddr,
    this.heard,
    this.ledgerOf,
    this.jobsLeft,
    this.workingSince,
    this.aside,
    this.unread,
  }) : _log = log ?? ((_) {}) {
    if (key != null && path != null) _follow(key, path);
  }

  /// The one record of the commands its agent left running in the
  /// transcript at a path (S336; [CommandLedger]), read from its start, as
  /// its background reader keeps it: the tail takes it as it starts there,
  /// and feeds it the lines it reads on. With none, or none for an agent
  /// whose transcript keeps none, the tail keeps its own from where it
  /// reads.
  final Future<CommandLedger?> Function(String path)? ledgerOf;

  /// The jobs its agent left in turns of yours before a line's start in the
  /// transcript at a path ([JobsLeft]; S941), those running and those whose ends
  /// began the turn under way there, `ended` (S966): what the tail takes as it
  /// starts there, so that the turn one's end begins answers you. None without it.
  final Future<JobsLeft> Function(
    String path,
    int start, {
    required List<String> ended,
  })?
  jobsLeft;

  /// Since when hc says its agent works, while it does, as its terminal's
  /// word dates it, when no server heard it go to work (chat.md, *Its next
  /// step*, 4 and 5): what the machine that names the line takes as it
  /// starts, once it read its open turn back, as live it takes each return
  /// to work ([wentToWork]). Null otherwise.
  final DateTime? Function()? workingSince;

  /// Whether Ruddr typed the message whose `enqueue` recorded [words] at
  /// [at], at [place] (S220): only such a one is yours, as an enqueue names
  /// no origin. None is without it.
  final TypedByRuddr? typedByRuddr;

  /// Hears each event as it's told, before its stream does (S140): what
  /// keeps the chat's newest page as its lines come.
  final void Function(TailEvent event)? heard;

  final TranscriptAdapter adapter;

  /// What reads the lines of its open turn back off the server's loop, which
  /// [adapter] is made over (S840; [LinesAside.over]); on it, by [adapter]
  /// itself, without one.
  final LinesAside? aside;

  /// Hears the names those lines hold that their adapter doesn't know (S848).
  final OnUnread? unread;

  final void Function(String message) _log;

  /// Runs when the tail closes.
  final void Function(ChatTail tail)? onClose;

  /// Finds your queued messages' images, when the chat keeps any (S72).
  final QueuedImages? queuedImages;

  /// The chat's thread of a number, as `t4` names it (S94): what marks
  /// your queued message tagged with it. The adapter marks the lines.
  final TaggedThread? Function(int number)? threadOf;
  final _events = StreamController<TailEvent>(sync: true);

  /// The queue, oldest first: each message's text, and its item for one
  /// you sent, or null for one another agent sent, a notice, a background
  /// task's or hc's, or one Ruddr didn't type.
  final _queued = <QueuedMessage>[];

  /// Which of your queued messages go in again once Up takes them out
  /// ([staysShown]); null while no pull does.
  bool Function(QueuedMessage message)? _stays;

  /// Those of them that Up took out and that aren't queued again yet, oldest
  /// first: queued still, as the chat shows them.
  final _pulledOut = <ChatItem>[];

  /// How many of [_queued] Claude took by a `dequeue`, which names none,
  /// before the line each turns into came (S220): once it took as many as
  /// it holds, its queue is empty.
  var _dequeued = 0;

  /// Whether the turn under way answers you so far (S82).
  final _turn = TurnAnswers();

  /// Which of its words are a message to you, where a note of yours began it
  /// (S941).
  final _toYou = WordsToYou();

  /// What names the chat's live line, as the lines read so far leave it
  /// ([step]), and as it was last told.
  var _machine = LineMachine();
  ChatStep? _stepTold;

  /// The one record of the commands its agent left running past their
  /// calls (S58, S321, S336), which marks their records and polls.
  var _ledger = CommandLedger();

  /// Which thread the lines go to (S94).
  var _routing = ThreadRouting();

  /// The thread whose run the lines read so far leave going, by its row's
  /// id: the turn a message of yours in it started, not yet ended, or cut
  /// short by a failure's end, which Ruddr's resume goes on with (S549;
  /// ThreadRouting.turnThread); null for none.
  int? get runningThread => _routing.turnThread;

  /// The calls its transcript runs (S279): seeded by its read back, back
  /// to its last turn's end, then told each end as it reads on.
  var _calls = RunningCalls();
  final _sameMillisecond = <int, int>{};
  FileTail? _file;
  StreamSubscription<List<TailLine>>? _lines;
  var _key = '';
  String? _path;
  var _closed = false;

  /// Whether it reads back no further ([stopReading]), and who waits for what
  /// it reads till then.
  var _isOver = false;
  final _waiters = <Completer<void>>{};
  Future<void> _ready = Future.value();
  Future<void> _switching = Future.value();

  /// The events, from where the tail started. Single-subscription.
  Stream<TailEvent> get events => _events.stream;

  /// Tells [event] to [heard], then to the stream.
  void _tell(TailEvent event) {
    heard?.call(event);
    _events.add(event);
  }

  /// Tells each of [drawn] that is a loop's stop by its agent, in a turn a
  /// message of yours opened or went into, with that message (S531;
  /// [TailLoopStop]).
  void _tellLoopStops(List<ChatItem> drawn) {
    final yours = _routing.yoursInTurn;
    if (yours == null) return;
    for (final item in drawn) {
      if (item.goalLine case GoalLine(
        step: GoalStep.stopped,
        loop: true,
        by: GoalActor.agent,
      )) {
        _tell(TailLoopStop(yours: yours, stop: item.id));
      }
    }
  }

  /// What names the chat's live line while its agent works on a turn, as
  /// its one machine decides it from the transcript's lines in order (S336;
  /// [LineMachine]; chat.md, *One machine decides it*): its words, its
  /// newest progress note until its next step (S255, S321), a call it runs
  /// or ran last, a poll's command, Thinking or Working, and the thread
  /// whose turn it is; none outside a turn. A transcript it follows from
  /// its end, as after a restart or a resume, gives its open turn's, read
  /// back as its turn is ([_readBack]). Each change is told as [TailWords].
  ChatStep? get step => _stepTold;

  /// The agent's words for what it does now, as its transcript tells them
  /// (S255; other-agents.md, part 4): [step]'s, when its words name it.
  String? get words => wordsOf(_stepTold);

  /// Its agent went back to work at [since] in the same turn after an
  /// Allow? or a question, as hc's word dates it (chat.md, *Its next
  /// step*, 4 and 5): the call it allowed while it still runs names the
  /// line, else Working until its next step ([LineMachine.wentToWork]).
  /// Told as [TailWords] when that changes it.
  void wentToWork(DateTime since) {
    if (_closed) return;
    _machine.wentToWork(since, _calls.running);
    _tellStep();
  }

  /// The command poll [pollId] waits on, and when its call was made, as
  /// the transcript's record of the commands left running has it (S336);
  /// null for one it doesn't know.
  BackgroundCommand? polledBy(String pollId) => _ledger.polledBy(pollId);

  /// What poll [pollId] waits on goes by among what its agent left running
  /// ([LeftRun.id]; S975).
  String? runPolledBy(String pollId) => _ledger.runPolledBy(pollId);

  /// Tells what names the line as the lines read leave it, once it
  /// changed.
  void _tellStep() {
    final step = _machine.step;
    if (LineMachine.same(step, _stepTold)) return;
    _stepTold = step;
    _tell(TailWords(step));
  }

  /// [entry], a line its agent wrote at [offset], read in order, as its
  /// record of the commands left running marks it: that record takes it
  /// first, unless it took that line already.
  TranscriptEntry _ledgered(TranscriptEntry entry, int offset) {
    _ledger.take(entry, at: offset);
    return _ledger.marked(entry);
  }

  /// Takes [entry] into the machine that names the line: its turn's start,
  /// the items its line draws, [drawn], the calls it ended, [stopped], as
  /// they ended, and its turn's end.
  void _stepWith(
    TranscriptEntry entry,
    List<ChatItem> drawn,
    List<ChatItem> stopped,
  ) {
    if (turnStartOf(entry) case final at?) {
      _machine.began(
        at: at,
        threadId: drawn.firstOrNull?.threadId ?? _routing.run?.threadId,
      );
    }
    if (drawn.isNotEmpty) _machine.take(drawn);
    _machine.ended(stopped);
    if (endsTurn(entry)) _machine.end();
  }

  /// Where the lines it read in [path] end (S140): every line before it
  /// was told, or was before where it started.
  int get readTo => max(_startedAt, _file?.wholeTo ?? 0);

  /// Where what's done now stands among its lines (S674): past each it read.
  /// Null before its first transcript, and until where it starts there is
  /// known.
  TranscriptPlace? get place => switch (_path) {
    final path? when _starts => TranscriptPlace.readTo(path, readTo),
    _ => null,
  };

  /// Where the line at [offset] of the transcript it follows stands.
  TranscriptPlace _placeAt(int offset) => TranscriptPlace(_path ?? '', offset);

  /// Where each line that started a turn stands, of those it read (S674).
  final _begun = <int>[];

  /// What the lines it read, and those it read back, tell of the turn under
  /// way, or the one cut short last (S782, S854).
  var _told = TurnLines.none;

  /// Whether nobody asked anything of its agent in the turn under way, or in
  /// the one cut short last, as it read it so far (S782).
  bool get unasked => begunBy == BegunBy.ruddr;

  /// Who began the turn under way, or the one cut short last, as it read it
  /// so far (S854).
  BegunBy get begunBy => _told.begunBy;

  /// Whether its transcript ends at rest, as it read it so far
  /// ([TurnLines.atRest]); null while no line told.
  bool? get atRest => _told.atRest;

  /// Where an earlier turn's end, read late, stands: before the messages it
  /// comes [before] ([TurnFinished.before]), past the line above the first of
  /// them, or of those it read, where it read fewer.
  TranscriptPlace _endAt(int before) =>
      _placeAt(_begun.isEmpty ? _startedAt - 1 : lateEndAt(_begun, before));

  /// Where it started in [path], once it's known ([_starts]).
  var _startedAt = 0;
  var _starts = false;

  /// Reads its transcript to its end now, once it follows it, and
  /// completes once each line it held is told (S219).
  Future<void> caughtUp() async {
    await ready;
    if (_isOver) return;
    if (_file case final file?) await _unlessOver(file.caughtUp());
  }

  /// Where it started in [path]: what came before, it never told.
  int get startedAt => _startedAt;

  /// Done once each switch asked so far is done ([switchTo]), and it read
  /// the transcript it follows then to its end ([caughtUp]): where a view
  /// of it starts (S520; TranscriptService.tailOf).
  Future<void> settled() async {
    await _unlessOver(_switching);
    await caughtUp();
  }

  /// Reads back no further, as the server stops (S828): whoever waits for it to
  /// be [ready], or [settled], goes on at once, and one that still finds where
  /// it stands reads no more of its transcript, however long, and tells
  /// nothing. One that follows it already goes on until [close].
  void stopReading() {
    _isOver = true;
    final waiters = _waiters.toList();
    _waiters.clear();
    for (final waiter in waiters) {
      waiter.complete();
    }
  }

  /// Done as [read] is, or once it reads no more ([stopReading]).
  Future<void> _unlessOver(Future<void> read) {
    if (_isOver) return Future.value();
    final waiter = Completer<void>();
    _waiters.add(waiter);
    read.then(
      (_) {
        if (_waiters.remove(waiter)) waiter.complete();
      },
      onError: (Object error, StackTrace stack) {
        if (_waiters.remove(waiter)) waiter.completeError(error, stack);
      },
    );
    return waiter.future;
  }

  /// What its items' ids name its transcript by.
  String get key => _key;

  /// The events [path]'s lines past [after] tell, up to [to], in order, as
  /// a tail that read them would have told them, its queue and its turn
  /// rebuilt as of the first of them (S207): what a start's proof reads of
  /// the lines written before its live tail started at [to], as while the
  /// server was down. They are read back from [to] as far as [budget]
  /// allows, and none before [after] is read, whatever its date (S674).
  static Future<List<TailEvent>> replay({
    required TranscriptAdapter adapter,
    required String key,
    required String path,
    required int after,
    required int to,
    QueuedImages? queuedImages,
    TaggedThread? Function(int number)? threadOf,
    TypedByRuddr? typedByRuddr,
    ReadBudget? budget,
    LinesAside? aside,
  }) async {
    final told = <TailEvent>[];
    final tail = ChatTail(
      adapter: adapter,
      aside: aside,
      queuedImages: queuedImages,
      threadOf: threadOf,
      typedByRuddr: typedByRuddr,
      heard: told.add,
    );
    try {
      final lines = [
        await for (final line in tail._back.before(
          path,
          to,
          after: after,
          budget: budget,
          texts: true,
        ))
          TailLine(line.offset, line.text, entry: line.entry),
      ];
      if (lines.isEmpty) return const [];
      tail
        .._key = key
        .._path = path;
      final from = lines.last.offset;
      if (from > 0) {
        await tail._readBack(path, from);
      } else {
        tail._told = TurnLines.start;
      }
      // However many there are, the loop takes them a few at a time (S840).
      final turns = LoopTurns();
      final inOrder = lines.reversed.toList();
      for (var at = 0; at < inOrder.length; at += _linesAtOnce) {
        if (turns.due case final turn?) await turn;
        tail._onLines(
          inOrder.sublist(at, min(at + _linesAtOnce, inOrder.length)),
        );
      }
    } finally {
      await tail.close();
    }
    return told;
  }

  /// How many of a replay's lines the loop takes before it may turn to what
  /// else waits.
  static const _linesAtOnce = 64;

  /// What reads its lines back: [aside], or, without one, the loop, by
  /// [adapter] itself.
  LinesAside get _back =>
      aside ??
      LinesAside(
        readOnLoop,
        (_) =>
            ({unread}) => adapter,
      );

  /// [entry], one [_back] brought, as [adapter] reads its line.
  TranscriptEntry _entryOf(TranscriptEntry entry) =>
      aside?.entryOf(entry, adapter) ?? entry;

  /// Your messages queued now, oldest first, those that Up took out and that go
  /// in again among them ([staysShown]).
  List<ChatItem> get queued => List.unmodifiable([
    for (final queued in _queued) ?queued.item,
    ..._pulledOut,
  ]);

  /// Has each of your queued messages that [stays] tells stay shown as Up takes
  /// it out, for it goes in again (S934): it's told gone only as it's queued
  /// again, in the one change that brings it under its new id ([ChatItem.was]),
  /// or as its agent takes it at a prompt.
  void staysShown(bool Function(QueuedMessage message) stays) => _stays = stays;

  /// Ends [staysShown]. One still out of the queue shows here no more: told gone,
  /// unless it's among [held], which the server shows from here.
  void staysNoMore({Set<String> held = const {}}) {
    _stays = null;
    final gone = [
      for (final item in _pulledOut)
        if (!held.contains(item.id)) item.id,
    ];
    _pulledOut.clear();
    if (gone.isNotEmpty && !_closed) {
      _tell(TailItems(const [], gone, pulledIds: gone));
    }
  }

  /// The message Up took out that [item] is, in again: the oldest of its words,
  /// as they go in in their order; null for none.
  ChatItem? _backAs(ChatItem item) {
    final index = _pulledOut.indexWhere(
      (out) => out.text == item.text && out.threadId == item.threadId,
    );
    return index < 0 ? null : _pulledOut.removeAt(index);
  }

  /// Whether nothing in the agent's own queue is to go in by itself now:
  /// yours, another agent's and its notices alike, but one that begins no
  /// turn ([QueuedMessage.beginsNoTurn]), which goes with your next message.
  bool get queueEmpty => _queued.every((message) => message.beginsNoTurn);

  /// Whether its agent took a step of its own in the turn under way, as its
  /// transcript holds it (S708): its words, a note or a call. What it thinks
  /// is none.
  bool get tookStep => _tookStep;
  var _tookStep = false;

  /// Takes [entry] for [tookStep]: a turn it starts or ends has none yet.
  void _takeStep(TranscriptEntry entry) {
    if (turnStartOf(entry) != null || endsTurn(entry)) {
      _tookStep = false;
    } else if (entry case ItemEntry(:final item, :final after)) {
      _tookStep = _tookStep || [item, ...after].any(isAgentStep);
    }
  }

  /// Whether a message of yours went into the turn under way (S855), and none
  /// ended since, a failure's end included.
  var _yours = false;

  /// Takes [entry] for [_yours].
  void _takeYours(TranscriptEntry entry) {
    if (entry case ItemEntry(
      :final item,
      :final after,
    ) when [item, ...after].any((each) => isYours(each) && !each.queued)) {
      _yours = true;
    } else if (endsTurn(entry)) {
      _yours = false;
    }
  }

  /// The agent's own queue now, oldest first: yours, another agent's and
  /// its notices alike.
  List<QueuedMessage> get queuedMessages => List.unmodifiable(_queued);

  /// Lets go of the agent's own queue, as its process ends with it (S204, a
  /// restart at a limit): its queued items go, as a switch to another
  /// transcript lets them go. Returns what it held, oldest first.
  List<QueuedMessage> letQueueGo() {
    final gone = [..._queued];
    if (_closed || gone.isEmpty) return const [];
    final ids = [for (final item in queued) item.id];
    _queued.clear();
    _pulledOut.clear();
    _dequeued = 0;
    if (ids.isNotEmpty) _tell(TailItems(const [], ids));
    return gone;
  }

  /// Resolves once the tail has found where it starts in its transcript, or
  /// reads no more ([stopReading]).
  Future<void> get ready => _unlessOver(_ready);

  /// The calls its transcript runs now, as it read them (S279), oldest
  /// first: once [ready], those of its open turn, then as it reads on.
  List<ChatItem> get running => _calls.running;

  /// Moves to the transcript at [path], from its last whole line, or from
  /// its start once it appears. Messages still queued go, and those still
  /// queued in the new transcript come as new items. The tail's first
  /// transcript is read from its start, unless it is [resumed].
  /// Switches run one at a time, in the order asked.
  ///
  /// The session it's on, its transcript in another file now (S778), as one
  /// Claude takes along into a worktree, goes on there from the last line it
  /// read. One it read nothing of, named in a file that wasn't there, is
  /// read as a first one is.
  Future<void> switchTo({
    required String key,
    required String path,
    bool resumed = false,
  }) => _switching = _switching.then((_) async {
    if (_closed || path == _path) return;
    await _ready;
    final moved = key == _key && _path != null;
    final read = moved ? readTo : 0;
    await _stopFile();
    if (_closed) return;
    if (queued.isNotEmpty) {
      _tell(TailItems(const [], [for (final q in queued) q.id]));
    }
    _queued.clear();
    _pulledOut.clear();
    _dequeued = 0;
    // The chat moved past it: its calls run no more (S279).
    if (_calls.gone() case final gone when gone.isNotEmpty) {
      _tell(TailItems(const [], const [], ended: gone));
    }
    // A session's first transcript is read from its start: its first
    // lines may already be there when its label arrives. A resumed
    // session's holds its earlier runs, up to 1.3 GiB of the owner's (S91),
    // which its pages have: it is read from its end, as a later one is.
    _follow(
      key,
      path,
      fromStart: (_path == null || (moved && read == 0)) && !resumed,
      from: read,
      moved: moved,
      announce: true,
    );
    await _ready;
  });

  /// The transcript it follows; null before the first.
  String? get path => _path;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    onClose?.call(this);
    await _switching;
    await _stopFile();
    // A stream no one listened to never delivers its end: waiting for it
    // would hold up whatever closes after the tail.
    final heard = _events.hasListener;
    final ended = _events.close();
    if (heard) await ended;
  }

  Future<void> _stopFile() async {
    await _ready;
    await _lines?.cancel();
    await _file?.close();
    _lines = null;
    _file = null;
  }

  /// Follows [path], rebuilding its queue and its turn first unless it reads
  /// it [fromStart]: from its end, or, for one that [moved] (S778), [from]
  /// where it had read to, in a file that holds as much. With [announce], a
  /// switch from another transcript: told once it follows [path] and where
  /// it starts there is fixed, so whatever its telling sets going finds it
  /// there, a reread then holding what came before that start and the tail
  /// what comes after it (S493), and before anything it reads there (S427);
  /// its rebuilt queue then comes as items, as the watchers had the old
  /// transcript's.
  void _follow(
    String key,
    String path, {
    bool fromStart = false,
    int from = 0,
    bool moved = false,
    bool announce = false,
  }) {
    _key = key;
    _path = path;
    _turn.reset();
    _toYou.reset();
    _tookStep = false;
    _yours = false;
    _machine = LineMachine();
    _ledger = CommandLedger();
    _routing = ThreadRouting();
    _calls = RunningCalls();
    _startedAt = 0;
    _starts = false;
    _begun.clear();
    _told = TurnLines.none;
    // [ready] is the new transcript's before the switch is told, so
    // whatever the telling sets going waits for where the tail starts
    // there; the reading begins after it, so nothing read there comes
    // before it.
    final ready = Completer<void>();
    _ready = ready.future;
    ready.complete(
      _begin(
        path,
        fromStart: fromStart,
        from: from,
        switched: announce
            ? TailSwitched(
                key: key,
                path: path,
                fromEnd: !fromStart,
                moved: moved,
              )
            : null,
      ),
    );
  }

  /// Begins reading [path], as [_follow] has it, telling [switched] once
  /// where it starts there is fixed.
  Future<void> _begin(
    String path, {
    required bool fromStart,
    int from = 0,
    TailSwitched? switched,
  }) async {
    var start = 0;
    try {
      try {
        if (!fromStart) start = await _startOffset(path);
        if (from > 0 && from < start) start = from;
      } on ReadsOver {
        // The server stops before it's found: it follows nothing there, and
        // tells of no switch (S983).
        switched = null;
        return;
      } finally {
        // Told once its start is fixed, found or not: a line written there
        // from then on is past it, for the tail to tell (S493).
        if (switched != null) _tell(switched);
      }
      if (_closed) return;
      // The transcript's record of the commands left running, read from
      // its start to where the tail starts, or past it (S336).
      try {
        if (await ledgerOf?.call(path) case final ledger?) _ledger = ledger;
      } on Object catch (error) {
        _log.couldNot('read the commands left running in $path', error);
      }
      if (_closed || _isOver) return;
      if (start > 0) {
        await _readBack(path, start, workingSince: workingSince?.call());
      } else {
        _told = TurnLines.start;
      }
    } on FileSystemException catch (error) {
      _log('could not read $path: $error');
    } on ReadsOver {
      // The server stops: it tells nothing.
      return;
    }
    if (_closed || _isOver) return;
    _startedAt = start;
    _starts = true;
    // What its open turn runs, before any line it reads on (S279).
    _tell(TailCallsRunning(_calls.commands));
    if (switched != null && queued.isNotEmpty) {
      _tell(TailItems(queued, const []));
    }
    // What names its open turn's line, or nothing: another transcript's
    // goes (S255, S336).
    _tellStep();
    final file = _file = FileTail(path, from: start, log: _log);
    _lines = file.lines.listen(_onLines);
  }

  /// Where to start in [path]: past its last whole line, or 0 when it does
  /// not exist yet.
  static Future<int> _startOffset(String path) async =>
      await FileTail.wholeToOf(path) ?? 0;

  /// Rebuilds the queue and the turn under way as they stand at [start]:
  /// reads back from it to the turn's start, the newest point where the
  /// transcript shows the queue empty (a turn's end, or the file's start),
  /// however far that is, then replays from there the queue's operations
  /// (SPEC §9.4), the lines its messages turned into (S220), what tells
  /// whether the turn answers you (S82), and its progress notes and the
  /// calls it makes after them, for its words ([words], S255, S321); and
  /// the calls its open turn runs (S279), back to its last turn's end, a
  /// failure's included, each as live delivery draws it: its line's placed
  /// id in its transcript, and its thread. An end read late is a line inside
  /// the turn that's open, never its floor (S854): that turn's start is among
  /// the messages above it, those that end comes before
  /// ([TurnFinished.before]).
  ///
  /// The open turn's lines are taken whole, for its calls and their ends;
  /// before its last end, only the lines the adapter's cheap tests pick:
  /// its queue's hints, and what may tell the turn's answer. They're read and
  /// parsed off the server's loop ([aside]), and what they tell is taken on it
  /// in parts it never feels ([LoopTurns]), however long the turn (S840).
  ///
  /// Its agent went back to work at [workingSince], as hc's word dates it,
  /// when it came back from an Allow? or a question while no server heard
  /// it (S336): taken in its place among the lines, before the first one
  /// written at or after it, so that the line says what it said live.
  Future<void> _readBack(
    String path,
    int start, {
    DateTime? workingSince,
  }) async {
    final turns = LoopTurns();
    final operations = <({int offset, TranscriptEntry entry})>[];
    final answers = <({int offset, TranscriptEntry entry})>[];
    // A failure's end, as Codex gives a turn its lost connection, is read
    // back past: Ruddr's resume, come or still to come, goes on with the
    // turn it cut short (team/p29 A), whose start tells whose it is. The
    // queue's operations stay as that end leaves them.
    var cut = false;
    // Whether it still reads the open turn, after the last turn's end.
    var open = true;
    // What those lines tell of who began it.
    var told = TurnLines.none;
    // The ends read late, until where each stands is reached.
    final late = LateEnds();
    await for (final line in _back.before(path, start)) {
      if (turns.due case final turn?) await turn;
      // What it read by then is of no use: it tells nothing ([_begin]).
      if (_closed || _isOver) return;
      final read = line.entry;
      if (read == null) {
        told = TurnLines.unread.then(told);
        continue;
      }
      final hinted = line.picked;
      if (!open && !hinted) continue;
      for (final (:reader, :name) in line.unread) {
        unread?.call(reader, name);
      }
      TranscriptEntry taken() => _entryOf(read);
      final entry = withWholeAt(
        placedAt(
          queuedImages?.outOfOrder(taken) ?? taken(),
          _key,
          line.offset,
        ),
        _key,
        line.offset,
      );
      told = TurnLines.of(entry).then(told);
      // Whether it's the first message after one: nothing above is of this
      // turn.
      final first = late.take(entry).isNotEmpty;
      if (lateEndIn(entry) != null) continue;
      // A line of the open turn: what its adapter's tests pick, and any
      // other that draws a call or ends one (S279), with its queue's
      // operations.
      if (open && turnEndIn(entry) == null) {
        if (hinted &&
            (entry is Enqueued ||
                entry is Dequeued ||
                sentAsOf(entry) != null)) {
          operations.add((offset: line.offset, entry: entry));
        }
        // Every step and thinking besides, for the machine that names
        // its line, and its record of the commands left running (S336).
        if (hinted ||
            _callsIn(entry) ||
            _moves(entry) ||
            jobsEndedIn(entry).isNotEmpty ||
            jobsIn(entry).isNotEmpty) {
          answers.add((offset: line.offset, entry: entry));
        }
        if (first) break;
        continue;
      }
      open = false;
      if (!hinted) continue;
      if (turnEndIn(entry) case final end?) {
        if (end.failure == null) break;
        cut = true;
        answers.add((offset: line.offset, entry: entry));
        continue;
      }
      if (!cut &&
          (entry is Enqueued || entry is Dequeued || sentAsOf(entry) != null)) {
        operations.add((offset: line.offset, entry: entry));
      }
      if (entry is ItemEntry ||
          entry is TurnAborted ||
          turnStartOf(entry) != null) {
        answers.add((offset: line.offset, entry: entry));
      }
      if (first) break;
    }
    // Whose the jobs left here are, before the turn an end of theirs began is
    // taken.
    final ended = [
      for (final (offset: _, :entry) in answers)
        if (turnStartOf(entry) != null) ...jobsEndedIn(entry),
    ];
    if (await jobsLeft?.call(path, start, ended: ended)
        case (:final yours, :final noted, :final marked)?) {
      _turn.jobs.addAll(yours);
      _toYou.jobs.addAll(noted);
      _toYou.marked.addAll(marked);
    }
    if (_closed || _isOver) return;
    _told = TurnLines.start.then(told);
    // The turn under way's newest start, when it's open (S211;
    // AgentRecord.atWork, rule 4): its lines read as they came.
    ({DateTime at, TranscriptPlace place})? begun;
    var begunByYou = false;
    // Its return to work, until taken.
    var returned = workingSince;
    void wentToWork() {
      if (returned case final since?) {
        _machine.wentToWork(since, _calls.running);
      }
      returned = null;
    }

    for (final (:offset, entry: read) in answers.reversed) {
      if (turns.due case final turn?) {
        await turn;
        if (_closed || _isOver) return;
      }
      // As its record of the commands left running marks it (S336).
      final entry = _ledgered(read, offset);
      final at = writtenAt(entry);
      if (returned case final since? when at != null && !at.isBefore(since)) {
        wentToWork();
      }
      if (turnStartOf(entry) case final at?) {
        begunByYou = startsYours(entry) || (begun != null && begunByYou);
        begun = (at: at, place: _placeAt(offset));
        _begun.add(offset);
        final jobs = jobsEndedIn(entry);
        _turn.begins(offset, jobs: jobs);
        _toYou.begins(offset, jobs: jobs);
      } else if (endsTurn(entry)) {
        begun = null;
      }
      _turn.takeEntry(entry);
      _takeStep(entry);
      _takeYours(entry);
      // The thread whose run the turn under way is, if any (S94); its
      // calls run in it, as live delivery draws them (S279); and what
      // names its line, as live delivery leaves it (S336).
      var drawn = const <ChatItem>[];
      var stopped = const <ChatItem>[];
      switch (entry) {
        case ItemEntry(:final item, :final after):
          final threadId = _routing
              .take(item, offset, startsTurn: entry.startsTurn)
              .threadId;
          drawn = [
            for (final each in [item, ...after]) _inThread(each, threadId),
          ];
          _tellLoopStops(drawn);
          stopped = _calls.take(entry, at: offset, items: drawn);
        case TurnAborted():
          _routing.endTurn();
        default:
          stopped = _calls.take(entry, at: offset);
      }
      _stepWith(entry, drawn, stopped);
      _toYou.take(entry, drawn);
      // A failure's end, after what its line holds: Ruddr's resume goes on
      // with the run it cut short (S549).
      if (turnEndIn(entry) case TurnFinished(:final failure)) {
        _routing.endTurn(failed: failure != null);
        _toYou.end(failed: failure != null);
      }
    }
    // Back to work after its last line.
    wentToWork();
    if (begun case (:final at, :final place)) {
      _tell(TailTurnBegan(at: at, place: place, yours: begunByYou));
    }
    if (_routing.run case (:final threadId, start: final from, :final at)) {
      _tell(
        TailThreadSpan(
          path: path,
          threadId: threadId,
          start: from,
          at: at,
          kind: ThreadSpanKind.turn,
        ),
      );
    }
    for (final (:offset, entry: operation) in operations.reversed) {
      if (operation is Enqueued) {
        _queue(operation, _placeAt(offset));
      } else {
        for (final (message, by) in _leftBy(operation)) {
          queuedImages?.left(message, by);
        }
      }
    }
  }

  /// Whether [entry]'s line draws what may move its chat's line (S336;
  /// [LineMachine]): a step of its agent's, a thinking, or a command's
  /// record, which a page may hold alone.
  static bool _moves(TranscriptEntry entry) => switch (entry) {
    ItemEntry(:final item, :final after, :final endsSession) =>
      endsSession != null ||
          [item, ...after].any(
            (each) => isStep(each) || each.kind == ChatItemKind.thinking,
          ),
    _ => false,
  };

  /// Whether [entry]'s line draws a call or ends one ([callEndsIn]).
  static bool _callsIn(TranscriptEntry entry) =>
      callEndsIn(entry).isNotEmpty ||
      (entry is ItemEntry &&
          [entry.item, ...entry.after].any(RunningCalls.runs));

  /// Puts [read]'s message, its line at [place], at the queue's end; returns it,
  /// its item for yours, showing its images.
  QueuedMessage _queue(Enqueued read, TranscriptPlace place) {
    final images = queuedImages;
    final enqueued = images?.known(read, place) ?? read;
    final from = _fromOf(enqueued, place);
    final sent = from == QueuedFrom.you
        ? _queuedItem(enqueued.yourWords ?? enqueued.text, enqueued.at)
        : null;
    final item = sent == null
        ? null
        : _marked(images?.queued(sent, ids: enqueued.images) ?? sent);
    final message = QueuedMessage(
      text: enqueued.text,
      at: enqueued.at,
      item: item?.copyWith(
        was: _backAs(item)?.id,
        fromAsk: enqueued.ask == null ? null : true,
      ),
      taskNotice: enqueued.taskNotice,
      beginsNoTurn: enqueued.beginsNoTurn,
      boxLines: enqueued.boxLines,
      joined: enqueued.joined,
      from: from,
      place: place,
      ask: item == null ? null : enqueued.ask,
    );
    _queued.add(message);
    return message;
  }

  /// Whose [enqueued]'s message is (S220): another agent's, a notice or the
  /// server's typed note as its words tell, else yours only when Ruddr
  /// typed it ([typedByRuddr]).
  QueuedFrom _fromOf(Enqueued enqueued, TranscriptPlace place) {
    if (enqueued.fromAgent) return QueuedFrom.agent;
    if (enqueued.taskNotice) return QueuedFrom.task;
    if (enqueued.notice || enqueued.typedNote) return QueuedFrom.ruddr;
    final typed = typedByRuddr;
    final words = enqueued.yourWords ?? enqueued.text;
    return typed != null &&
            typed(words, enqueued.at, place, images: enqueued.images?.length)
        ? QueuedFrom.you
        : QueuedFrom.unknown;
  }

  /// Your queued [item], in its thread when it is tagged with one (S94),
  /// once its images' placeholders are gone from before its tag.
  ChatItem _marked(ChatItem item) => switch (threadOf) {
    final threadOf? => markedWithThread(item, threadOf),
    null => item,
  };

  void _onLines(List<TailLine> lines) {
    final items = <ChatItem>[];
    final removed = <String>[];
    final pulled = <String>[];
    // The calls that stopped running (S279).
    final ended = <ChatItem>[];
    // The newest context reading the lines told.
    final places = <String, TranscriptPlace>{};
    // The newest context reading the lines told.
    ({ContextReading reading, TranscriptPlace place})? reading;
    void flush() {
      if (items.isNotEmpty || removed.isNotEmpty || ended.isNotEmpty) {
        _tell(
          TailItems(
            adapter.settle(List.of(items)),
            List.of(removed),
            pulledIds: List.of(pulled),
            ended: List.of(ended),
            places: Map.of(places),
          ),
        );
        items.clear();
        removed.clear();
        pulled.clear();
        ended.clear();
        places.clear();
      }
      if (reading case (:final reading, :final place)?) {
        _tell(TailContext(reading, place: place));
      }
      reading = null;
    }

    // Items told before that are otherwise now, each in its place.
    void toldAgain(List<ChatItem> again) {
      for (final each in again) {
        final at = items.indexWhere((item) => item.id == each.id);
        if (at < 0) {
          items.add(each);
        } else {
          items[at] = each;
        }
      }
    }

    // [message] left the queue, as [by] tells, at [line].
    void left(QueuedMessage message, Dequeued by, TailLine line) {
      if (message.item case final item?) {
        if (by.pulled && (_stays?.call(message) ?? false)) {
          _pulledOut.add(item);
        } else {
          removed.add(item.id);
          if (by.pulled) pulled.add(item.id);
        }
      }
      queuedImages?.left(message, by);
      _tell(
        TailDequeued(message, pulled: by.pulled, line: '$_key@${line.offset}'),
      );
    }

    // What a line did to the chat's threads (S94), after the items before
    // it: the run it ended, and the span it opened.
    void spans(ThreadStep step, TailLine line, DateTime at) {
      final path = _path;
      if (path == null || (step.opens == null && step.ended == null)) return;
      flush();
      int lineEnd() => line.offset + utf8.encode(line.text ?? '').length + 1;
      if (step.ended case (:final threadId, :final start, at: final from)) {
        _tell(
          TailThreadSpan(
            path: path,
            threadId: threadId,
            start: start,
            at: from,
            kind: ThreadSpanKind.turn,
            end: step.endsWithIt ? lineEnd() : line.offset,
          ),
        );
      }
      if (step.opens case final kind?) {
        _tell(
          TailThreadSpan(
            path: path,
            threadId: step.threadId!,
            start: line.offset,
            at: at,
            kind: kind,
            end: kind == ThreadSpanKind.message ? lineEnd() : null,
          ),
        );
      }
    }

    // The server's typed [notes] that [line] holds, each known by its line's
    // place, which a proof spends once (S207), and its own place among them
    // where Claude's box joined several (S697).
    void notesIn(
      List<({String text, DateTime at})> notes,
      TailLine line, {
      bool queued = false,
      bool whole = false,
      Set<String> mails = const {},
    }) {
      if (notes.isEmpty) return;
      flush();
      for (final (index, (:text, :at)) in notes.indexed) {
        _tell(
          TailNoteIn(
            text: text,
            at: at,
            line: '$_key@${line.offset}${index == 0 ? '' : ':$index'}',
            place: _placeAt(line.offset),
            queued: queued,
            whole: whole,
            mail: mails.contains(text),
          ),
        );
      }
    }

    // A turn's end on [line] ends [run], the one it holds, at that line, or
    // [withIt].
    void runEnded(ThreadRun? run, TailLine line, {bool withIt = false}) {
      final path = _path;
      if (path == null || run == null) return;
      flush();
      _tell(
        TailThreadSpan(
          path: path,
          threadId: run.threadId,
          start: run.start,
          at: run.at,
          kind: ThreadSpanKind.turn,
          end: withIt
              ? line.offset + utf8.encode(line.text ?? '').length + 1
              : line.offset,
        ),
      );
    }

    // An output's transient call goes, ended or stopped already by its
    // turn's end (S279): its line goes whole; one that left its command
    // running stands, ended, until that command's record lands (S321), as
    // its record of those commands has it as of this line (S336). A wait's
    // output that says the script its cell ran ended takes that script's
    // call, unless a command it left running still runs (S360).
    void callGone(String callId, List<ChatItem> stopped, TailLine line) {
      if (_ledger.leftRunning(callId, at: line.offset)) {
        items.addAll(stopped);
        flush();
      } else {
        removed.add(callId);
      }
      if (_ledger.scriptEndOf(callId) case final call?
          when !_ledger.leftRunning(call, at: line.offset)) {
        removed.add(call);
      }
    }

    // What its program's version is, as the newest of these lines that names
    // it tells, first (S147).
    for (final line in lines.reversed) {
      if (line.text case final text?) {
        if (adapter.versionOf(text) case final named?) {
          _tell(TailVersion(named));
          break;
        }
      }
    }
    for (final line in lines) {
      final text = line.text;
      final place = _placeAt(line.offset);
      if (text == null) {
        _told = _told.then(TurnLines.unread);
        items.add(
          chatItem(
            id: '$_key@${line.offset}',
            kind: ChatItemKind.tooLarge,
            at: serverNow().toUtc(),
          ),
        );
        continue;
      }
      // Its record of the commands left running takes it first (S336),
      // and marks it: a command's record no step once its agent took
      // another since, and a poll naming the command it waits on (S321).
      final entry = _ledgered(
        withWholeAt(
          placedAt(
            switch (line.entry) {
              final read? => _entryOf(read),
              null => adapter.parse(text),
            },
            _key,
            line.offset,
          ),
          _key,
          line.offset,
        ),
        line.offset,
      );
      _takeStep(entry);
      final yours = _yours;
      _takeYours(entry);
      _told = _told.then(TurnLines.of(entry));
      // Which thread its items go to (S94), its items as it draws them,
      // and the calls it ends (S279).
      final routed = entry is ItemEntry
          ? _routing.take(
              entry.item,
              line.offset,
              startsTurn: entry.startsTurn,
            )
          : null;
      final drawn = switch (entry) {
        ItemEntry(:final item, :final after) => [
          for (final each in [item, ...after])
            _inThread(each, routed!.threadId),
        ],
        _ => const <ChatItem>[],
      };
      // A loop's stop it draws, told before its items (S531).
      _tellLoopStops(drawn);
      final stopped = switch (entry) {
        ItemEntry() => _calls.take(entry, at: line.offset, items: drawn),
        CallEnded() => _calls.take(entry, at: line.offset),
        _ => const <ChatItem>[],
      };
      // What names the line as it leaves it (S255, S336), before what it
      // draws, so the row that shows its call running, or its turn's start
      // or end, says it already; the items read before it go on in the
      // same read, so a call and its end read at once go in one.
      _stepWith(entry, drawn, stopped);
      _tellStep();
      // A line that starts its turn, before what it draws (S211).
      if (turnStartOf(entry) case final at?) {
        flush();
        _begun.add(line.offset);
        final jobs = jobsEndedIn(entry);
        _turn.begins(line.offset, jobs: jobs);
        _toYou.begins(line.offset, jobs: jobs);
        _tell(TailTurnBegan(at: at, place: place, yours: startsYours(entry)));
      }
      final (items: shown, :again) = _toYou.take(entry, drawn);
      toldAgain(again);
      // What left the queue by it (S220), before what it draws.
      for (final (message, by) in _leftBy(entry)) {
        left(message, by, line);
      }
      switch (entry) {
        case ItemEntry(
          :final item,
          :final context,
          :final failure,
          :final startsTurn,
          :final endsTurn,
          :final endsSession,
        ):
          // The turn it begins, before its words and its end.
          if (startsTurn) {
            flush();
            _tell(TailTurnStarted(at: item.at, place: place));
          }
          items.addAll(shown);
          for (final each in shown) {
            places[each.id] = place;
            // One that Up took out, in at a prompt, never queued again.
            if (_pulledOut.isNotEmpty && isYours(each)) {
              if (_backAs(each) case final out?) removed.add(out.id);
            }
          }
          entry.saysNothing ? _turn.saysNothing() : drawn.forEach(_turn.take);
          _turn.leaves(entry.leaves);
          // Its calls run, and those its results answer stop (S279); the
          // transient one it ends goes (S534).
          if (entry.endsCall case final output?) {
            callGone(output.callId, stopped, line);
          } else {
            ended.addAll(stopped);
          }
          // Its record takes the place of the call that left its command
          // running, ended until now (S321), once nothing else that call
          // left running runs, its script on as a cell (S360).
          if (endsSession != null) {
            if (_ledger.callOf(item.id) case final callId?
                when !_ledger.leftRunning(callId, at: line.offset)) {
              removed.add(callId);
            }
          }
          if (context != null) reading = (reading: context, place: place);
          spans(routed!, line, item.at);
          // The server's typed notes joined to it, which draw nothing (S697).
          notesIn(noteLinesOf(entry), line);
          // Its words first, then why its turn ended short (S146): with
          // its end, below, when its line ends its turn.
          if (failure != null && !endsTurn) {
            flush();
            _tell(
              TailTurnFailed(
                failure,
                place: place,
                unasked: unasked,
                yours: yours,
              ),
            );
          }
        case ContextEntry(reading: final read):
          reading = (reading: read, place: place);
        case CallEnded(:final callId):
          callGone(callId, stopped, line);
        case final Enqueued enqueued:
          // What the lines before it drew is told first: its record finds the
          // ask of each in their order, and two that read alike are told apart
          // by it alone ([typedByRuddr]; S857).
          flush();
          final message = _queue(enqueued, place);
          if (message.item case final item?) {
            items.add(item);
            places[item.id] = place;
            if (item.was case final was?) {
              removed.add(was);
              pulled.add(was);
            }
          }
          // Each of the server's typed notes in it, and of other agents'
          // messages, waits in Claude's queue: what proves the turn ask that
          // typed it, as your queued item does (S296, S752).
          notesIn(
            [
              for (final text in [...enqueued.notes, ...enqueued.mails])
                (text: text, at: enqueued.at),
            ],
            line,
            queued: true,
            mails: {...enqueued.mails},
          );
        case TitleEntry(:final title):
          flush();
          _tell(TailTitle(title));
        // Codex's interrupt (S82): the turn it stops answered no one, and
        // ends there.
        case TurnAborted(:final at):
          flush();
          _turn.reset();
          runEnded(_routing.endTurn(), line);
          _tell(
            TailTurnInterrupted(at: at ?? serverNow().toUtc(), place: place),
          );
        case RunsOnEntry(:final model, :final effort):
          flush();
          _tell(TailRunsOn(model: model, effort: effort));
        case WindowEntry(:final window, :final at, :final auto):
          flush();
          _tell(TailWindow(window, at: at, auto: auto));
        // The server's typed note, which draws nothing, went in or was
        // taken into the turn under way: what proves the turn ask that
        // typed it, after what the lines before it drew (S296).
        case Skipped() when noteLineOf(entry) != null:
          notesIn(noteLinesOf(entry), line);
        // A command of yours its agent ran itself (S740).
        case Skipped(:final ran?):
          notesIn([ran], line, whole: true);
        // Where a message's images came from (S72): the transcript
        // service's reader takes it in. What a queue's line took, it took
        // above.
        case Skipped() || ImageSources() || Dequeued() || TurnFinished():
      }
      // Its turn's end, after what its line draws (S259), and with it every
      // call its turn left running (S279), told before it.
      if (turnEndIn(entry) case TurnFinished(
        :final at,
        :final duration,
        :final failure,
      )) {
        if (entry is! ItemEntry) ended.addAll(_calls.turnEnded());
        flush();
        runEnded(
          _routing.endTurn(failed: failure != null),
          line,
          withIt: entry is ItemEntry,
        );
        if (failure != null) {
          _tell(
            TailTurnFailed(
              failure,
              place: place,
              unasked: unasked,
              yours: yours,
            ),
          );
        }
        final answered = _turn.end(failed: failure != null);
        final toYou = _toYou.end(failed: failure != null);
        _tell(
          TailTurnFinished(
            at: at,
            place: place,
            duration: duration,
            answered: answered || toYou,
            yours: toYou || answered && _turn.byJob,
            failed: failure != null,
          ),
        );
      }
      // An earlier turn's end, read late: that turn's calls, its thread's run
      // and its answer are over, and those of the turn under way go on
      // (S873).
      if (lateEndIn(entry) case TurnFinished(
        :final at,
        :final duration,
        :final before,
      )) {
        final stands = _endAt(before);
        ended.addAll(_calls.turnEndedAt(stands.offset));
        final (:toYou, :again) = _toYou.endedAt(stands.offset);
        toldAgain(again);
        final answered = _turn.endedAt(stands.offset);
        flush();
        runEnded(_routing.endedAt(stands.offset), line);
        _tell(
          TailTurnFinished(
            at: at,
            place: stands,
            duration: duration,
            answered: answered || toYou,
            yours: toYou || answered && _turn.byJob,
            earlier: true,
          ),
        );
      }
    }
    // Where its lines reach, which its record of the commands left
    // running took, and the bytes before, in the same step as it took
    // them: its reader keeps that record there (S354).
    if (_file case final file? when lines.isNotEmpty) {
      _ledger.readOn(
        from: lines.first.offset,
        to: file.wholeTo,
        before: file.wholeBefore,
      );
    }
    flush();
    final path = _path;
    if (lines.isEmpty || path == null) return;
    try {
      _tell(TailWrote(transcriptAt(path).lastModifiedSync().toUtc()));
    } on FileSystemException catch (error) {
      _log('could not read when $path was written: $error');
    }
  }

  /// [item] in thread [threadId], or as it is for none (S94).
  static ChatItem _inThread(ChatItem item, int? threadId) =>
      threadId == null || item.threadId != null
      ? item
      : item.copyWith(threadId: threadId);

  /// Takes from the queue what [entry]'s line took from it (SPEC §9.4,
  /// S220), live and read back alike, and returns each message that left,
  /// oldest first, with what took it:
  ///
  /// - the line a message went in as ([sentAsOf]), by its text;
  /// - a `remove` or a `popAll`, by the text it names;
  /// - a `dequeue` names none: once Claude took as many by it as the queue
  ///   holds, the queue is empty, and every message in it left;
  /// - by its turn's end, Claude took its whole queue: the line of each, if
  ///   any, comes after it.
  List<(QueuedMessage, Dequeued)> _leftBy(TranscriptEntry entry) {
    final gone = <(QueuedMessage, Dequeued)>[];
    if (sentAsOf(entry) case final sent?) {
      if (_take((queued) => sent.takes(queued.text)) case final message?) {
        gone.add((message, const Dequeued()));
        // It went in by the dequeue that took it.
        if (_dequeued > 0) _dequeued--;
      }
    }
    switch (entry) {
      case final Dequeued named when named.text != null:
        if (_take((queued) => queued.text == named.text) case final message?) {
          gone.add((message, named));
        }
      case Dequeued():
        _dequeued++;
      default:
    }
    if (turnEndIn(entry) != null) _dequeued = _queued.length;
    if (_dequeued >= _queued.length) {
      gone.addAll([for (final message in _queued) (message, const Dequeued())]);
      _queued.clear();
      _dequeued = 0;
    }
    return gone;
  }

  /// Takes from the queue the first message [its] tells, by its text;
  /// null when none is there.
  QueuedMessage? _take(bool Function(QueuedMessage queued) its) {
    final index = _queued.indexWhere(its);
    if (index < 0) return null;
    return _queued.removeAt(index);
  }

  /// The id of your message queued [at], the [n]th of that millisecond.
  static String queuedId(DateTime at, [int n = 0]) => n == 0
      ? 'live:q:${at.millisecondsSinceEpoch}'
      : 'live:q:${at.millisecondsSinceEpoch}:$n';

  /// A queued message's item: `live:q:` and its enqueue time in milliseconds,
  /// then a counter when two share one.
  ChatItem _queuedItem(String text, DateTime at) {
    final ms = at.millisecondsSinceEpoch;
    final n = _sameMillisecond[ms] = (_sameMillisecond[ms] ?? -1) + 1;
    return chatItem(
      id: queuedId(at, n),
      kind: ChatItemKind.userText,
      at: at,
      text: text,
      queued: true,
    );
  }
}
