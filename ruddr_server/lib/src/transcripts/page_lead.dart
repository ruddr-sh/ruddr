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
  /// the order they name them.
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
/// Your message starts a turn of yours, and Ruddr's resume one of Ruddr's,
/// never yours, wherever it comes (A165; quiet.md: a turn is whoever wrote
/// its first user line). Another agent's mail, a notice of
/// the transcript's, or your note or answer on a decision or your note or
/// write on a page starts one when the agent's words come right before it,
/// past what changes nothing: one you didn't start, unless it came before
/// the chat was made ([createdAt]), which makes it yours, or it is a
/// finished job's notice whose call, the one that left the job running,
/// was made in a turn of yours. Before the chat's first turn, the turn is
/// yours.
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
      case _Step.ruddrs:
        _turnStart ??= item;
        return false;
      case _Step.words:
        if (_start case final start?) return _ownerOf(start);
      case _Step.mayStart:
        _start = item;
      case _Step.goesOn:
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

  /// Starts a turn of Ruddr's, never yours: its resume, by its label
  /// ([ChatItem.ruddrResume]), the first line of the work it goes on with.
  ruddrs,

  /// Starts a turn when the agent's words come right before it, and keeps
  /// the turn going otherwise.
  mayStart,

  /// The agent's words: what comes next may start a turn.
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
  ChatItemKind.assistantText => _Step.words,
  ChatItemKind.fromAgent => _Step.mayStart,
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
  ChatItemKind.decisionCard ||
  ChatItemKind.approval ||
  ChatItemKind.pageCard ||
  ChatItemKind.runsOn ||
  ChatItemKind.limitReached ||
  ChatItemKind.switchedSubscription ||
  ChatItemKind.subscriptionChoice ||
  ChatItemKind.limitWait ||
  ChatItemKind.runsOn ||
  ChatItemKind.newVersion ||
  ChatItemKind.threadLine ||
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
/// agent's in turns of yours, each a bubble, the blocks of one message one;
/// the information lines between them folded into runs, the agent's words
/// in a turn you didn't start among them; and compactions, pauses, picks,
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

  /// A fold that begins where [lead] says the turns stand, as entriesOf
  /// begins a page's items (A170): at the chat's start when [fromStart];
  /// with no lead, in a turn of yours that goes on, as entriesOf draws
  /// what no page says.
  factory ThreadFold.at(
    ChatPageLead? lead, {
    bool fromStart = false,
    DateTime? createdAt,
  }) {
    final fold = ThreadFold(createdAt: createdAt);
    if (fromStart) return fold;
    fold
      .._yours = lead?.yours ?? true
      .._turnEnded = lead?.turnEnded ?? false;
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
        .._joins = joins
        .._lastDay = lastDay
        .._yourCalls.addAll(calls.whereType<String>());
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

  /// Whether the last piece drawn is a run, which the next line joins.
  var _inRun = false;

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
    'joins': _joins,
    'lastDay': _lastDay,
    'yourCalls': [..._yourCalls],
  };

  /// Takes [items], in their order, as [take] takes each.
  void takeAll(Iterable<ChatItem> items) => items.forEach(take);

  /// Whether the turn is yours, as the items taken leave it.
  bool get yours => _yours;

  /// Whether a user line now starts a turn, as the items taken leave it.
  bool get turnEnded => _turnEnded;

  /// Takes [item], newer than every item taken so far, and says what the
  /// thread draws of it: a run's rest ([ChatItemKind.runRest], A170) joins
  /// its run as its lines would, the turns standing after it as its lead
  /// Takes [item], newer than every item taken so far.
  FoldStep take(ChatItem item) {
    if (item.threadId != null && item.kind != ChatItemKind.threadLine) {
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
        step = FoldStep.bubble;
      case _Drawn.words:
        if (!_yours) {
          step = _line();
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
        step = FoldStep.alone;
      case _Drawn.line when item.kind == ChatItemKind.runRest:
        step = _line();
        if (item.lead case final lead?) {
          _yours = lead.yours;
          _turnEnded = lead.turnEnded;
          lead.yourCalls.forEach(_called);
        }
      case _Drawn.line:
        switch (_stepOf(item)) {
          case _Step.mayStart:
            if (_turnEnded) {
              _yours =
                  (createdAt != null && item.at.isBefore(createdAt!)) ||
                  (item.kind == ChatItemKind.notice &&
                      _yourCalls.contains(item.toolCallId));
            }
            _turnEnded = false;
          case _Step.goesOn:
            _turnEnded = false;
            if (item.kind == ChatItemKind.toolCall && _yours) {
              if (item.toolCallId case final call?) _called(call);
            }
          // Ruddr's resume starts Ruddr's turn, in a run of its own, as the
          // app folds it (thread.dart, entriesOf).
          case _Step.ruddrs:
            _yours = false;
            _turnEnded = false;
            _inRun = false;
            _joins = null;
          case _Step.yours || _Step.words || _Step.none:
        }
        step = _line();
      case _Drawn.none:
    }
    final day = _dayOf(item.at);
    if (_lastDay == null || day.compareTo(_lastDay!) > 0) {
      _lastDay = day;
      _days.add((day: day, itemId: item.id, at: item.at));
    }
    return step;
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

  /// A line of a run: one that starts a run, or joins the one before.
  FoldStep _line() {
    final starts = !_inRun;
    if (starts) _runs++;
    _inRun = true;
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

  /// The agent's words: a bubble in a turn of yours, else a run's line.
  words,

  /// A line of a run.
  line,

  /// A line that stands alone.
  alone,

  /// Nothing: a call's result, a thinking, a key you pressed, your queued
  /// message, or what the app doesn't know.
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
  ChatItemKind.progressNote => _Drawn.line,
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
          PageEntryKind.move,
    ) =>
      _Drawn.line,
    _ => _Drawn.none,
  },
  ChatItemKind.compaction ||
  ChatItemKind.paused ||
  ChatItemKind.resumed ||
  ChatItemKind.startedFresh => _Drawn.alone,
  ChatItemKind.runsOn => item.runsOn == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.limitReached ||
  ChatItemKind.switchedSubscription ||
  ChatItemKind.subscriptionChoice ||
  ChatItemKind.limitWait =>
    item.subscriptionLine == null ? _Drawn.none : _Drawn.alone,
  // A move's line (S147), as the app draws it where a pick's goes.
  ChatItemKind.newVersion => item.text == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.decisionCard =>
    item.decisionId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.pageCard => item.pageId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.approval => item.approval == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.threadLine => item.threadId == null ? _Drawn.none : _Drawn.alone,
  ChatItemKind.runRest => _Drawn.line,
  ChatItemKind.thinking ||
  ChatItemKind.toolResult ||
  ChatItemKind.unknown => _Drawn.none,
};

/// What the thread draws of an item, as [ThreadFold.take] tells it (A170):
/// nothing, a bubble it starts or joins, a run's line that starts a run or
/// joins the one before, or a line that stands alone.
enum FoldStep { none, bubble, joinsBubble, run, joinsRun, alone }
