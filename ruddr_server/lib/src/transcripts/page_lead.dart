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
      _Step.yours || _Step.mayStart || _Step.goesOn => false,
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
/// Your message starts a turn of yours. Another agent's mail, a notice of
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
    item.id.startsWith('live:') ? _Step.none : _Step.mayStart,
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
  ChatItemKind.madeWorktree => _Step.goesOn,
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
  ChatItemKind.threadLine ||
  ChatItemKind.unknown => _Step.none,
};
