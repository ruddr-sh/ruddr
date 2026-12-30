import '../generated/protocol.dart';
import '../one_line.dart';
import '../threads/words_quoted.dart' show yourWordsIn;
import 'adapter.dart';
import 'entry.dart';
import 'launch_reads.dart' show VersionNamed;

/// The tag a message of yours in a thread goes to its agent with (S94;
/// threads.md; design page 11, New thread): `[thread t4 · <topic>]` and a
/// space before your words, the topic on one line, with no `]`.
String threadTag(int number, String topic) =>
    '[thread t$number · ${oneLine(topic, max: 120).replaceAll(']', ')')}] ';

/// A chat's thread as a message of yours tagged with it is marked with it
/// (S94): its row's id, and the words of the message it's on (S409), which
/// its agent is told after your words ([toldOnWords]); null words for a
/// thread on none.
typedef TaggedThread = ({int id, QuotedWords? words});

/// What the transcripts know of the chats' threads (S94; ThreadService
/// keeps them).
abstract interface class ThreadIndex {
  /// Chat [chatId]'s thread of [number], as `t4` names it, as a message of
  /// yours tagged with it is marked with it; null for none.
  TaggedThread? taggedOf(int chatId, int number);

  /// Where chat [chatId]'s threads' lines lie in its transcripts, in no
  /// order.
  List<ThreadSpan> spansOf(int chatId);

  /// Knows what chat [chatId]'s transcripts gained of its threads' lines that
  /// no tail told (S869), as while the server was away.
  Future<void> readOn(int chatId);

  /// Done once what chat [chatId]'s transcripts gained while the server was
  /// away is known of its threads ([readOn]), which every read that draws the
  /// chat waits for as the server starts (S840); null once it is.
  Future<void>? catchingUp(int chatId);

  /// Chat [chatId]'s transcript [from] is in the file [to] now (S778), its
  /// lines where they were: so are its threads'. Before any line of it is
  /// told there.
  void transcriptMoved(int chatId, {required String from, required String to});
}

/// [threadTag]'s shape at a message's start.
final _tag = RegExp(r'^\[thread t(\d+) · [^\]\n]*\] ?');

/// The thread [text], a message of yours as it went in, is tagged with, by
/// its number in the chat, and the words after the tag; null for a message
/// with no tag.
({int number, String words})? threadTagIn(String text) {
  final match = _tag.matchAsPrefix(text);
  if (match == null) return null;
  return (
    number: int.parse(match.group(1)!),
    words: text.substring(match.end),
  );
}

/// Whether [item], a message of yours, is one of a side thread's, marked with it
/// ([markedWithThread]) or as its line writes it.
bool isOfThread(ChatItem item) =>
    item.threadId != null || threadTagIn(item.text ?? '') != null;

/// [item] marked with its thread (S94): your message tagged with one of
/// its chat's threads, which [threadOf] finds by its number, as your words
/// alone with the thread's id, without the server's tag before them, nor
/// the words of the message the thread is on after them (L421;
/// [yourWordsIn]); any other item as it is.
ChatItem markedWithThread(
  ChatItem item,
  TaggedThread? Function(int number) threadOf,
) {
  if (item.kind != ChatItemKind.userText || item.threadId != null) {
    return item;
  }
  final tag = threadTagIn(item.text ?? '');
  if (tag == null) return item;
  final thread = threadOf(tag.number);
  if (thread == null) return item;
  return item.copyWith(
    text: yourWordsIn(tag.words, thread.words),
    threadId: thread.id,
  );
}

/// The thread a line whose first item is [item] goes to within thread
/// [threadId]'s run, as [ThreadRouting] routes it live and the pages read
/// it: a queued item its own thread's, or the chat's (null); your message
/// its own thread's, which a run holds tagged alone, so the run's when an
/// adapter that marks none read it; another agent's message the chat's, as is
/// what went in with no line of its own ([ChatItemKind.quietStart]); and the
/// rest the run's.
int? inRunOf(ChatItem item, int threadId) => item.queued
    ? item.threadId
    // An ask goes to the chat alone (S900).
    : item.kind == ChatItemKind.yourAsk
    ? null
    : item.kind == ChatItemKind.userText
    ? item.threadId ?? threadId
    : item.kind == ChatItemKind.fromAgent ||
          item.kind == ChatItemKind.quietStart
    ? null
    : threadId;

/// A run of a thread's under way in a transcript: the thread, and where
/// the message that started it starts, and when it came.
typedef ThreadRun = ({int threadId, int start, DateTime at});

/// What one line of a transcript did to its chat's threads (S94).
final class ThreadStep {
  const ThreadStep({
    this.threadId,
    this.opens,
    this.ended,
    this.endsWithIt = false,
  });

  /// The thread the line's items go to; null for the chat.
  final int? threadId;

  /// The span the line opens: a run that goes on after it
  /// ([ThreadSpanKind.turn]), or the line alone
  /// ([ThreadSpanKind.message]); null for none.
  final ThreadSpanKind? opens;

  /// The run the line ended: before it, or with it when [endsWithIt].
  final ThreadRun? ended;

  /// Whether the run [ended] ends with the line, its last: an interrupt.
  final bool endsWithIt;

  static const chat = ThreadStep();
}

/// Which of a chat's threads its transcript's lines go to (S94; threads.md,
/// The agent's answer lands in the thread), read forward, a line at a time
/// by its first item, its turns' ends between them.
///
/// Your message tagged with a thread goes to it. When it starts the
/// agent's turn, nothing of that turn before it, the turn goes there with
/// it, to the turn's end or to your next message, whichever comes first:
/// a run. One the agent took while it worked goes there alone, and the
/// turn it came in stays the chat's (the coordinator on S94, A: "only a
/// turn it starts answers in the thread"). A line that starts a turn nothing
/// typed ([ItemEntry.startsTurn]) ends the run before it, whether that turn's
/// end was read by then or comes late (S873). Another agent's message, the
/// queue's items and what the server typed never move a run, and the
/// chat's pages keep the first two where the run leaves them ([inRunOf]);
/// a compaction neither starts a turn nor carries one on.
///
/// Ruddr's resume goes on with the turn a failure's end cut short, whoever
/// started it (S549; team/p29 A, as TurnAnswers reads it): one that
/// starts the next turn opens that run's thread's again, as Codex's failed
/// task ends its turn before Ruddr resumes it at the limit's reset.
final class ThreadRouting {
  /// With the run a failure's end cut short before the first line it
  /// takes, if any: a run read on from Ruddr's resume that went on with it.
  ThreadRouting([this._cut]);

  ThreadRun? _run;

  /// The run a failure's end cut short, until the next turn starts: Ruddr's
  /// resume starting it goes on with that run's thread.
  ThreadRun? _cut;

  /// The newest message of yours in the turn under way, by its item's id:
  /// the one that opened it, or one it took while it worked; null for none
  /// (S531: a loop's stop its agent makes in it answers that message).
  String? _yours;

  /// Where that message's line starts, and the thread it's in; null for the
  /// chat.
  var _yoursAt = -1;
  int? _yoursThread;

  /// The newest message of yours in the turn under way ([_yours]).
  String? get yoursInTurn => _yours;

  /// Whether the turn under way has a line of its own yet: a message that
  /// comes then comes mid-turn.
  var _turnGoesOn = false;

  /// The run under way; null for none.
  ThreadRun? get run => _run;

  /// The thread whose turn goes on: the run under way's, or the one a
  /// failure's end cut short, which Ruddr's resume goes on with; null for
  /// none.
  int? get turnThread => (_run ?? _cut)?.threadId;

  /// Takes the line at [offset] whose first item is [item], which
  /// [startsTurn] when nothing typed it ([ItemEntry.startsTurn]); returns what
  /// it did.
  ThreadStep take(ChatItem item, int offset, {bool startsTurn = false}) {
    if (item.queued) {
      return ThreadStep(threadId: item.threadId);
    }
    if (isInterrupt(item)) {
      final run = _run;
      endTurn();
      return run == null
          ? ThreadStep.chat
          : ThreadStep(threadId: run.threadId, ended: run, endsWithIt: true);
    }
    // A compaction comes at rest as within a turn, with no turn's end
    // after it at rest (claude/compacted.jsonl): it neither starts a turn
    // nor carries one on.
    if (item.kind == ChatItemKind.compaction) {
      return ThreadStep(threadId: _run?.threadId);
    }
    // What went in with no line of its own: the turn is its agent's next
    // step's, or your message's (S966).
    if (item.kind == ChatItemKind.quietStart) return ThreadStep.chat;
    final over = startsTurn ? endTurn() : null;
    final starts = !_turnGoesOn;
    _turnGoesOn = true;
    final cut = _cut;
    if (starts) _cut = null;
    if (starts && cut != null && item.ruddrResume == true) {
      _run = (threadId: cut.threadId, start: offset, at: item.at);
      return ThreadStep(threadId: cut.threadId, opens: ThreadSpanKind.turn);
    }
    if (isYours(item)) {
      _yours = item.id;
      _yoursAt = offset;
      _yoursThread = item.threadId;
      final ended = over ?? _run;
      final threadId = item.threadId;
      if (threadId == null) {
        _run = null;
        return ThreadStep(ended: ended);
      }
      if (!starts) {
        // Within its own thread's run, the run holds it already.
        if (_run?.threadId == threadId) return ThreadStep(threadId: threadId);
        return ThreadStep(threadId: threadId, opens: ThreadSpanKind.message);
      }
      _run = (threadId: threadId, start: offset, at: item.at);
      return ThreadStep(
        threadId: threadId,
        opens: ThreadSpanKind.turn,
        ended: ended,
      );
    }
    final run = _run;
    return run == null
        ? ThreadStep(ended: over)
        : ThreadStep(threadId: inRunOf(item, run.threadId));
  }

  /// Takes a turn's end, Claude's turn_duration or Codex's task_complete
  /// or interrupt, [failed] when a failure ended it; returns the run it
  /// ended, if any.
  ThreadRun? endTurn({bool failed = false}) {
    final run = _run;
    _run = null;
    _cut = failed ? run : null;
    _yours = null;
    _turnGoesOn = false;
    return run;
  }

  /// Takes an earlier turn's end, read late, which stands at [end]
  /// ([lateEndAt]; S873): the turn that goes on keeps its thread's run, one
  /// begun since, or that of your message since. Returns the run it ended, if
  /// any: any other's.
  ThreadRun? endedAt(int end) {
    final run = _run;
    if (run == null ||
        run.start > end ||
        (_yoursAt > end && _yoursThread == run.threadId)) {
      return null;
    }
    _run = null;
    return run;
  }
}

/// [inner], with each message of yours tagged with one of its chat's
/// threads (S94; [threadTag]) marked with it, [threadOf] finding it by
/// its number, and showing your words alone: as it's parsed, and as the
/// readers within hand it back at the settle, as a message whose images'
/// paths came on a later line is (L510; [markedWithThread] marks once).
final class ThreadsMarked implements TranscriptAdapter {
  ThreadsMarked(this.inner, this.threadOf);

  final TranscriptAdapter inner;
  final TaggedThread? Function(int number) threadOf;

  @override
  List<String> get queueHints => inner.queueHints;

  @override
  bool mayTellAnswer(String line) => inner.mayTellAnswer(line);

  @override
  bool maySay(String line) => inner.maySay(line);

  @override
  String lineMarkOf(String itemId) => inner.lineMarkOf(itemId);

  @override
  VersionNamed? versionOf(String line) => inner.versionOf(line);

  @override
  List<ChatItem> settle(List<ChatItem> items) => [
    for (final item in inner.settle(items)) markedWithThread(item, threadOf),
  ];

  @override
  TranscriptEntry parse(String line) => switch (inner.parse(line)) {
    final ItemEntry entry when entry.item.kind == ChatItemKind.userText =>
      entry.drawing(markedWithThread(entry.item, threadOf)),
    final entry => entry,
  };
}
