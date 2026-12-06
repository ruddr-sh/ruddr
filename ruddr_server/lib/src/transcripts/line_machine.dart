import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'launch_reads.dart' show BackgroundCommand;

// The one machine that decides what names a chat's live line (S336;
// chat.md, *One machine decides it*; docs/probes/s330-live-line.md, 4),
// and the one record of the commands its agent left running, that the
// machine, a page and the chat's row each ask.

/// Whether [item] is a step of its agent's (chat.md, *Its next step*): what
/// moves its live line, and what makes the record of a command it left
/// running late once it comes between that command's call, or its latest
/// poll, and its record. Your message or another agent's that starts its
/// turn, its words, a progress note, a call, a poll, the item standing for
/// a call, or the line drawn in place of its call of the agents' CLI are;
/// a thinking, which Codex writes only once it's over (live-line-r2/p1 A),
/// a result, a compaction or a notice are not, nor anything no step
/// ([ChatItem.noStep]): a late record, or a script that runs no command of
/// its own (*One machine decides it*, 5).
bool isStep(ChatItem item) =>
    item.noStep != true &&
    !item.queued &&
    switch (item.kind) {
      ChatItemKind.userText ||
      ChatItemKind.fromAgent ||
      ChatItemKind.assistantText ||
      ChatItemKind.progressNote ||
      ChatItemKind.toolCall ||
      ChatItemKind.startedAgent ||
      ChatItemKind.toAgent ||
      ChatItemKind.madeWorktree ||
      ChatItemKind.freshAgent ||
      ChatItemKind.stateUpdated ||
      ChatItemKind.stateDropped => true,
      _ => false,
    };

/// One command a call left running (S58), as its ledger links it: the call
/// that started it, the session its output named, each poll of it, and its
/// record once it ends.
final class _Command {
  _Command({required this.call, required this.command, required this.since});

  /// The id of the call that started it.
  final String call;

  /// Its command as its call names it; null for a script that names none
  /// (chat.md, *One machine decides it*, 5).
  final String? command;

  /// When its call was made.
  final DateTime since;

  /// The id of its record, once it ended, and where that record's line
  /// starts.
  String? record;
  int? recordAt;

  /// Whether a step of its agent's came since its call's output, or since
  /// its latest poll of it: its record, landing now, lands late.
  var passed = false;

  /// Whether its record landed late, no step of its agent's.
  var late = false;
}

/// The one record of the commands an agent left running past their calls
/// (S336; chat.md, *One machine decides it*, 2), as Codex's `exec` leaves a
/// command given a short yield running: its call's output names the
/// session the command runs on ([CallEnded.session]), each poll names it as
/// the session it writes to ([ItemEntry.pollsSession]), and the command's
/// record, written once it ends, names it too ([ItemEntry.endsSession]).
///
/// It takes a transcript's lines in order, each once, from its start, as
/// its background reader reads them (CodexCommands), then a tail feeds it
/// those it reads on: whoever reads a line first takes it ([take]). It
/// keeps each link, call to session to record, for the transcript's life,
/// and finds each by every id a page may hold alone: the call's, the
/// record's and each poll's. It decides a record's lateness once, as the
/// record lands: late when a step of its agent's ([isStep]) came since its
/// call's output, or since its latest poll of it. A poll is a step, which
/// passes every other command, and after which its own command's record
/// stands for it. Plain data, so a reader apart can read on with a copy.
final class CommandLedger {
  /// Past the start of the last line it took: a line that starts before
  /// it was taken already.
  var readTo = 0;

  /// The calls whose output hasn't come, by id, the newest [_keptCalls].
  final _pending = <String, _Command>{};
  static const _keptCalls = 64;

  /// The commands running, by the session their call's output named,
  /// oldest first.
  final _open = <String, _Command>{};

  /// Each command, by its call's id, its record's and each poll's.
  final _byCall = <String, _Command>{};
  final _byRecord = <String, _Command>{};
  final _byPoll = <String, _Command>{};

  /// The sessions whose record came before any call's output named them,
  /// as a command a call waited on, the newest [_keptEnds].
  final _endedFirst = <String>{};
  static const _keptEnds = 1024;

  /// Takes [entry], the line that starts at offset [at], unless it took
  /// that line already.
  void take(TranscriptEntry entry, {required int at}) {
    if (at < readTo) return;
    readTo = at + 1;
    switch (entry) {
      // A poll: a step that names the command it waits on, after which
      // that command's record stands for it.
      case ItemEntry(:final item, pollsSession: final session?):
        final polled = _open[session];
        if (polled != null) _byPoll[item.id] = polled;
        for (final command in _open.values) {
          command.passed = !identical(command, polled);
        }
        return;
      // A command's record, which ends it, the call that left it running
      // or its poll standing for it until then; one that came before any
      // output named its session ends a command a call waited on. Either,
      // unless late, stands for its call: a step, below, as a script's
      // that names no command is once its own command's record lands
      // (chat.md, *One machine decides it*, 5).
      case ItemEntry(:final item, endsSession: final session?):
        final command = _open.remove(session);
        if (command == null) {
          _endedFirst.add(session);
          if (_endedFirst.length > _keptEnds) {
            _endedFirst.remove(_endedFirst.first);
          }
        } else {
          command
            ..record = item.id
            ..recordAt = at
            ..late = command.passed;
          _byRecord[item.id] = command;
        }
      // A call made, whose output may name a command it leaves running.
      case ItemEntry(:final item, transient: true) when RunningCalls.runs(item):
        final id = item.toolCallId ?? item.id;
        _pending[id] = _Command(
          call: id,
          command: item.noStep == true ? null : item.toolSummary,
          since: item.at,
        );
        if (_pending.length > _keptCalls) _pending.remove(_pending.keys.first);
      case CallEnded(:final callId, :final session):
        final command = _pending.remove(callId);
        if (command == null || session == null) return;
        if (_endedFirst.remove(session) || _open.containsKey(session)) return;
        _open[session] = command;
        _byCall[callId] = command;
        return;
      default:
    }
    if (_steps(entry)) {
      for (final command in _open.values) {
        command.passed = true;
      }
    }
  }

  /// Whether [entry] is a step of its agent's: its turn's start or end, or
  /// a line that draws one ([isStep]) as its marks stand ([mark]), never a
  /// record that landed late.
  bool _steps(TranscriptEntry entry) =>
      turnStartOf(entry) != null ||
      endsTurn(entry) ||
      switch (entry) {
        ItemEntry(:final item, :final after) => [
          item,
          ...after,
        ].any((each) => isStep(mark(each))),
        _ => false,
      };

  /// [item] as its marks stand: a command's record that landed late, no
  /// step ([ChatItem.noStep]); a poll naming the command it waits on
  /// ([ChatItem.waitsOn]), as the call that left it running names it.
  ChatItem mark(ChatItem item) {
    if (_byRecord[item.id] case _Command(late: true)) {
      return item.copyWith(noStep: true);
    }
    if (_byPoll[item.id]?.command case final command?) {
      return item.copyWith(waitsOn: command);
    }
    return item;
  }

  /// [entry] as its items' marks stand ([mark]).
  TranscriptEntry marked(TranscriptEntry entry) => switch (entry) {
    ItemEntry(:final item, :final after)
        when _byRecord.containsKey(item.id) ||
            _byPoll.containsKey(item.id) ||
            after.any((each) => _byRecord.containsKey(each.id)) =>
      entry.drawing(mark(item)).followedBy([
        for (final each in after) mark(each),
      ]),
    _ => entry,
  };

  /// Whether call [callId]'s output named a command it left running, as
  /// far as it read: whether that command ended or not, [leftRunning] says,
  /// whatever a reader read after the call.
  bool leftOne(String callId) => _byCall.containsKey(callId);

  /// Whether call [callId] left a command running that hasn't ended as
  /// far as it read, or by the line that starts at offset [at] when given,
  /// as a tail reads on: its call stands, ended, until that record lands.
  bool leftRunning(String callId, {int? at}) => switch (_byCall[callId]) {
    _Command(record: null) => true,
    _Command(:final recordAt?) => at != null && recordAt > at,
    _ => false,
  };

  /// The id of the call whose place record [recordId] takes: the call that
  /// left its command running; null for any other.
  String? callOf(String recordId) => _byRecord[recordId]?.call;

  /// The command poll [pollId] waits on, and when its call was made; null
  /// for one whose command it doesn't know, or that names none.
  BackgroundCommand? polledBy(String pollId) => switch (_byPoll[pollId]) {
    _Command(:final command?, :final since) => (
      command: command,
      since: since,
    ),
    _ => null,
  };

  /// The commands left running now, oldest first, each named by its call,
  /// and one a script built, as through a variable, by nothing until its
  /// record names it (chat.md, *One machine decides it*, 5): it counts all
  /// the same (shell.md, *Quiet marks, never calls*).
  List<BackgroundCommand> get running => [
    for (final command in _open.values)
      (command: command.command, since: command.since),
  ];

  /// Takes what [read], a copy of it that read on apart, holds: the same
  /// record, read further (BackgroundReader).
  void adopt(CommandLedger read) {
    readTo = read.readTo;
    _pending
      ..clear()
      ..addAll(read._pending);
    _open
      ..clear()
      ..addAll(read._open);
    _byCall
      ..clear()
      ..addAll(read._byCall);
    _byRecord
      ..clear()
      ..addAll(read._byRecord);
    _byPoll
      ..clear()
      ..addAll(read._byPoll);
    _endedFirst
      ..clear()
      ..addAll(read._endedFirst);
  }
}

/// The one machine that decides what names a chat's live line while its
/// agent works on a turn (S336; chat.md, *One machine decides it*), from
/// the items its agent's lines draw, in order, as its ledger marks them
/// ([CommandLedger]). A tail reads each line live, and its open turn
/// replayed at its start, so that live, after a restart and reopened it
/// says the same.
///
/// - Its turn's start, or back from an Allow? or a question: Working, and
///   Thinking at a thinking until its first step.
/// - A progress note: its words, through the calls of its own line, as
///   Antigravity's (S321).
/// - A call: the call it runs, its item standing for it once it lands, and
///   ended until its next step; a call's end changes nothing.
/// - A poll of a command left running: that command.
/// - Its words to you: Working, as its words name the line by hc.
/// - A thinking between two steps, a script that runs no command, a late
///   record and another command's result: nothing.
/// - Its turn's end: nothing.
final class LineMachine {
  ChatStep? _step;

  /// When what names the line was written, or when its agent went back to
  /// work after it.
  DateTime? _at;

  /// Whether its agent took no step since it went to work: a thinking
  /// says Thinking then.
  var _fresh = false;

  /// The ids of the calls it took since its turn began: one told again, as
  /// it ended, changes the line only when it names it.
  final _seen = <String>{};

  /// What names the line now; null outside a turn.
  ChatStep? get step => _step;

  /// Its agent went to work on a turn at [at], in thread [threadId] (S94):
  /// Working until its first step.
  void began({required DateTime? at, int? threadId}) {
    _seen.clear();
    _working(threadId, at: at, fresh: true);
  }

  /// Its agent went to work at [since], as hc's word dates it (chat.md,
  /// *Its next step*, 4 and 5): back from an Allow? or a question in the
  /// same turn when what names the line was written before it. Then the
  /// call it allowed while it still runs, [running], the newest of its
  /// calls running, names it, else Working until its next step. Live, and
  /// as its turn is read back after a restart, it says the same.
  void wentToWork(DateTime since, List<ChatItem> running) {
    if (_step == null) return;
    if (_at case final at? when !at.isBefore(since)) return;
    _at = since;
    final call = running.where((item) => isStep(item)).lastOrNull;
    if (call != null) {
      _step = ChatStep(
        kind: ChatStepKind.call,
        text: call.toolSummary,
        item: _light(call),
        threadId: call.threadId,
      );
      _fresh = false;
      return;
    }
    _working(_step?.threadId, at: since, fresh: true);
  }

  /// Takes the items one line of its agent's draws, in order, as marked.
  void take(List<ChatItem> line) {
    final fresh = <ChatItem>[];
    for (final item in line) {
      if (item.kind != ChatItemKind.toolCall || _seen.add(item.id)) {
        fresh.add(item);
      } else {
        _update(item);
      }
    }
    final note = fresh
        .where((item) => item.kind == ChatItemKind.progressNote)
        .lastOrNull;
    if (note != null) {
      _step = ChatStep(
        kind: ChatStepKind.words,
        text: note.text,
        threadId: note.threadId,
      );
      _at = note.at;
      _fresh = false;
      return;
    }
    fresh.forEach(_takeOne);
  }

  /// Takes [items], calls told again as they ended: the call that names the
  /// line, as it ended, which changes nothing else.
  void ended(Iterable<ChatItem> items) => items.forEach(_update);

  /// Its agent's turn ended, or was stopped: nothing names the line.
  void end() {
    _step = null;
    _at = null;
    _fresh = false;
    _seen.clear();
  }

  void _takeOne(ChatItem item) {
    if (item.queued) return;
    switch (item.kind) {
      case ChatItemKind.userText || ChatItemKind.fromAgent:
        _working(item.threadId, at: item.at, fresh: true);
      case ChatItemKind.assistantText:
        _working(item.threadId, at: item.at, fresh: false);
      case ChatItemKind.thinking when _fresh:
        _step = ChatStep(kind: ChatStepKind.thinking, threadId: item.threadId);
        _at = item.at;
      case ChatItemKind.toolCall when item.noStep == true:
        if (item.running && item.waitsOn != null) {
          _step = ChatStep(
            kind: ChatStepKind.waits,
            text: item.waitsOn,
            item: _light(item),
            threadId: item.threadId,
          );
          _at = item.at;
          _fresh = false;
        }
      case _ when isStep(item):
        _step = ChatStep(
          kind: ChatStepKind.call,
          text: item.kind == ChatItemKind.toolCall ? item.toolSummary : null,
          item: _light(item),
          threadId: item.threadId,
        );
        _at = item.at;
        _fresh = false;
      default:
    }
  }

  void _working(
    int? threadId, {
    required DateTime? at,
    required bool fresh,
  }) {
    _step = ChatStep(kind: ChatStepKind.working, threadId: threadId);
    _at = at;
    _fresh = fresh;
  }

  /// [item], told again, in the step that names it.
  void _update(ChatItem item) {
    final step = _step;
    if (step?.item?.id != item.id) return;
    _step = step!.copyWith(item: _light(item));
  }

  /// [item] as the line carries it: with no output, which a call's line
  /// never draws, nor a team call's result.
  static ChatItem _light(ChatItem item) => item.copyWith(
    text: item.kind == ChatItemKind.toolCall ? null : item.text,
    result: null,
  );

  /// Whether [a] and [b] name the line alike.
  static bool same(ChatStep? a, ChatStep? b) {
    if (a == null || b == null) return a == null && b == null;
    final (x, y) = (a.item, b.item);
    return a.kind == b.kind &&
        a.text == b.text &&
        a.threadId == b.threadId &&
        x?.id == y?.id &&
        x?.running == y?.running &&
        x?.noStep == y?.noStep &&
        x?.waitsOn == y?.waitsOn &&
        x?.toolSummary == y?.toolSummary;
  }
}
