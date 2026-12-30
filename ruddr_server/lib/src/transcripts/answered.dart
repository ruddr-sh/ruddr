import 'package:ruddr_client/message_words.dart' show picturesLine;

import '../chats/chat_images.dart' show ChatImages;
import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'line_machine.dart' show isAgentStep;
import 'thread_routing.dart' show isOfThread;
import 'transcript_place.dart';
import 'whose_turns.dart';
import 'words_to_you.dart' show holdsYourNote;

/// Whether [item] is the agent's words to whoever's turn it is: its text,
/// but an error's line that a cause marks ([ChatItem.failureCause]), which
/// the thread never draws as its words (S204, S244): a usage limit's line
/// stands in its place, and a lost connection's or capacity's run's line
/// for it; one whose cause its adapter maps to none, unknown, still draws
/// as the agent's, but answers no one (S549).
bool isAgentWords(ChatItem item) =>
    item.kind == ChatItemKind.assistantText && item.failureCause == null;

/// Whether [line], one that only Ruddr's own record of a chat holds, was said
/// there, by you or its agent (S805): a message of yours that went in with no
/// line its transcript draws (S752), or its agent's last words that your PC's
/// disk took none of (S749). Any other says what Ruddr did, or draws a card.
bool isSaid(ChatItem line) =>
    line.kind == ChatItemKind.userText || isAgentWords(line);

/// Whether [item] is words a chat's row names as its line (S380;
/// ChatListRow.line): yours, or its agent's ([isAgentWords]), in the chat
/// itself, never queued. A failure's line counts in its place: a usage
/// limit's, for every agent, and a lost connection's run.
bool isRowWords(ChatItem item) =>
    (item.kind == ChatItemKind.userText || isAgentWords(item)) &&
    !item.queued &&
    item.threadId == null;

/// What a chat's row says of [item], a message (L682): its words, yours
/// without what stands in them for its images, or, with no words,
/// [picturesLine].
String? rowTextOf(ChatItem item) {
  if (item.kind != ChatItemKind.userText) return item.text;
  final (:words, :images) = ChatImages.apart(item.text ?? '');
  final pictures = images + (item.images?.length ?? 0);
  if (pictures == 0) return item.text;
  return words.trim().isEmpty ? picturesLine(pictures) : words;
}

/// Whether a turn answered you (S82; ChatListRow.answeredAt), read forward
/// from its start, the transcript's turn end before it: it holds a message
/// of yours with the agent's words after it ([isAgentWords]). A message of
/// yours is one you typed, as the agent took it at rest or while it worked, or
/// an ask you sent as its box came ([isYours]; S900); another agent's mail, a
/// notice of hc's own and the server's other typed notes, which draw no item,
/// never are. The end of a job that the agent left running in such a turn, after
/// your message, stands for one where it begins a turn: its words then answer you
/// (S941; [YourJobs]), but for what a lone `·` follows there, which says that it has
/// nothing for you. An interrupt ends the turn
/// it stops unanswered, with no turn end of its own, Claude's line
/// ([isInterrupt]) or Codex's [TurnAborted]: what comes after it is the
/// next turn's.
///
/// Ruddr's resume ([ChatItem.ruddrResume]) goes on with the turn it cut
/// short, whoever started it (team/p29 A): your message before it, and the
/// agent's words after it, are one turn that answered you. A failure that
/// ended that turn with an end of its own, as Codex's failed task does,
/// ends it for what it answered, and leaves whose it was to the resume.
///
/// An earlier turn's end, read late among this one's lines, ends what came
/// before its place alone ([endedAt]; S873): the turn goes on with what came
/// after it.
final class TurnAnswers {
  /// The turn so far, by what each message that may have begun it holds, to
  /// the next: an end read late tells which one did. What came before the
  /// first of them comes first.
  final _parts = [_Part(-1)];

  /// The turn a failure ended just before, which Ruddr's resume goes on with
  /// where it was yours; empty for none.
  var _cut = const <_Part>[];

  /// The jobs left in turns of yours, whose ends begin more of them.
  final jobs = YourJobs();

  /// Whether the end of one of [jobs] began the latest turn told to have ended
  /// ([end], [endedAt]).
  bool get byJob => _byJob;
  var _byJob = false;

  /// Takes [item], the turn's next.
  void take(ChatItem item) {
    if (item.queued || item.kind == ChatItemKind.quietStart) return;
    final cut = _cut.any((part) => part.yours);
    final jobs = _jobsOf(_cut);
    _cut = const [];
    if (isInterrupt(item)) return reset();
    final part = _parts.last;
    if (item.ruddrResume == true) {
      part.yours = part.yours || cut;
      if (part.jobs.isEmpty) part.jobs = jobs;
      return;
    }
    switch (item.kind) {
      case ChatItemKind.userText || ChatItemKind.yourAsk:
        part.takeYours(ofThread: isOfThread(item));
      case ChatItemKind.toolCall:
        if (item.toolCallId case final call?) part.left.add(call);
      case ChatItemKind.assistantText when isAgentWords(item):
        part.yours ? part.answered = true : part.words = true;
      default:
    }
  }

  /// Takes that the turn may leave [jobs] running, which none of its items names
  /// ([ItemEntry.leaves]).
  void leaves(Iterable<String> jobs) => _parts.last.left.addAll(jobs);

  /// Takes the agent's lone `·` ([TranscriptEntry.saysNothing]): what it wrote with no
  /// message of yours before it, as at a job's end, is none to you.
  void saysNothing() => _parts.last.words = false;

  /// A message that starts a turn ([turnStartOf]), or the ends of [jobs], come on
  /// the line at [offset], before it's taken: this one's, or, where no end was
  /// read yet, the next one's.
  void begins(int offset, {List<String> jobs = const []}) =>
      _parts.add(_Part(offset, begun: true, jobs: jobs));

  /// Takes [entry], the turn's next line: its item, Codex's interrupt, or
  /// a failed turn's end, as a turn's read back takes them; a line that
  /// ends its turn as it draws its item, the item first (S259).
  void takeEntry(TranscriptEntry entry) {
    switch (entry) {
      case TranscriptEntry(saysNothing: true):
        saysNothing();
      case ItemEntry(:final item, :final after, leaves: final left):
        take(item);
        after.forEach(take);
        leaves(left);
      case TurnAborted():
        reset();
      default:
    }
    if (turnEndIn(entry) case TurnFinished(:final failure)) {
      end(failed: failure != null);
    }
  }

  /// Whether the turn that ends now answered you, [failed] or not; the next
  /// starts afresh, but for Ruddr's resume of a failed one.
  bool end({bool failed = false}) {
    final ended = [..._parts];
    reset();
    if (failed) _cut = ended;
    _byJob = _begunByJob(ended);
    return _told(ended).answered;
  }

  /// Whether the turn that ended at [end], read late ([lateEndIn]), answered
  /// you: what came up to there is over, and what came after goes on, or was
  /// what a failure ended since.
  bool endedAt(int end) {
    final all = [..._cut, ..._parts];
    bool isOver(_Part part) => part.at <= end;
    final over = [...all.takeWhile(isOver)];
    _keepJobs(over);
    _cut = [..._cut.skipWhile(isOver)];
    _parts.removeWhere(isOver);
    if (_parts.isEmpty) _parts.add(_Part(end));
    _byJob = _begunByJob(over);
    return _told(over).answered;
  }

  /// Whether the end of one of your [jobs] began [parts], a turn's.
  bool _begunByJob(List<_Part> parts) => jobs.holdsAny(_jobsOf(parts));

  /// The jobs whose ends began [parts], a turn's.
  static List<String> _jobsOf(List<_Part> parts) =>
      parts.where((part) => !part.isBlank).firstOrNull?.jobs ?? const [];

  /// Keeps the [jobs] left in [parts], a turn's, once it was yours in the chat
  /// itself: what a side thread's turn left running answers no one there.
  void _keepJobs(List<_Part> parts) {
    var yours = _begunByJob(parts);
    for (final part in parts) {
      if (yours) jobs.addAll(part.early);
      yours = yours || part.yours && !part.ofThread;
      if (yours) jobs.addAll(part.left);
    }
  }

  /// Whether [parts], one after another, are yours, by a message of yours or a
  /// job's end, and hold the agent's words after it.
  ({bool yours, bool answered}) _told(List<_Part> parts) {
    var yours = _begunByJob(parts);
    var answered = false;
    for (final part in parts) {
      answered = answered || part.answered || yours && part.words;
      yours = yours || part.yours;
    }
    return (yours: yours, answered: answered);
  }

  /// Starts afresh, as at a transcript's start: a turn never goes on
  /// across transcripts, but the [jobs] left in one do.
  void reset() {
    _keepJobs([..._cut, ..._parts]);
    _parts
      ..clear()
      ..add(_Part(-1));
    _cut = const [];
  }
}

/// What one message holds of its turn, to the next ([TurnAnswers]).
final class _Part {
  _Part(this.at, {this.begun = false, this.jobs = const []});

  /// Where the message's line starts.
  final int at;

  /// Whether a message began it, or the ends of [jobs], by their names.
  final bool begun;
  List<String> jobs;

  /// The jobs that may have been left in it: before your message, and after it,
  /// or in all of it where it holds none.
  var early = const <String>[];
  var left = <String>[];

  /// Whether it holds a message of yours, and the agent's words after it.
  var yours = false;
  var answered = false;

  /// Whether it holds the agent's words with no message of yours before them:
  /// they answer one of a part before.
  var words = false;

  /// Whether nothing began it, and nothing it keeps came in it yet.
  bool get isBlank => !begun && !yours && !words && left.isEmpty;

  /// Whether all your messages in it are a side thread's.
  var ofThread = false;

  void takeYours({required bool ofThread}) {
    if (!yours) {
      early = left;
      left = [];
    }
    this.ofThread = ofThread && (!yours || this.ofThread);
    yours = true;
  }
}

/// A turn's end, when and where its line stands.
typedef _End = ({DateTime at, TranscriptPlace place});

/// When the agent last answered you (S82), read backwards: the end of the
/// latest turn that answered you, as [TurnAnswers] reads one, from a
/// chat's transcript entries taken newest first. A turn not yet ended, or
/// ended by an interrupt, answers nothing; Ruddr's resume goes on with the
/// turn it cut short, as [TurnAnswers] reads it, across the failed end
/// before it: what the turn answered before that end answered you there,
/// and what it answered after it, at the turn's own end. One your note began
/// answers you where it ends with the agent's words (S941; WordsToYou), as far
/// as the entries taken hold its steps, and one that a job's end began as the
/// turn that job was left in does ([WhoseTurns]), read back to however many turns
/// before. With [readTo], the end of the latest turn read before, as a chat's row
/// keeps it, only a turn that ended after it answers.
final class AnsweredReader {
  AnsweredReader({this.readTo});

  /// The end of the latest turn read before; null for none.
  final DateTime? readTo;

  /// The end of the turn the entries taken are in; null for one under way
  /// at the transcript's end, or one an interrupt ended.
  _End? _end;

  /// Whether the agent's words come in that turn after the entries taken,
  /// since its last end.
  var _replied = false;

  /// Whether that turn ends with the agent's words, none of its steps after
  /// them; null while neither came, and false for one a failure ended.
  bool? _endsInWords;

  /// Whether its agent's lone `·` came in that turn after the entries taken, with
  /// no words after it.
  var _quiet = false;

  /// The turns whose words may have answered you, the newest first, each by the
  /// name it's claimed under: whose it is tells whether they did.
  final _words = <({String name, _End end, bool last, bool quiet})>[];
  var _claimed = 0;

  /// Whose the turns are.
  final _whose = WhoseTurns();

  /// The end of the latest turn that answered you, once found.
  DateTime? get answeredAt => _answered?.at;

  /// Where that end stands (S674); null for none.
  TranscriptPlace? get answeredIn => _answered?.place;
  _End? _answered;

  /// Whether it found it.
  bool get found => _answered != null;

  /// Whether it reached the turns read before.
  bool get reached => _reached;
  var _reached = false;

  /// The ends read late whose place the entries taken haven't reached yet
  /// (S873): the turn after each goes on before its line too.
  final _late = LateEnds();

  /// Whether the entries taken tell all it reads: it found the answer, or
  /// reached the turns read before, with none after them that may have answered
  /// you still untold.
  bool get done => found || _reached && _words.isEmpty;

  /// Whether it took a turn's end and not yet what tells whose it is, so older
  /// entries may tell that the turn answered you (S301): what a read reading only
  /// what a transcript gained since a read before reads back for.
  bool get inTurn =>
      !done && (_end != null || _late.pending || _words.isNotEmpty);

  /// Takes [entry], its line at [place], older than every entry taken so far.
  void take(TranscriptEntry entry, TranscriptPlace place) {
    if (done) return;
    _whose.take(entry);
    _tell();
    if (done) return;
    if (!_reached) _read(entry, place);
  }

  /// Reads what [entry], its line at [place], tells of a turn not read before.
  void _read(TranscriptEntry entry, TranscriptPlace place) {
    // Its end first, as it reads from the newest: a line that ends its turn
    // as it draws its item ends it after that item.
    if (turnEndIn(entry) case final end?) _takeEnd(end, place);
    // One read late, of a turn read before, with none after it: nothing
    // newer ended.
    if (lateEndIn(entry) case TurnFinished(
      :final at,
    ) when _end == null && (readTo?.isAtSameMomentAs(at) ?? false)) {
      _reached = true;
    }
    if (_reached) return;
    switch (entry) {
      // What comes before it is a turn it ended, unanswered.
      case TurnAborted():
        _takeNoEnd();
      case TranscriptEntry(saysNothing: true):
        _endsInWords ??= false;
        _quiet = !_replied;
      case ItemEntry(:final item) when !item.queued:
        // What comes before it is a turn it ended, unanswered.
        isInterrupt(item) ? _takeNoEnd() : _takeItem(item);
      default:
    }
    // What came before your note answered no word of it.
    if (holdsYourNote(entry)) _endsInWords = false;
    // An earlier turn's, read late, stands right above the message it comes
    // before.
    for (final end in _late.take(entry)) {
      if (!_reached) {
        _takeEnd(end, TranscriptPlace(place.path, place.offset - 1));
      }
    }
  }

  /// Takes [end], a turn's, which stands at [place], or the end a failure gave the
  /// turn Ruddr's resume goes on with, before which what it answered answered you
  /// there.
  void _takeEnd(TurnFinished end, TranscriptPlace place) {
    if (readTo case final read? when end.at.isAtSameMomentAs(read)) {
      _reached = true;
      return;
    }
    _end = (at: end.at, place: place);
    _replied = _quiet = false;
    _endsInWords = end.failure == null ? null : false;
  }

  /// What comes before is a turn with no end of its own.
  void _takeNoEnd() {
    _end = null;
    _replied = _quiet = false;
    _endsInWords = null;
  }

  /// Takes [item], the turn's.
  void _takeItem(ChatItem item) {
    if (isAgentWords(item)) {
      if (item.threadId == null) _endsInWords ??= true;
      final end = _end;
      if (_replied || end == null) return;
      _replied = true;
      final name = '${_claimed++}';
      _words.add((
        name: name,
        end: end,
        last: _endsInWords ?? false,
        quiet: _quiet,
      ));
      _whose.claim(name);
    } else if (isAgentStep(item)) {
      _endsInWords ??= false;
    }
  }

  /// Takes what [_whose] told of [_words]: the newest that answered you, once
  /// every newer one is another's.
  void _tell() {
    for (final (:name, :end, :last, :quiet) in [..._words]) {
      switch (_whose.of(name)) {
        case null:
          return;
        case Whose.noted when !last:
          // The words it ends with aren't to you, but a message of yours before
          // that note may have them for its answer.
          return _whose.claim(name);
        case Whose.yours when quiet && _whose.isByJob(name):
        case Whose.another:
          _words.removeAt(0);
        case Whose.yours || Whose.noted:
          _answered = end;
          return;
      }
    }
  }

  /// Takes the start of the transcript whose entries were taken: the next
  /// are an older transcript's, where what comes after its last turn end
  /// is a turn that never ended.
  void transcriptStart() {
    _late.clear();
    _whose.transcriptStarts();
    _tell();
    _takeNoEnd();
  }
}
