import 'package:ruddr_client/message_words.dart' show picturesLine;

import '../chats/chat_images.dart' show ChatImages;
import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'transcript_place.dart';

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
/// notice (a job's end, hc's own) and the server's other typed notes, which
/// draw no item, never are. An interrupt ends the turn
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

  /// Takes [item], the turn's next.
  void take(ChatItem item) {
    if (item.queued) return;
    final cut = _told(_cut).yours;
    _cut = const [];
    if (isInterrupt(item)) return reset();
    final part = _parts.last;
    if (item.ruddrResume == true) {
      part.yours = part.yours || cut;
      return;
    }
    switch (item.kind) {
      case ChatItemKind.userText || ChatItemKind.yourAsk:
        part.yours = true;
      case ChatItemKind.assistantText when isAgentWords(item):
        part.yours ? part.answered = true : part.words = true;
      default:
    }
  }

  /// A message that starts a turn ([turnStartOf]) comes on the line at
  /// [offset], before it's taken: this one's, or, where no end was read yet,
  /// the next one's.
  void begins(int offset) => _parts.add(_Part(offset));

  /// Takes [entry], the turn's next line: its item, Codex's interrupt, or
  /// a failed turn's end, as a turn's read back takes them; a line that
  /// ends its turn as it draws its item, the item first (S259).
  void takeEntry(TranscriptEntry entry) {
    switch (entry) {
      case ItemEntry(:final item):
        take(item);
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
    return _told(ended).answered;
  }

  /// Whether the turn that ended at [end], read late ([lateEndIn]), answered
  /// you: what came up to there is over, and what came after goes on, or was
  /// what a failure ended since.
  bool endedAt(int end) {
    final all = [..._cut, ..._parts];
    bool isOver(_Part part) => part.at <= end;
    _cut = [..._cut.skipWhile(isOver)];
    _parts.removeWhere(isOver);
    if (_parts.isEmpty) _parts.add(_Part(end));
    return _told([...all.takeWhile(isOver)]).answered;
  }

  /// Whether [parts], one after another, hold a message of yours, and the
  /// agent's words after it.
  static ({bool yours, bool answered}) _told(List<_Part> parts) {
    var yours = false;
    var answered = false;
    for (final part in parts) {
      answered = answered || part.answered || yours && part.words;
      yours = yours || part.yours;
    }
    return (yours: yours, answered: answered);
  }

  /// Starts afresh, as at a transcript's start: a turn never goes on
  /// across transcripts.
  void reset() {
    _parts
      ..clear()
      ..add(_Part(-1));
    _cut = const [];
  }
}

/// What one message holds of its turn, to the next ([TurnAnswers]).
final class _Part {
  _Part(this.at);

  /// Where the message's line starts.
  final int at;

  /// Whether it holds a message of yours, and the agent's words after it.
  var yours = false;
  var answered = false;

  /// Whether it holds the agent's words with no message of yours before them:
  /// they answer one of a part before.
  var words = false;
}

/// A turn's end, when and where its line stands.
typedef _End = ({DateTime at, TranscriptPlace place});

/// When the agent last answered you (S82), read backwards: the end of the
/// latest turn that answered you, as [TurnAnswers] reads one, from a
/// chat's transcript entries taken newest first. A turn not yet ended, or
/// ended by an interrupt, answers nothing; Ruddr's resume goes on with the
/// turn it cut short, as [TurnAnswers] reads it, across the failed end
/// before it: what the turn answered before that end answered you there,
/// and what it answered after it, at the turn's own end. With [readTo], the
/// end of the latest turn read before, as a chat's row keeps it, it reads
/// only the turns that ended after it.
final class AnsweredReader {
  AnsweredReader({this.readTo});

  /// The end of the latest turn read before; null for none.
  final DateTime? readTo;

  /// The end of the turn the entries taken are in; null for one under way
  /// at the transcript's end, or one an interrupt ended.
  _End? _end;

  /// Whether the agent's words come in that turn after the entries taken.
  var _replied = false;

  /// Whether Ruddr's resume came in that turn after the entries taken, and
  /// since its last end: a failed end before it ends no turn.
  var _resumed = false;

  /// The end of that turn after a failed end the entries taken passed,
  /// when the agent's words came after it: the turn answered you there,
  /// once it is yours.
  _End? _carried;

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
  /// reached the turns read before.
  bool get done => found || _reached;

  /// Whether it took a turn's end and not yet its start, so older entries
  /// may tell that the turn answered you (S301): what a read reading only
  /// what a transcript gained since a read before reads back for.
  bool get inTurn => !done && (_end != null || _late.pending);

  /// Takes [entry], its line at [place], older than every entry taken so far.
  void take(TranscriptEntry entry, TranscriptPlace place) {
    if (done) return;
    // Its end first, as it reads from the newest: a line that ends its turn
    // as it draws its item ends it after that item.
    if (turnEndIn(entry) case final end?) _takeEnd(end, place);
    if (done) return;
    // One read late, of a turn read before, with none after it: nothing
    // newer ended.
    if (lateEndIn(entry) case TurnFinished(
      :final at,
    ) when _end == null && (readTo?.isAtSameMomentAs(at) ?? false)) {
      _reached = true;
      return;
    }
    _takeItem(entry);
    // An earlier turn's, read late, stands right above the message it comes
    // before.
    for (final end in _late.take(entry)) {
      if (!done) _takeEnd(end, TranscriptPlace(place.path, place.offset - 1));
    }
  }

  /// Takes [end], a turn's, which stands at [place].
  void _takeEnd(TurnFinished end, TranscriptPlace place) {
    switch (end) {
      // The end a failure gave the turn Ruddr's resume goes on with: the
      // turn goes on before it, what it answered before it answering you
      // here, as the live tail tells it.
      case TurnFinished(failure: _?, :final at) when _resumed:
        _resumed = false;
        if (_replied) _carried = _end;
        if (_carried == null) {
          if (readTo case final read? when at.isAtSameMomentAs(read)) {
            _reached = true;
            return;
          }
        }
        _end = (at: at, place: place);
        _replied = false;
      case TurnFinished(:final at):
        _resumed = false;
        _carried = null;
        if (readTo case final read? when at.isAtSameMomentAs(read)) {
          _reached = true;
          return;
        }
        _end = (at: at, place: place);
        _replied = false;
    }
  }

  /// Takes the item [entry] draws, or the turn it aborts.
  void _takeItem(TranscriptEntry entry) {
    switch (entry) {
      // What comes before it is a turn it ended, unanswered.
      case TurnAborted():
        _end = null;
        _replied = false;
        _resumed = false;
        _carried = null;
      case ItemEntry(:final item) when !item.queued:
        // What comes before it is a turn it ended, unanswered.
        if (isInterrupt(item)) {
          _end = null;
          _replied = false;
          _resumed = false;
          _carried = null;
          return;
        }
        if (item.ruddrResume == true) {
          _resumed = true;
          return;
        }
        switch (item.kind) {
          case ChatItemKind.assistantText when isAgentWords(item):
            _replied = true;
          case ChatItemKind.userText || ChatItemKind.yourAsk
              when _replied || _carried != null:
            _answered = _carried ?? _end;
          default:
        }
      default:
    }
  }

  /// Takes the start of the transcript whose entries were taken: the next
  /// are an older transcript's, where what comes after its last turn end
  /// is a turn that never ended.
  void transcriptStart() {
    _late.clear();
    _end = null;
    _replied = false;
    _resumed = false;
    _carried = null;
  }
}
