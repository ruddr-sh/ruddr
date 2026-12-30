import 'dart:typed_data';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'entry.dart';
import 'launch_reads.dart' show BackgroundCommand, LeftRun, ScanPlace;
import 'run_ledger.dart';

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

/// Whether [item] is a step its agent took itself: its words, a note or a call,
/// never the message that came to it ([isStep]).
bool isAgentStep(ChatItem item) =>
    isStep(item) &&
    item.kind != ChatItemKind.userText &&
    item.kind != ChatItemKind.fromAgent;

/// One command a call left running (S58), as its ledger links it: the call
/// that started it, the session its output named, each poll of it, and its
/// record once it ends.
final class _Command {
  _Command({
    required this.call,
    required this.command,
    required this.code,
    required this.since,
    required this.callAt,
  });

  /// The id of the call that started it.
  final String call;

  /// Its command as its call names it; null for a script that names none
  /// (chat.md, *One machine decides it*, 5).
  final String? command;

  /// Whether [command] is code, as its call's adapter marks its words
  /// (S426; [ChatItem.toolSummaryCode]); null for one a scan kept before
  /// S426.
  final bool? code;

  /// When its call was made.
  final DateTime since;

  /// Where its call's line starts: a session whose record lands after it
  /// is one its call ran, ended, whatever names it after (S360).
  final int callAt;

  /// The session it runs on, once an output of its call named it.
  String? session;

  /// The id of its record, once it ended, and where that record's line
  /// starts.
  String? record;
  int? recordAt;

  /// Whether a step of its agent's came since its call's output, or since
  /// its latest poll of it: its record, landing now, lands late.
  var passed = false;

  /// Whether its record landed late, no step of its agent's.
  var late = false;

  /// Another command its call started, on a session of its own, as a
  /// cell's script may start a second.
  _Command another() => _Command(
    call: call,
    command: command,
    code: code,
    since: since,
    callAt: callAt,
  );
}

/// A call that left something running past its output, as its ledger
/// links it (S360): each command its outputs named, and its own script,
/// run on as a cell. It stands, ended, until all of them ended.
final class _Call {
  /// The commands its outputs named, oldest first.
  final commands = <_Command>[];

  /// Whether its own script ran on as a cell past its output, and where
  /// the line that said that script ended starts, null while it runs.
  var ranOn = false;
  int? scriptEndedAt;
}

/// Whose output a script's is (S360): [command]'s own call's, whose
/// outputs may name the commands it left running, or, when it [polls],
/// a poll's of [command], whose outputs name that command alone.
typedef _Script = ({_Command command, bool polls});

/// The one record of what runs beside an agent's calls: the subagents at work
/// (S975), as its lines tell what came to each ([TranscriptEntry.subagent]),
/// and the commands left running past their calls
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
///
/// Codex's code mode runs each `exec` script as a cell (S360): one still
/// running past its yield says so in its call's output, and each `wait` on
/// it polls it, no call of its own, its output its exec call's, until one
/// says its script ended. A session any of a cell's outputs names is that
/// call's command, left running until its record lands. A record ends its
/// session for every call made before it: a call's output that names it
/// after, as a script's summary does, names a command that ended; only a
/// call made after it may name that session anew. A poll's script runs as
/// a cell as well: each `wait` on it polls the command it polls, and its
/// outputs name no command of their own. A cell itself is no command, and
/// never runs as one; but the call whose own script it runs stands, ended,
/// while it runs, as one that left a command running does, until a wait's
/// output says its script ended.
///
/// It's kept, where its lines reach and the bytes before, in one step
/// ([kept]), whoever fed it last, its reader or its tail, and a start
/// takes it back ([restore]) to read on from there (S354).
final class CommandLedger {
  /// Past the start of the last line it took: a line that starts before
  /// it was taken already.
  var readTo = 0;

  /// Where the lines it took reach in its transcript, and the bytes before
  /// (S354): its reader's place, which its tail moves as it feeds it
  /// ([readOn]).
  final place = ScanPlace();

  /// The calls whose output hasn't come, by id, the newest [_keptCalls],
  /// each with the command its output is of, whether it polls that command
  /// ([_Script]), and the cell it waits on, a `wait`'s, which ends with its
  /// output unless that says it runs on (S360).
  final _pending = <String, ({_Script script, String? cell})>{};
  static const _keptCalls = 64;

  /// The commands running, by the session their call's output named,
  /// oldest first.
  final _open = <String, _Command>{};

  /// Each call that left something running, by its id (S360); each
  /// command, by its record's id and each poll's.
  final _byCall = <String, _Call>{};
  final _byRecord = <String, _Command>{};
  final _byPoll = <String, _Command>{};

  /// The cells running past their yield, each by its id, with the script
  /// it runs, the newest [_keptCalls] (S360).
  final _cells = <String, _Script>{};

  /// The sessions whose record landed, each with where that record's line
  /// starts, the newest [_keptEnds]: a call made before it names a command
  /// that ended (S360).
  final _ended = <String, int>{};
  static const _keptEnds = 1024;

  /// The call whose own script each wait's output said ended, by that
  /// wait's call id, the newest [_keptEnds] (S360).
  final _scriptEnds = <String, String>{};

  /// Its agent's subagents at work, by their threads, oldest first (S975), and
  /// its calls that gave one a task, whose activity hasn't come, the newest
  /// [_keptCalls].
  final _subagents = <String, LeftRun>{};
  final _tasks = <String>{};

  /// Each subagent its agent started, from each start on, and how it ended
  /// (S976); its commands are this record's own ([ranAs]).
  RunLedger get ran => _ran;
  var _ran = RunLedger();

  /// When the newest turn its lines tell of was over (S975;
  /// TranscriptScan.overAt). It's a subagent's own rollout's, whose scan is
  /// never kept.
  DateTime? get overAt => _overAt;
  DateTime? _overAt;

  /// Takes [entry], the line that starts at offset [at], unless it took
  /// that line already.
  void take(TranscriptEntry entry, {required int at}) {
    if (at < readTo) return;
    readTo = at + 1;
    _takeSubagents(entry);
    if (entry case ItemEntry(endsCall: final output?)) {
      _outputOf(output, at: at);
    }
    switch (entry) {
      // A poll: a step that names the command it waits on, after which
      // that command's record stands for it. Its script may run on as a
      // cell, whose waits poll that command too (S360).
      case ItemEntry(:final item, pollsSession: final session?):
        final polled = _open[session];
        if (polled != null) {
          _byPoll[item.id] = polled;
          _pend(item.toolCallId ?? item.id, (command: polled, polls: true));
        }
        for (final command in _open.values) {
          command.passed = !identical(command, polled);
        }
        return;
      // A cell's poll, a `wait`: a step that names its script's command,
      // after which the record of each command that script left running,
      // or polls, stands for it; its output is that script's (S360).
      case ItemEntry(:final item, pollsCell: final cell?):
        final ran = _cells[cell];
        if (ran != null) {
          _byPoll[item.id] = ran.command;
          _pend(item.toolCallId ?? item.id, ran, cell: cell);
        }
        for (final command in _open.values) {
          command.passed = !_polls(ran, command);
        }
        return;
      // A command's record, which ends it, the call that left it running
      // or its poll standing for it until then; one that came before any
      // output named its session ends a command a call waited on. Either,
      // unless late, stands for its call: a step, below, as a script's
      // that names no command is once its own command's record lands
      // (chat.md, *One machine decides it*, 5).
      case ItemEntry(:final item, endsSession: final session?):
        _ended
          ..remove(session)
          ..[session] = at;
        if (_ended.length > _keptEnds) _ended.remove(_ended.keys.first);
        if (_open.remove(session) case final command?) {
          command
            ..record = item.id
            ..recordAt = at
            ..late = command.passed;
          _byRecord[item.id] = command;
        }
      // A call made, whose output may name a command it leaves running.
      case ItemEntry(:final item, transient: true) when RunningCalls.runs(item):
        final id = item.toolCallId ?? item.id;
        _pend(id, (
          command: _Command(
            call: id,
            command: item.noStep == true ? null : item.toolSummary,
            code: item.noStep == true ? null : item.toolSummaryCode,
            since: item.at,
            callAt: at,
          ),
          polls: false,
        ));
      case final CallEnded output:
        return _outputOf(output, at: at);
      default:
    }
    if (_steps(entry)) {
      for (final command in _open.values) {
        command.passed = true;
      }
    }
  }

  /// Takes what [entry] tells of its agent's subagents (S975), and of its own
  /// turn's end.
  void _takeSubagents(TranscriptEntry entry) {
    switch (entry) {
      case TurnFinished(:final DateTime? at) || TurnAborted(:final at):
        _overAt = at ?? _overAt;
      case ItemEntry(:final item) when item.toolAsCalled == 'followup_task':
        _tasks.add(item.toolCallId ?? item.id);
        if (_tasks.length > _keptCalls) _tasks.remove(_tasks.first);
      default:
    }
    final told = entry.subagent;
    if (told == null) return;
    final (:id, :step, :thread, :name, :model, :at) = told;
    final given = _tasks.remove(id);
    switch (step) {
      case SubagentStep.completed || SubagentStep.interrupted:
        final started = _subagents.remove(thread)?.since;
        // One at work since before S975 shows from here, its start not told.
        _ran.startedBefore(
          LeftRun(
            id: thread,
            kind: BackgroundRunKind.subagent,
            words: name,
            code: false,
            since: at,
            model: model,
          ),
        );
        if (step == SubagentStep.interrupted) _ran.wrote(id, thread);
        _ran.ended(
          thread,
          RunEnd(
            how: step == SubagentStep.completed
                ? RunEnding.done
                : RunEnding.stopped,
            at: at,
          ),
          took: started == null ? null : at.difference(started),
        );
      case SubagentStep.interacted when !given:
        // A message alone, which starts no turn of its.
        _ran.wrote(id, thread);
      case SubagentStep.started || SubagentStep.interacted:
        // One given a task as it works goes on in the run it's on, unless its
        // own rollout tells that one was over (SubagentRuns).
        if (_subagents[thread] case final run?) {
          _subagents[thread] = run.copyWith(askedAt: at);
          _ran.wrote(id, thread);
          break;
        }
        _ran.started(
          _subagents[thread] = LeftRun(
            id: thread,
            call: id,
            kind: BackgroundRunKind.subagent,
            words: name,
            code: false,
            since: at,
            model: model ?? _ran.latest(thread)?.run.model,
          ),
        );
    }
  }

  /// Takes [output], the output of a call that waits for it ([_pend]), whose
  /// line starts at [at]: what it left running, and what of an earlier one's
  /// it says ended.
  void _outputOf(CallEnded output, {required int at}) {
    final CallEnded(:callId, :session, :cell) = output;
    final pending = _pending.remove(callId);
    if (pending == null) return;
    final (:script, cell: waited) = pending;
    _ranAs(script, cell, waited: waited);
    final (:command, :polls) = script;
    // A poll's names the command it polls alone.
    if (polls) return;
    // Its call's own script runs on, or ended with this wait's output.
    if (waited == null && cell != null) {
      _callOf(command).ranOn = true;
    } else if (waited != null && cell == null) {
      _callOf(command).scriptEndedAt = at;
      _scriptEnds
        ..remove(callId)
        ..[callId] = command.call;
      if (_scriptEnds.length > _keptEnds) {
        _scriptEnds.remove(_scriptEnds.keys.first);
      }
    }
    if (session == null || _open.containsKey(session)) return;
    // Its record landed after the call: one it ran, that ended.
    if ((_ended[session] ?? -1) > command.callAt) return;
    final opened = command.session == null ? command : command.another();
    opened.session = session;
    _open[session] = opened;
    _callOf(opened).commands.add(opened);
  }

  /// The call that started [command], as it links it.
  _Call _callOf(_Command command) =>
      _byCall.putIfAbsent(command.call, _Call.new);

  /// Waits for call [id]'s output, [script]'s, a wait's on [cell],
  /// keeping the newest [_keptCalls].
  void _pend(String id, _Script script, {String? cell}) {
    _pending
      ..remove(id)
      ..[id] = (script: script, cell: cell);
    if (_pending.length > _keptCalls) _pending.remove(_pending.keys.first);
  }

  /// [script] runs on as [cell], as its output said; the cell its wait
  /// [waited] on, unless that one, ended (S360).
  void _ranAs(_Script script, String? cell, {String? waited}) {
    if (waited != null && waited != cell) {
      if (identical(_cells[waited]?.command, script.command)) {
        _cells.remove(waited);
      }
    }
    if (cell == null) return;
    _cells
      ..remove(cell)
      ..[cell] = script;
    if (_cells.length > _keptCalls) _cells.remove(_cells.keys.first);
  }

  /// Whether a wait on a cell that runs [script] polls [command]: the
  /// one a poll's script polls, or each its own call's script left
  /// running (S360).
  static bool _polls(_Script? script, _Command command) => switch (script) {
    (command: final polled, polls: true) => identical(polled, command),
    (command: final polled, polls: false) => polled.call == command.call,
    null => false,
  };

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
  /// ([ChatItem.waitsOn]), as the call that left it running names it and
  /// marks it, code or words ([ChatItem.waitsOnCode]; S426).
  ChatItem mark(ChatItem item) {
    if (_byRecord[item.id] case _Command(late: true)) {
      return item.copyWith(noStep: true);
    }
    if (_byPoll[item.id] case _Command(:final command?, :final code)) {
      return item.copyWith(waitsOn: command, waitsOnCode: code);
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

  /// Whether call [callId]'s output named a command it left running, or
  /// said its own script runs on as a cell (S360), as far as it read:
  /// whether either still runs, [leftRunning] says, whatever a reader read
  /// after the call.
  bool leftOne(String callId) => _byCall.containsKey(callId);

  /// Whether call [callId] left running a command whose record hasn't
  /// landed, any of those its outputs named, or its own script, run on as
  /// a cell, that hasn't ended (S360), as far as it read, or by the line
  /// that starts at offset [at] when given, as a tail reads on: its call
  /// stands, ended, until all of them ended.
  bool leftRunning(String callId, {int? at}) {
    final call = _byCall[callId];
    if (call == null) return false;
    bool runs(int? endedAt) => endedAt == null || (at != null && endedAt > at);
    return call.commands.any((command) => runs(command.recordAt)) ||
        (call.ranOn && runs(call.scriptEndedAt));
  }

  /// The id of the call whose place record [recordId] takes, once nothing
  /// it left running runs ([leftRunning]): the call that left its command
  /// running; null for any other.
  String? callOf(String recordId) => _byRecord[recordId]?.call;

  /// The id of the call whose own script, run on as a cell, the output of
  /// call [callId], a wait's, said ended: that call goes then, once
  /// nothing it left running runs ([leftRunning]); null for any other
  /// (S360).
  String? scriptEndOf(String callId) => _scriptEnds[callId];

  /// The command poll [pollId] waits on, and when its call was made; null
  /// for one whose command it doesn't know, or that names none.
  BackgroundCommand? polledBy(String pollId) => switch (_byPoll[pollId]) {
    _Command(:final command?, :final code, :final since) => (
      command: command,
      code: code,
      since: since,
    ),
    _ => null,
  };

  /// What poll [pollId] waits on goes by among what's left running
  /// ([LeftRun.id]); null for a command that never named its session, and for
  /// no poll.
  String? runPolledBy(String pollId) => _byPoll[pollId]?.session;

  /// The command that ran as [session] last ([LeftRun.id]), and where its
  /// record's line starts, once it landed (S976); null for one no call left
  /// running.
  ({LeftRun run, int? recordAt})? ranAs(String session) {
    final command =
        _open[session] ??
        _byRecord.values
            .where((command) => command.session == session)
            .lastOrNull;
    return command == null
        ? null
        : (run: _runOf(session, command), recordAt: command.recordAt);
  }

  static LeftRun _runOf(String session, _Command command) => LeftRun(
    id: session,
    call: command.call,
    kind: BackgroundRunKind.command,
    words: command.command,
    code: command.code,
    since: command.since,
  );

  /// The commands left running now, oldest first, each named by its call,
  /// and one a script built, as through a variable, by nothing until its
  /// record names it (chat.md, *One machine decides it*, 5): it counts all
  /// the same (shell.md, *Quiet marks, never calls*).
  List<BackgroundCommand> get running => [
    for (final run in runs)
      if (!run.isSubagent) run.command,
  ];

  /// Them, each by its session, then its subagents at work (S975).
  Iterable<LeftRun> get runs => [
    for (final MapEntry(key: session, value: command) in _open.entries)
      _runOf(session, command),
    ..._subagents.values,
  ];

  /// Its tail read its transcript on from the line at [from] to [to],
  /// taking each line ([take]), [before] the bytes before [to] as it read
  /// them (S354): its place moves there with what it took, as its reader's
  /// read moves it. A tail that read from past its place, which would
  /// leave lines between unread, moves it nowhere.
  void readOn({required int from, required int to, required Uint8List before}) {
    if (from > place.offset || to <= place.offset) return;
    place
      ..offset = to
      ..before = before;
    _tailMoves[this]?.call();
  }

  /// What hears its tail move it on ([readOn]), each ledger's: its reader,
  /// which keeps it as it moves, whoever moved it (S354). Held beside it,
  /// never in it: a copy of it goes to be read apart (readApart), and its
  /// reader can't go with it.
  static final _tailMoves = Expando<void Function()>('tail moves');

  /// Tells [moved] each time its tail moves it on ([readOn]); null tells
  /// none.
  set onTailMoved(void Function()? moved) => _tailMoves[this] = moved;

  /// [row], its transcript's scan kept where it stopped, with what it
  /// holds (S354): each command it links, once, which its links name by
  /// their place in [KeptScan.commands], and each of its links, in its
  /// order: the calls whose output hasn't come, the commands running, the
  /// calls that left something running, the polls, the cells running past
  /// their yield, the sessions whose record landed and the calls whose
  /// script a wait's output said ended. A command's record links it by the
  /// record's id it holds. After them, its subagents at work, and the tasks
  /// given one, which no link names (S975).
  KeptScan kept(KeptScan row) {
    final commands = <_Command, int>{};
    int placeOf(_Command command) =>
        commands.putIfAbsent(command, () => commands.length);
    ScannedScript scanned(_Script script, {String? cell}) => ScannedScript(
      command: placeOf(script.command),
      polls: script.polls,
      cell: cell,
    );
    final pending = {
      for (final MapEntry(:key, :value) in _pending.entries)
        key: scanned(value.script, cell: value.cell),
    };
    final open = {
      for (final MapEntry(:key, :value) in _open.entries) key: placeOf(value),
    };
    final calls = {
      for (final MapEntry(:key, :value) in _byCall.entries)
        key: ScannedCall(
          commands: [for (final command in value.commands) placeOf(command)],
          ranOn: value.ranOn,
          scriptEndedAt: value.scriptEndedAt,
        ),
    };
    final polls = {
      for (final MapEntry(:key, :value) in _byPoll.entries) key: placeOf(value),
    };
    final cells = {
      for (final MapEntry(:key, :value) in _cells.entries) key: scanned(value),
    };
    _byRecord.values.forEach(placeOf);
    return row.copyWith(
      commands: [
        for (final command in commands.keys)
          ScannedCommand(
            call: command.call,
            task: command.session,
            command: command.command,
            code: command.code,
            since: command.since,
            callAt: command.callAt,
            record: command.record,
            recordAt: command.recordAt,
            passed: command.passed,
            late: command.late,
          ),
        for (final MapEntry(key: thread, value: run) in _subagents.entries)
          ScannedCommand(
            call: run.call ?? thread,
            callAt: 0,
            task: thread,
            command: run.words,
            code: run.code,
            since: run.since,
            askedAt: run.askedAt,
            subagent: true,
            model: run.model,
          ),
        for (final call in _tasks)
          ScannedCommand(
            call: call,
            callAt: 0,
            since: row.at,
            subagent: true,
          ),
      ],
      pending: pending,
      open: open,
      calls: calls,
      polls: polls,
      cells: cells,
      ended: {..._ended},
      scriptEnds: {..._scriptEnds},
      ran: _ran.keptWith(row),
    );
  }

  /// Whether [row], kept where its reading stopped ([kept]), keeps the mark
  /// of each command it holds running (S426; [_Command.code]): those its
  /// sessions run, those whose call's output hasn't come, and the scripts
  /// running on as cells. One kept before the mark reads its transcript
  /// whole (TranscriptScan.marksKept).
  static bool marksKept(KeptScan row) {
    bool unmarked(int place) => switch (row.commands.elementAtOrNull(place)) {
      ScannedCommand(command: _?, code: null) => true,
      _ => false,
    };
    return ![
      ...?row.open?.values,
      for (final script in [...?row.pending?.values, ...?row.cells?.values])
        script.command,
    ].any(unmarked);
  }

  /// Takes what [row], kept where its reading stopped ([kept]), holds, its
  /// lines read up to there (S354): each command once, linked as it was.
  void restore(KeptScan row) {
    readTo = row.readTo;
    _subagents.clear();
    _tasks.clear();
    for (final scanned in row.commands) {
      if (scanned.subagent != true) continue;
      if (scanned.task case final thread?) {
        _subagents[thread] = LeftRun(
          id: thread,
          call: scanned.call,
          kind: BackgroundRunKind.subagent,
          words: scanned.command,
          code: scanned.code,
          since: scanned.since,
          askedAt: scanned.askedAt,
          model: scanned.model,
        );
      } else if (scanned.call case final call?) {
        _tasks.add(call);
      }
    }
    _ran = RunLedger.keptIn(row, running: _subagents.values);
    final commands = [
      for (final scanned in row.commands.where((it) => it.subagent != true))
        _Command(
            call: scanned.call!,
            command: scanned.command,
            code: scanned.code,
            since: scanned.since,
            callAt: scanned.callAt!,
          )
          ..session = scanned.task
          ..record = scanned.record
          ..recordAt = scanned.recordAt
          ..passed = scanned.passed ?? false
          ..late = scanned.late ?? false,
    ];
    _Script script(ScannedScript scanned) =>
        (command: commands[scanned.command], polls: scanned.polls);
    _pending
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in (row.pending ?? {}).entries)
          key: (script: script(value), cell: value.cell),
      });
    _open
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in (row.open ?? {}).entries)
          key: commands[value],
      });
    _byCall
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in (row.calls ?? {}).entries)
          key: _Call()
            ..commands.addAll([for (final at in value.commands) commands[at]])
            ..ranOn = value.ranOn
            ..scriptEndedAt = value.scriptEndedAt,
      });
    _byRecord
      ..clear()
      ..addAll({
        for (final command in commands) ?command.record: command,
      });
    _byPoll
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in (row.polls ?? {}).entries)
          key: commands[value],
      });
    _cells
      ..clear()
      ..addAll({
        for (final MapEntry(:key, :value) in (row.cells ?? {}).entries)
          key: script(value),
      });
    _ended
      ..clear()
      ..addAll(row.ended ?? {});
    _scriptEnds
      ..clear()
      ..addAll(row.scriptEnds ?? {});
  }

  /// Takes what [read], a copy of it that read on apart, holds: the same
  /// record, read further (BackgroundReader).
  void adopt(CommandLedger read) {
    readTo = read.readTo;
    place
      ..offset = read.place.offset
      ..before = read.place.before;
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
    _cells
      ..clear()
      ..addAll(read._cells);
    _ended
      ..clear()
      ..addAll(read._ended);
    _scriptEnds
      ..clear()
      ..addAll(read._scriptEnds);
    _subagents
      ..clear()
      ..addAll(read._subagents);
    _tasks
      ..clear()
      ..addAll(read._tasks);
    _overAt = read._overAt;
    _ran = read._ran;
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

  /// What names the line now, since when its agent is on it (S699;
  /// [ChatStep.since]); null outside a turn.
  ChatStep? get step => _step?.copyWith(since: _at?.toUtc());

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
        a.since == b.since &&
        x?.id == y?.id &&
        x?.running == y?.running &&
        x?.noStep == y?.noStep &&
        x?.waitsOn == y?.waitsOn &&
        x?.toolSummary == y?.toolSummary;
  }
}
