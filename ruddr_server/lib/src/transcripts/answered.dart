import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';

/// Whether a turn answered you (S82; ChatListRow.answeredAt), read forward
/// from its start, the transcript's turn end before it: it holds a message
/// of yours with the agent's words after it. A message of yours is one you
/// typed, as the agent took it at rest or while it worked; another agent's
/// mail, a notice (a job's end, hc's own) and the server's typed note,
/// which draws no item, never are. An interrupt ends the turn it stops
/// unanswered, with no turn end of its own, Claude's line ([isInterrupt])
/// or Codex's [TurnAborted]: what comes after it is the next turn's. So
/// does Ruddr's resume ([ChatItem.ruddrResume]; team/p22 B): the turn it
/// starts is Ruddr's, which answers no one but a message of yours that
/// comes in it.
final class TurnAnswers {
  var _yours = false;
  var _answered = false;

  /// Takes [item], the turn's next.
  void take(ChatItem item) {
    if (item.queued) return;
    if (isInterrupt(item) || item.ruddrResume == true) return reset();
    switch (item.kind) {
      case ChatItemKind.userText:
        _yours = true;
      case ChatItemKind.assistantText when _yours:
        _answered = true;
      default:
    }
  }

  /// Takes [entry], the turn's next line: its item, or Codex's interrupt.
  void takeEntry(TranscriptEntry entry) {
    switch (entry) {
      case ItemEntry(:final item):
        take(item);
      case TurnAborted():
        reset();
      default:
    }
  }

  /// Whether the turn that ends now answered you; the next starts afresh.
  bool end() {
    final answered = _answered;
    reset();
    return answered;
  }

  /// Starts afresh, as at a transcript's start: a turn never goes on
  /// across transcripts.
  void reset() {
    _yours = false;
    _answered = false;
  }
}

/// When the agent last answered you (S82), read backwards: the end of the
/// latest turn that answered you, as [TurnAnswers] reads one, from a
/// chat's transcript entries taken newest first. A turn not yet ended, or
/// ended by an interrupt, answers nothing, nor does the turn Ruddr's resume
/// starts, but for a message of yours in it, and the one it cut short. With [readTo], the end of the
/// latest turn read before, as a chat's row keeps it, it reads only the
/// turns that ended after it.
final class AnsweredReader {
  AnsweredReader({this.readTo});

  /// The end of the latest turn read before; null for none.
  final DateTime? readTo;

  /// The end of the turn the entries taken are in; null for one under way
  /// at the transcript's end, or one an interrupt ended.
  DateTime? _end;

  /// Whether the agent's words come in that turn after the entries taken.
  var _replied = false;

  /// The end of the latest turn that answered you, once found.
  DateTime? get answeredAt => _answeredAt;
  DateTime? _answeredAt;

  /// Whether it found it.
  bool get found => _answeredAt != null;

  /// Whether it reached the turns read before.
  bool get reached => _reached;
  var _reached = false;

  /// Whether the entries taken tell all it reads: it found the answer, or
  /// reached the turns read before.
  bool get done => found || _reached;

  /// Takes [entry], older than every entry taken so far.
  void take(TranscriptEntry entry) {
    if (done) return;
    switch (entry) {
      case TurnFinished(:final at):
        if (readTo case final read? when !at.isAfter(read)) {
          _reached = true;
          return;
        }
        _end = at;
        _replied = false;
      // What comes before it is a turn it ended, unanswered.
      case TurnAborted():
        _end = null;
        _replied = false;
      case ItemEntry(:final item) when !item.queued:
        // What comes before it is a turn it ended, unanswered: an
        // interrupt's, or the one Ruddr's resume goes on from (team/p22 B).
        if (isInterrupt(item) || item.ruddrResume == true) {
          _end = null;
          _replied = false;
          return;
        }
        switch (item.kind) {
          case ChatItemKind.assistantText:
            _replied = true;
          case ChatItemKind.userText when _replied:
            _answeredAt = _end;
          default:
        }
      default:
    }
  }

  /// Takes the start of the transcript whose entries were taken: the next
  /// are an older transcript's, where what comes after its last turn end
  /// is a turn that never ended.
  void transcriptStart() {
    _end = null;
    _replied = false;
  }
}
