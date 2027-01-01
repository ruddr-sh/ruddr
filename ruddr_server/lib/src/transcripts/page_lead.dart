import '../generated/protocol.dart';

/// Reads what the app's thread holds as it reaches a page's first item
/// (S74; thread.dart, entriesOf) from the chat's items before the page,
/// taken newest first: whether the turn is yours ([TurnReader]), whether
/// the agent's latest step was its words, so that a user line starts a
/// turn, and which of the calls the page's notices name, made before the
/// page, were made in turns of yours.
final class LeadReader {
  /// A reader for [page]'s items, in a chat made at [createdAt]. Given
  /// whether the turn is [yours], it reads the rest alone.
  LeadReader(List<ChatItem> page, {this.createdAt, bool? yours})
    : _turn = TurnReader(createdAt: createdAt),
      _named = _namedBefore(page) {
    _yours = yours;
    _sought.addAll(_named);
  }

  /// When the chat was made: a turn that starts before it is yours.
  final DateTime? createdAt;

  final TurnReader _turn;
  bool? _yours;
  bool? _turnEnded;

  /// Whether this reader told [_yours] itself, rather than being given it.
  var _toldYours = false;

  /// The calls the page's notices name that it doesn't hold, in the order
  /// the notices name them.
  final List<String> _named;

  /// Of those, the ones the items taken haven't reached.
  final _sought = <String>{};

  /// Of those reached, the turns they were made in, read from the items
  /// before each, until each tells.
  final _calls = <String, TurnReader>{};

  /// Of those told, the ones made in turns of yours.
  final _yourCalls = <String>{};

  /// The turn the lead is in, the one the page's first item comes in, once
  /// this reader told whose it is: whose, and the item that started it,
  /// null for the turn before the chat's first, which nothing started. Null
  /// while untold, and when it was given.
  ({bool yours, ChatItem? start})? get turn =>
      _toldYours ? (yours: _yours!, start: _turn.start) : null;

  /// Takes [item], older than every item taken so far. Returns the lead
  /// once the items taken tell it, else null.
  ChatPageLead? take(ChatItem item) {
    _turnEnded ??= switch (_stepOf(item)) {
      _Step.words => true,
      _Step.yours || _Step.ruddrs || _Step.mayStart || _Step.goesOn => false,
      _Step.none => null,
    };
    if (_yours == null) {
      if (_turn.take(item) case final yours?) {
        _yours = yours;
        _toldYours = true;
      }
    }
    for (final call in [..._calls.keys]) {
      if (_calls[call]!.take(item) case final yours?) {
        _calls.remove(call);
        if (yours) _yourCalls.add(call);
      }
    }
    if (item.kind == ChatItemKind.toolCall && _sought.remove(item.toolCallId)) {
      _calls[item.toolCallId!] = TurnReader(createdAt: createdAt);
    }
    return _lead;
  }

  /// The lead once the chat's start comes after the items taken: nothing
  /// before it, so a user line starts a turn, and a call not reached was
  /// never made.
  ChatPageLead atStart() {
    _turnEnded ??= true;
    if (_yours == null) {
      _yours = _turn.atStart();
      _toldYours = true;
    }
    for (final MapEntry(key: call, value: turn) in _calls.entries) {
      if (turn.atStart()) _yourCalls.add(call);
    }
    _calls.clear();
    _sought.clear();
    return _lead!;
  }

  ChatPageLead? get _lead {
    final (yours, turnEnded) = (_yours, _turnEnded);
    if (yours == null || turnEnded == null) return null;
    if (_sought.isNotEmpty || _calls.isNotEmpty) return null;
    return ChatPageLead(
      yours: yours,
      turnEnded: turnEnded,
      yourCalls: [
        for (final call in _named)
          if (_yourCalls.contains(call)) call,
      ],
    );
  }

  /// The calls [page]'s notices name that it doesn't hold, once each, in
  /// the order they name them: those a page's lead tells whether each was
  /// made in a turn of yours.
  static List<String> namedBefore(List<ChatItem> page) => _namedBefore(page);

  static List<String> _namedBefore(List<ChatItem> page) {
    final held = {
      for (final item in page)
        if (item.kind == ChatItemKind.toolCall) ?item.toolCallId,
    };
    return {
      for (final item in page)
        if (_stepOf(item) == _Step.mayStart && item.kind == ChatItemKind.notice)
          if (item.toolCallId case final call? when !held.contains(call)) call,
    }.toList();
  }
}

/// Reads whose turn an item is in from it and the items before it, taken
/// newest first, as the app reads turns (S74; thread.dart, entriesOf).
///
/// Your message starts a turn of yours (quiet.md: a turn is whoever wrote
/// its first user line), and so does an ask you sent as its box came (S900), or
/// a run of a routine you asked for (S682; routines.md, *A run*). Ruddr's
/// resume starts none: it goes on with the turn it cut short, whoever started
/// it (team/p29 A). Another agent's mail, a notice of the transcript's, what went
/// in with no line of its own ([ChatItemKind.quietStart]; S966), or your note or
/// answer on a decision or your note or write on a page starts one when the
/// agent's words, or its lone `·` (S966), come right before it, past what changes
/// nothing: one you didn't start, unless it came before the chat was made
/// ([createdAt]), which makes it yours, or it is a finished job's notice whose
/// call, the one that left the job running, was made in a turn of yours. Before
/// the chat's first turn, the turn is yours.
final class TurnReader {
  TurnReader({this.createdAt});

  /// When the chat was made: a turn that starts before it is yours.
  final DateTime? createdAt;

  /// The newest item taken that starts a turn if the agent's words come
  /// next, before anything that keeps a turn going.
  ChatItem? _start;

  /// The call a job's notice that starts the turn names, while the items
  /// taken haven't reached it: the turn it was made in is the notice's.
  String? _call;

  /// The item that starts the turn, once the items taken tell it: null for
  /// the turn before the chat's first, which nothing starts.
  ChatItem? get start => _turnStart;
  ChatItem? _turnStart;

  /// Takes [item], older than every item taken so far. Returns whether the
  /// turn is yours once the items taken tell it, else null.
  bool? take(ChatItem item) {
    if (_call case final call?) {
      if (item.kind == ChatItemKind.toolCall && item.toolCallId == call) {
        _call = null;
      }
      return null;
    }
    switch (_stepOf(item)) {
      case _Step.yours:
        _turnStart ??= item;
        return true;
      case _Step.words:
        if (_start case final start?) return _ownerOf(start);
      case _Step.mayStart:
        _start = item;
      // Ruddr's resume goes on with the turn it cut short, as a call does.
      case _Step.goesOn || _Step.ruddrs:
        _start = null;
      case _Step.none:
    }
    return null;
  }

  /// Whether the turn is yours, once the chat's start comes after the items
  /// taken: one that starts there starts with no words before it.
  bool atStart() {
    if (_call != null) return false;
    if (_start case final start?) return _ownerOf(start) ?? false;
    return true;
  }

  /// Whether the turn [start] starts is yours, or null while the call its
  /// notice names is sought, whose turn tells.
  bool? _ownerOf(ChatItem start) {
    _turnStart ??= start;
    _start = null;
    if (createdAt case final made? when start.at.isBefore(made)) return true;
    if (start.kind == ChatItemKind.notice) {
      if (start.toolCallId case final call?) {
        _call = call;
        return null;
      }
    }
    return false;
  }
}

/// What an item does to the turns, read forward.
enum _Step {
  /// Starts a turn of yours.
  yours,

  /// Ruddr's resume, by its label ([ChatItem.ruddrResume]): the first line
  /// of a run of its own, the work it goes on with, in the turn it cut
  /// short, whoever's it was (team/p29 A). It keeps that turn going, as
  /// [goesOn] does.
  ruddrs,

  /// Starts a turn when the agent's words come right before it, and keeps
  /// the turn going otherwise.
  mayStart,

  /// The agent's words, or its lone `·` (S966): what comes next may start a
  /// turn.
  words,

  /// Keeps the turn going: what comes next starts none.
  goesOn,

  /// Changes nothing.
  none,
}

/// What [item] does to the turns, as the app draws it (wire.dart, itemOf):
/// one it doesn't draw changes nothing.
_Step _stepOf(ChatItem item) => switch (item.kind) {
  ChatItemKind.userText => item.queued ? _Step.none : _Step.yours,
  // A run of a routine, which you asked for: what its agent says then is
  // its reply (S682; routines.md, *A run*).
  ChatItemKind.routineRun => item.routine == null ? _Step.none : _Step.yours,
  // So is what it says to an ask you sent as its box came (S900).
  ChatItemKind.yourAsk => _Step.yours,
  ChatItemKind.assistantText || ChatItemKind.quietEnd => _Step.words,
  ChatItemKind.fromAgent || ChatItemKind.quietStart => _Step.mayStart,
  // Only the live tail brings an item whose id starts with `live:`.
  ChatItemKind.notice =>
    item.id.startsWith('live:')
        ? _Step.none
        : item.ruddrResume == true
        ? _Step.ruddrs
        : _Step.mayStart,
  ChatItemKind.decisionLine => switch ((item.decisionId, item.entry?.kind)) {
    (_?, DecisionEntryKind.note || DecisionEntryKind.answer) => _Step.mayStart,
    _ => _Step.none,
  },
  ChatItemKind.pageLine => switch ((item.pageId, item.pageEntry?.kind)) {
    (_?, PageEntryKind.note || PageEntryKind.write) => _Step.mayStart,
    _ => _Step.none,
  },
  ChatItemKind.toolCall ||
  ChatItemKind.artifact ||
  ChatItemKind.startedAgent ||
  ChatItemKind.toAgent ||
  ChatItemKind.madeWorktree ||
  ChatItemKind.freshAgent ||
  // A progress note is a step of the turn, as a call is (L220).
  ChatItemKind.progressNote => _Step.goesOn,
  ChatItemKind.stateUpdated || ChatItemKind.stateDropped =>
    item.stateBlock == null ? _Step.none : _Step.goesOn,
  ChatItemKind.thinking ||
  ChatItemKind.toolResult ||
  ChatItemKind.tooLarge ||
  ChatItemKind.compaction ||
  ChatItemKind.paused ||
  ChatItemKind.resumed ||
  ChatItemKind.startedFresh ||
  // A move to another agent parts the turns as a Start fresh does (S650).
  ChatItemKind.switchedAgent ||
  ChatItemKind.decisionCard ||
  ChatItemKind.approval ||
  ChatItemKind.pageCard ||
  ChatItemKind.issueCard ||
  ChatItemKind.runsOn ||
  ChatItemKind.limitReached ||
  ChatItemKind.switchedSubscription ||
  ChatItemKind.subscriptionChoice ||
  ChatItemKind.limitWait ||
  // A lost connection's line stands where its turn stopped, as a limit's
  // does: the turn goes on under it (S244).
  ChatItemKind.lostConnection ||
  // So does a stop's, once it's over (S747).
  ChatItemKind.stopped ||
  ChatItemKind.runsOn ||
  ChatItemKind.newVersion ||
  ChatItemKind.threadLine ||
  // Your housekeeping's lines are the server's records of what it changed
  // (S358), as a switch's are: the agent's call is the step.
  ChatItemKind.renamedChat ||
  ChatItemKind.archivedChat ||
  ChatItemKind.deletedChat ||
  ChatItemKind.madeProject ||
  ChatItemKind.renamedProject ||
  ChatItemKind.recolouredProject ||
  ChatItemKind.archivedProject ||
  ChatItemKind.reopenedProject ||
  ChatItemKind.deletedProject ||
  ChatItemKind.wroteNote ||
  // A routine set, changed, turned off or on, or deleted is the server's
  // record too (S682), and so is when your PC's disk took no writes (S749).
  ChatItemKind.routine ||
  ChatItemKind.diskOutage ||
  // A run's rest never comes on a page, which a lead is read from.
  ChatItemKind.runRest ||
  ChatItemKind.unknown => _Step.none,
};

/// A day's first item the thread draws ([ThreadFold]): the day, by the
/// server's local clock, as `2026-11-16`, the item's id, and its time.
typedef FoldDay = ({String day, String itemId, DateTime at});

/// What the app's thread draws of a chat's items, taken oldest first from
/// the chat's start, counted as its `entriesOf` folds them (S119; thread.dart,
/// entriesOf; wire.dart, itemOf), for the chat's map: your messages, and the
/// agent's in turns of yours, or that end one your note began (S941;
/// [ChatItem.toYou]), each a bubble, the blocks of one message one;
/// the information lines between them folded into runs, the agent's other words
/// in a turn you didn't start among them, and a compaction, a step of its run
/// (S1032; chat.md, *A compaction is a step of its run*); and pauses, picks,
/// Allow?s and the cards of decisions, pages and threads each a line of its
/// own. Whose turn it is goes as [TurnReader]'s steps read it, forward. A
/// thread's own items are its thread's, as the chat leaves them out (S94).
///
/// It counts what starts in each stretch it [cut]s, and the first item it
/// draws of each day, by the server's local clock. Its state carries from
/// one stretch to the next, and is plain data ([toJson]), kept with the
/// map.
final class ThreadFold {
  ThreadFold({this.createdAt});

  /// Which rules of whose turn it is it folds by, which what was folded by
  /// others can't go on from: 2 since Ruddr's resume goes on with the turn
  /// it cut short (team/p29 A), where the turn was Ruddr's before (A165).
  ///
  /// Another number has every chat's map folded anew, from all its transcripts,
  /// 41 GB of them on one PC, and again by the version before where someone goes
  /// back to it. So a change that what was folded before can stand beside keeps
  /// it, as S941's, since which the words that end a turn your note began are a
  /// bubble: those folded before it stay in their runs (S992). So does S966's,
  /// since which an agent's lone `·` ends its turn, and what went in with no line
  /// of its own starts one: what was folded before stands as it was read then. So
  /// does S1032's, since which a compaction is a step of its run: one folded
  /// before it counts as the line alone it was then.
  static const rules = 2;

  /// A fold that begins where [lead] says the turns stand, as entriesOf
  /// begins a page's items (A170), the chat's first page's too, which may
  /// leave out what came before its first item drawn (S966); with no lead, at
  /// the chat's start when [fromStart], else in a turn of yours that goes on, as
  /// entriesOf draws what no page says. The turn it begins in was started by the item
  /// [turnStart] names, when given ([ThreadFold.turnStart]).
  factory ThreadFold.at(
    ChatPageLead? lead, {
    bool fromStart = false,
    DateTime? createdAt,
    String? turnStart,
  }) {
    final fold = ThreadFold(createdAt: createdAt);
    if (lead == null && fromStart) return fold;
    fold
      .._yours = lead?.yours ?? true
      .._turnEnded = lead?.turnEnded ?? false
      .._turnStart = turnStart;
    lead?.yourCalls.forEach(fold._called);
    return fold;
  }

  /// [json]'s fold, as [toJson] wrote it; null for what it didn't.
  static ThreadFold? fromJson(Object? json, {DateTime? createdAt}) {
    if (json case {
      'yours': final bool yours,
      'turnEnded': final bool turnEnded,
      'inRun': final bool inRun,
      'joins': final String? joins,
      'lastDay': final String? lastDay,
      'yourCalls': final List<Object?> calls,
    }) {
      return ThreadFold(createdAt: createdAt)
        .._yours = yours
        .._turnEnded = turnEnded
        .._inRun = inRun
        // One kept before S1032 has none: a compaction ended its run.
        .._ofCompactions = json['ofCompactions'] == true
        .._joins = joins
        .._lastDay = lastDay
        .._yourCalls.addAll(calls.whereType<String>())
        // One kept before it named its turn's start (A171) names none.
        .._turnStart = switch (json['turnStart']) {
          final String start => start,
          _ => null,
        };
    }
    return null;
  }

  /// When the chat was made: a turn that starts before it is yours.
  final DateTime? createdAt;

  /// Whether the turn is yours: before the chat's first, it is.
  var _yours = true;

  /// Whether a line that may start a turn starts one: the agent's latest
  /// step was its words, or nothing came before it.
  var _turnEnded = true;

  /// The id of the item that started the turn, as [TurnReader.start]
  /// names it (A171): null for the turn before the chat's first, which
  /// nothing started.
  String? _turnStart;

  /// Whether the last piece drawn is a run, which the next line joins; and
  /// whether that run is compactions alone, at rest so far.
  var _inRun = false;
  var _ofCompactions = false;

  /// The message id of the agent's message the last bubble ends with,
  /// whose next block joins it; null when the last piece is no such one.
  String? _joins;

  /// The newest day drawn, as [MapDay.day] names it.
  String? _lastDay;

  /// The calls made in turns of yours, whose finished jobs' notices start
  /// turns of yours: the newest [_callsKept], which outlast any job.
  final _yourCalls = <String>{};

  static const _callsKept = 1000;

  var _messages = 0;
  var _runs = 0;
  var _lines = 0;
  final _days = <FoldDay>[];

  /// A copy, to fold on with and leave this one as it is.
  ThreadFold copy() => ThreadFold.fromJson(toJson(), createdAt: createdAt)!
    .._messages = _messages
    .._runs = _runs
    .._lines = _lines
    .._days.addAll(_days);

  /// Its state, as [fromJson] reads it.
  Map<String, Object?> toJson() => {
    'yours': _yours,
    'turnEnded': _turnEnded,
    'inRun': _inRun,
    if (_inRun && _ofCompactions) 'ofCompactions': true,
    'joins': _joins,
    'lastDay': _lastDay,
    'yourCalls': [..._yourCalls],
    'turnStart': _turnStart,
  };

  /// Takes [items], in their order, as [take] takes each.
  void takeAll(Iterable<ChatItem> items) => items.forEach(take);

  /// Whether the turn is yours, as the items taken leave it.
  bool get yours => _yours;

  /// Whether the last piece drawn is a run, which the next line joins.
  bool get inRun => _inRun;

  /// Whether the call [call] was made in a turn of yours, among the newest
  /// the items taken made.
  bool madeInYours(String call) => _yourCalls.contains(call);

  /// Whether a user line now starts a turn, as the items taken leave it.
  bool get turnEnded => _turnEnded;

  /// The id of the item that started the turn the items taken leave, as a
  /// page's cursor carries it (A171; SPEC §9.2): null for the turn before
  /// the chat's first, which nothing started.
  String? get turnStart => _turnStart;

  /// Takes [item], newer than every item taken so far, and says what the
  /// thread draws of it: a run's rest ([ChatItemKind.runRest], A170) joins
  /// its run as its lines would, the turns standing after it as its lead
  /// Takes [item], newer than every item taken so far.
  FoldStep take(ChatItem item) {
    if (item.threadId != null && item.kind != ChatItemKind.threadLine) {
      return FoldStep.none;
    }
    // An ask you sent as its box came draws nothing, and parts the turns as a
    // message of yours does (S900): what comes next is none of the run before.
    if (item.kind == ChatItemKind.yourAsk) {
      _inRun = false;
      _joins = null;
      _yours = true;
      _turnEnded = false;
      _turnStart = item.id;
      return FoldStep.none;
    }
    // Its agent's lone `·` draws nothing, and the run goes on under it, but its
    // turn is over: what comes next may start another, as what went in with no
    // line of its own does, which draws nothing either (S966).
    if (item.kind == ChatItemKind.quietEnd) {
      _turnEnded = true;
      return FoldStep.none;
    }
    if (item.kind == ChatItemKind.quietStart) {
      _mayStart(item);
      return FoldStep.none;
    }
    final drawn = _drawnOf(item);
    if (drawn == _Drawn.none) return FoldStep.none;
    var step = FoldStep.none;
    switch (drawn) {
      case _Drawn.yours:
        _messages++;
        _inRun = false;
        _joins = null;
        _yours = true;
        _turnEnded = false;
        _turnStart = item.id;
        step = FoldStep.bubble;
      case _Drawn.words:
        if (!_yours && item.toYou != true) {
          step = _line(item);
        } else if (item.messageId == null || item.messageId != _joins) {
          _messages++;
          _inRun = false;
          _joins = item.messageId;
          step = FoldStep.bubble;
        } else {
          step = FoldStep.joinsBubble;
        }
        _turnEnded = true;
      case _Drawn.alone:
        _lines++;
        _inRun = false;
        _joins = null;
        if (_stepOf(item) == _Step.yours) {
          _yours = true;
          _turnEnded = false;
          _turnStart = item.id;
        }
        step = FoldStep.alone;
      case _Drawn.line when item.kind == ChatItemKind.runRest:
        step = _line(item);
        if (item.lead case final lead?) {
          _yours = lead.yours;
          _turnEnded = lead.turnEnded;
          lead.yourCalls.forEach(_called);
        }
      case _Drawn.line:
        switch (_stepOf(item)) {
          case _Step.mayStart:
            _mayStart(item);
          case _Step.goesOn:
            _turnEnded = false;
            if (item.kind == ChatItemKind.toolCall && _yours) {
              if (item.toolCallId case final call?) _called(call);
            }
          // Ruddr's resume starts a run of its own, in the turn it cut
          // short, whoever's it was and whatever started it (team/p29 A),
          // as the app folds it (thread.dart, entriesOf); it joins one of
          // compactions alone, as the one that resumes its agent, which is no
          // work it cut short (A797).
          case _Step.ruddrs:
            _turnEnded = false;
            if (!_ofCompactions) _inRun = false;
            _joins = null;
          case _Step.yours || _Step.words || _Step.none:
        }
        step = _line(item);
      case _Drawn.none:
    }
    final day = _dayOf(item.at);
    if (_lastDay == null || day.compareTo(_lastDay!) > 0) {
      _lastDay = day;
      _days.add((day: day, itemId: item.id, at: item.at));
    }
    return step;
  }

  /// Takes that [item] starts a turn, where the one before is over.
  void _mayStart(ChatItem item) {
    if (_turnEnded) {
      _yours =
          (createdAt != null && item.at.isBefore(createdAt!)) ||
          (item.kind == ChatItemKind.notice &&
              _yourCalls.contains(item.toolCallId));
      _turnStart = item.id;
    }
    _turnEnded = false;
  }

  /// What started since the last cut: its bubbles, runs and lines alone,
  /// and its days' first items. The state carries on.
  ({int messages, int runs, int lines, List<FoldDay> days}) cut() {
    final counts = (
      messages: _messages,
      runs: _runs,
      lines: _lines,
      days: [..._days],
    );
    _messages = 0;
    _runs = 0;
    _lines = 0;
    _days.clear();
    return counts;
  }

  /// [item], a line of a run: one that starts a run, or joins the one before.
  FoldStep _line(ChatItem item) {
    final starts = !_inRun;
    if (starts) _runs++;
    _inRun = true;
    _ofCompactions =
        item.kind == ChatItemKind.compaction && (starts || _ofCompactions);
    _joins = null;
    return starts ? FoldStep.run : FoldStep.joinsRun;
  }

  void _called(String call) {
    _yourCalls
      ..remove(call)
      ..add(call);
    if (_yourCalls.length > _callsKept) _yourCalls.remove(_yourCalls.first);
  }

  /// [at]'s day by the server's local clock, as `2026-11-16`.
  static String _dayOf(DateTime at) {
    final local = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)}';
  }
}

/// How the app's thread draws an item (wire.dart, itemOf; thread.dart,
/// entriesOf).
enum _Drawn {
  /// Your message, a bubble of its own.
  yours,

  /// The agent's words: a bubble in a turn of yours, or where they're a message
  /// to you ([ChatItem.toYou]; S941), else a run's line.
  words,

  /// A line of a run.
  line,

  /// A line that stands alone.
  alone,

  /// Nothing: a call's result, a thinking, a key you pressed, your queued
  /// message, an ask you sent as its box came, the agent's lone `·`, what went in
  /// with no line of its own, or what the app doesn't know.
  none,
}

_Drawn _drawnOf(ChatItem item) => switch (item.kind) {
  ChatItemKind.userText => item.queued ? _Drawn.none : _Drawn.yours,
  ChatItemKind.assistantText => _Drawn.words,
  ChatItemKind.notice when item.id.startsWith('live:key:') => _Drawn.none,
  ChatItemKind.notice ||
  ChatItemKind.tooLarge ||
  ChatItemKind.fromAgent ||
  ChatItemKind.toolCall ||
  ChatItemKind.artifact ||
  ChatItemKind.startedAgent ||
  ChatItemKind.toAgent ||
  ChatItemKind.madeWorktree ||
  ChatItemKind.freshAgent ||
  ChatItemKind.renamedChat ||
  ChatItemKind.archivedChat ||
  ChatItemKind.deletedChat ||
  ChatItemKind.madeProject ||
  ChatItemKind.renamedProject ||
  ChatItemKind.recolouredProject ||
  ChatItemKind.archivedProject ||
  ChatItemKind.reopenedProject ||
  ChatItemKind.deletedProject ||
  ChatItemKind.wroteNote ||
  ChatItemKind.progressNote ||
  ChatItemKind.compaction => _Drawn.line,
  ChatItemKind.stateUpdated || ChatItemKind.stateDropped =>
    item.stateBlock == null ? _Drawn.none : _Drawn.line,
  ChatItemKind.decisionLine => switch ((item.decisionId, item.entry?.kind)) {
    (
      _?,
      DecisionEntryKind.note ||
          DecisionEntryKind.answer ||
          DecisionEntryKind.patch,
    ) =>
      _Drawn.line,
    _ => _Drawn.none,
  },
  ChatItemKind.pageLine => switch ((item.pageId, item.pageEntry?.kind)) {
    (
      _?,
      PageEntryKind.note ||
          PageEntryKind.write ||
          PageEntryKind.version ||
          PageEntryKind.drop ||
          PageEntryKind.back ||
          PageEntryKind.move ||
          // A review branch's commit, its line in the chat's run (SPEC §26;
          // wire.dart, itemOf).
          PageEntryKind.commit ||
          // A review's close (S291), Ruddr's line in the run as its drop's.
          PageEntryKind.close,
    ) =>
      _Drawn.line,
    _ => _Drawn.none,
  },
  ChatItemKind.paused ||
  ChatItemKind.resumed ||
  ChatItemKind.startedFresh ||
  ChatItemKind.switchedAgent => _Drawn.alone,
  ChatItemKind.runsOn => item.runsOn == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.limitReached ||
  ChatItemKind.switchedSubscription ||
  ChatItemKind.subscriptionChoice ||
  ChatItemKind.limitWait =>
    item.subscriptionLine == null ? _Drawn.none : _Drawn.alone,
  // A move's line (S147), as the app draws it where a pick's goes.
  ChatItemKind.lostConnection =>
    item.lostConnection == null ? _Drawn.none : _Drawn.alone,
  // A routine's line, and a run's, which opens its turn (S682).
  ChatItemKind.routine ||
  ChatItemKind.routineRun => item.routine == null ? _Drawn.none : _Drawn.alone,
  // A move's line (S147), as the app draws it where a pick's goes.
  ChatItemKind.newVersion => item.text == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.decisionCard =>
    item.decisionId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.pageCard => item.pageId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.issueCard => item.issue == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.approval => item.approval == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.stopped => item.stop == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.threadLine => item.threadId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.diskOutage => item.disk == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.runRest => _Drawn.line,
  ChatItemKind.yourAsk ||
  ChatItemKind.quietEnd ||
  ChatItemKind.quietStart ||
  ChatItemKind.thinking ||
  ChatItemKind.toolResult ||
  ChatItemKind.unknown => _Drawn.none,
};

/// What the thread draws of an item, as [ThreadFold.take] tells it (A170):
/// nothing, a bubble it starts or joins, a run's line that starts a run or
/// joins the one before, or a line that stands alone.
enum FoldStep { none, bubble, joinsBubble, run, joinsRun, alone }

/// What [item], which the thread draws as [step], is to the pieces a chat's
/// history is read back by, each of a run's lines in one run's places (S238): a
/// compaction bounds those, so it's a piece of its own there, and the line after
/// one, [afterAlone], begins another, though the thread draws them all as one run
/// (S1032). [step] itself for any other.
FoldStep pieceStepOf(
  FoldStep step,
  ChatItem item, {
  required bool afterAlone,
}) => switch (step) {
  FoldStep.run ||
  FoldStep.joinsRun when item.kind == ChatItemKind.compaction => FoldStep.alone,
  FoldStep.joinsRun when afterAlone => FoldStep.run,
  _ => step,
};

// A run's stamps (S238): each place in a run carries the run, by its first
// line's id, and its place in it, the same live and on every page. They are
// counted from the agent's transcript alone, in its order: what the
// vendors' adapters make of it, through a chat's tail and its pager. What
// Ruddr adds to a chat, its records' lines and their live copies, is no
// place and bounds no run, whenever it comes, moves or goes. No turn
// counts: your message, an ask you sent as its box came, Ruddr's resume prompt
// and the transcript's compaction bound a run, and every other line the thread
// draws is a place, the agent's words as a run's line or as a bubble. The
// thread's drawing ([ThreadFold]) stays its own: a card splits what it draws,
// and two runs it draws apart that way are one run's places; a compaction splits
// none, and one run it draws across it is two runs' places ([pieceStepOf]).

/// The run open at a place in a chat's history (S238; [RunStamper]): its
/// first line's id, and how many places it reached there, the place its
/// next line takes; no id and none reached where no run is open, after a
/// run's bound or at the chat's start ([noRun]).
typedef OpenRun = ({String? id, int at});

/// No run open: after a run's bound, or at the chat's start.
const OpenRun noRun = (id: null, at: 0);

/// [lead]'s run, as it names the run open where its page begins; null for
/// one that leaves it untold, and for none.
OpenRun? runOfLead(ChatPageLead? lead) => switch (lead?.runAt) {
  final int at => (id: lead!.runId, at: at),
  null => null,
};

/// [lead] naming [run] as the run open where its page begins, untold for
/// null (S238).
ChatPageLead withRun(ChatPageLead lead, OpenRun? run) =>
    lead.copyWith(runId: run?.id, runAt: run?.at);

/// How many places of its run [item] takes (S238): a rest as many as the
/// lines it stands for, any other one.
int placesOf(ChatItem item) =>
    item.kind == ChatItemKind.runRest ? item.wholeLength ?? 0 : 1;

/// What a rest's id starts with, before its first line's id.
const restPrefix = 'rest:';

/// The id of the first line [rest], a run's rest, stands for.
String restFirstId(ChatItem rest) => rest.id.substring(restPrefix.length);

/// What an item of the transcript is to a run's stamps.
enum _RunPart {
  /// Nothing: what the thread draws nothing of, and a thread's own.
  none,

  /// A place in the run open, or the first of a new one.
  place,

  /// The run's end: your message or your ask, and the transcript's
  /// compaction.
  bound,

  /// The run's end and the first place of a new one: Ruddr's resume.
  starts,
}

/// Whether [item] is one of Ruddr's own lines (S238), as it was marked
/// when it was made (S242; [ChatItem.fromTranscript]): what a run's
/// stamps, a fill's rests and its skip over a run's middle (A171) all ask,
/// this test alone, never a set of what its chat holds now, which a page
/// moved to another chat leaves.
bool isRuddrs(ChatItem item) => item.fromTranscript != true;

/// What [item], the transcript's, is to a run's stamps.
_RunPart _partOf(ChatItem item) {
  if (item.threadId != null && item.kind != ChatItemKind.threadLine) {
    return _RunPart.none;
  }
  if (item.kind == ChatItemKind.yourAsk ||
      item.kind == ChatItemKind.compaction) {
    return _RunPart.bound;
  }
  return switch (_drawnOf(item)) {
    _Drawn.yours || _Drawn.alone => _RunPart.bound,
    _Drawn.words => _RunPart.place,
    _Drawn.line =>
      _stepOf(item) == _Step.ruddrs ? _RunPart.starts : _RunPart.place,
    _Drawn.none => _RunPart.none,
  };
}

/// Reads the run open where a page begins (S238; [RunStamper]) from the
/// transcript's items before it, taken newest first, back to the newest
/// that bounds a run: the places since, named by the oldest of them, or
/// by Ruddr's resume that begins them. Given the run open where the page
/// ends, [runAfter], as the newer page's lead names it, a page whose own
/// items of the transcript hold no bound tells it with none read.
final class RunReader {
  /// A reader for the page whose transcript's items are [page].
  RunReader(List<ChatItem> page, {OpenRun? runAfter})
    : run = _carried(page, runAfter);

  /// The run open where the page begins, once told.
  OpenRun? run;

  var _places = 0;
  String? _first;

  /// Takes [item], the transcript's, older than every item taken so far.
  /// Returns the run once the items taken tell it, else null.
  OpenRun? take(ChatItem item) {
    if (run != null) return run;
    switch (_partOf(item)) {
      case _RunPart.none:
        break;
      case _RunPart.bound:
        run = _open;
      case _RunPart.place:
        _places += placesOf(item);
        _first = item.kind == ChatItemKind.runRest
            ? item.runId ?? restFirstId(item)
            : item.id;
      case _RunPart.starts:
        _places += placesOf(item);
        _first = item.id;
        run = _open;
    }
    return run;
  }

  /// The run once the chat's start comes after the items taken.
  OpenRun atStart() => run ??= _open;

  OpenRun get _open => _places == 0 ? noRun : (id: _first, at: _places);

  /// The run open where [page] begins, told by the one open where it ends,
  /// [after]: its places before the page's end are the page's own, once it
  /// holds no bound; null when it holds one, or none is given.
  static OpenRun? _carried(List<ChatItem> page, OpenRun? after) {
    if (after == null) return null;
    var places = 0;
    for (final item in page) {
      switch (_partOf(item)) {
        case _RunPart.bound || _RunPart.starts:
          return null;
        case _RunPart.place:
          places += placesOf(item);
        case _RunPart.none:
      }
    }
    final at = after.at - places;
    if (at == 0) return noRun;
    if (at > 0 && after.id != null) return (id: after.id, at: at);
    return null;
  }
}

/// Stamps a chat's items with their runs (S238), taken oldest first from
/// where [run] is open: each place with its run's id and its place in it
/// from 0, a rest at the place of the first line it stands for, by the
/// stamp it carries; any other item with none. The transcript's items
/// alone count. Ruddr's own lines, as each is marked ([isRuddrs]), are
/// none of a run's, but one that stands under a transcript line's id,
/// which carries that line's stamp (S204, a usage limit's line), as that
/// line's place.
/// One taken again by its id, as an item the live tail brings anew, keeps
/// the place it had, and moves nothing.
final class RunStamper {
  /// A stamper whose items begin where [run] is open; with none told, its
  /// places are untold until a run's bound.
  RunStamper(OpenRun? run)
    : _untold = run == null,
      _id = run?.id,
      _at = run?.at ?? 0;

  bool _untold;
  String? _id;
  int _at;
  final _placed = <String, ({String id, int at})?>{};

  /// The run open after the items taken; null while untold.
  OpenRun? get run => _untold ? null : (id: _id, at: _at);

  /// [item] with its run and place.
  ChatItem stamp(ChatItem item) {
    final placed = _placed.containsKey(item.id)
        ? _placed[item.id]
        : _placed[item.id] = _take(item);
    if (item.runId == placed?.id && item.runAt == placed?.at) return item;
    return item.copyWith(runId: placed?.id, runAt: placed?.at);
  }

  /// [items], in their order, each as [stamp] gives it.
  List<ChatItem> stampAll(Iterable<ChatItem> items) => [
    for (final item in items) stamp(item),
  ];

  ({String id, int at})? _take(ChatItem item) {
    final part = isRuddrs(item)
        ? (item.runAt == null ? _RunPart.none : _RunPart.place)
        : _partOf(item);
    switch (part) {
      case _RunPart.none:
        return null;
      case _RunPart.bound:
        _end();
        return null;
      case _RunPart.starts:
        _end();
        return _place(item);
      case _RunPart.place:
        return _place(item);
    }
  }

  ({String id, int at})? _place(ChatItem item) {
    // A rest carries its run and its place, assigned as its lines were.
    if (item.kind == ChatItemKind.runRest) {
      if ((item.runId, item.runAt) case (final String id, final int at)) {
        _untold = false;
        _id = id;
        _at = at;
      }
    }
    if (_untold) return null;
    final id = _id ??= item.kind == ChatItemKind.runRest
        ? restFirstId(item)
        : item.id;
    final placed = (id: id, at: _at);
    _at += placesOf(item);
    return placed;
  }

  void _end() {
    _untold = false;
    _id = null;
    _at = 0;
  }
}
