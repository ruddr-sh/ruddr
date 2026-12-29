import 'dart:async';

import '../agents/agent_service.dart'
    show AgentService, ChatChange, WithSession;
import '../agents/agent_views.dart' show chatIdOf;
import '../generated/protocol.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';
import 'pending_approvals.dart';

/// The lines of the Allow?s that went (S31): each approval a chat's agent
/// had pending, kept from when its card came and, once it went, with what
/// became of it and when, so that its line stands where its card was
/// whenever the chat opens, after a restart too.
///
/// An approval is pending while the fleet lists it: a hook's ask, or
/// Claude's own dialog once shown (§10). Its row is written as it comes,
/// at the time the server first listed it, with what its card shows on
/// one line, which a card whose words came later takes on while it waits
/// (S430), as does a dialog's whose hook's ask came late, in its place
/// ([goingOnFrom]; S657), and its end as it goes:
///
/// - a hook's ask comes to what its ack names, Allow or Deny, and to No
///   answer with none, or one of `expired`; one that took a dialog's place
///   comes, with none, to what the dialog did;
/// - an agent's own dialog comes to the key this server pressed on it,
///   once terminal.keys returned for that key, and to No answer when its
///   key failed or never went; one that goes while its key is on its way,
///   as Grok's goes on the one key that answers it, before that call's
///   reply comes, waits for that call to end (S499); one this server never
///   keyed takes its `ruddr.dialog` label's answer, as one that was keyed
///   before a restart.
///
/// Until its end is written, an approval [holds] its ack or its dialog's
/// label, which the approvals' tidy leaves in hc meanwhile, and [released]
/// tells when that ends: a restart then always finds what an end needs. At
/// a start, each row left without an end whose approval the fleet's first
/// snapshot no longer lists comes to what hc's labels tell, at the start's
/// time; one first seen at a start takes the start's time as its place.
final class ApprovalLines {
  ApprovalLines({
    required this.agents,
    required this.withSession,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final AgentService agents;
  final WithSession withSession;
  final DateTime Function() _now;
  final void Function(String message) _log;

  /// How long a kept summary is at most: the hook's own cut.
  static const summaryMax = 160;

  /// How many of a chat's lines a stream's resync brings.
  static const recentKept = 200;

  /// The approvals whose line isn't written whole yet, by [_keyOf]: those
  /// pending, and those that went whose end is on its way.
  final _open = <String, _Open>{};

  /// The keys this server pressed, or set out to, on agents' own dialogs,
  /// by approval id: the answer once terminal.keys returned for it, null
  /// until then, and for a key that never went.
  final _keys = <String, bool?>{};
  static const _keysKept = 64;

  /// The dialogs whose key is on its way, by approval id: from [keying]
  /// until [keyEnded].
  final _onItsWay = <String>{};

  /// The dialogs that went while their key was on its way, by approval
  /// id: their lines' keys, whose end waits for [keyEnded].
  final _wentKeying = <String, String>{};

  /// What waits for the lines of [_wentKeying]'s dialogs, by [_keyOf]: a
  /// stream's approvalResolved ([wentLine]).
  final _endWaits = <String, Completer<ChatItem?>>{};

  /// Each chat's ended lines by their ids, held from when one of its pages
  /// first took them (S808), as its rows had them then, and each that ended
  /// since.
  final _held = <int, Future<Map<String, ChatItem>>>{};

  /// The newest lines that ended, by [_keyOf], until their rows are read
  /// back: what a stream's approvalResolved brings.
  final _ended = <String, ChatItem>{};
  static const _endedKept = 256;

  final _released = TellsInOrder<String>();
  StreamSubscription<FleetEvent>? _fleet;
  StreamSubscription<ChatChange>? _chats;
  var _closed = false;

  /// Reads the rows left without an end, then follows the fleet. Before
  /// the gateway starts, so its first snapshot settles them.
  Future<void> start() async {
    final rows = await withSession(
      (session) =>
          ApprovalLine.db.find(session, where: (t) => t.end.equals(null)),
    );
    for (final row in rows) {
      _open[_keyOf(row.chatId, row.approvalId)] ??= _Open(row);
    }
    if (_closed) return;
    agents.approvalsStood([for (final row in rows) _approvalOf(row)]);
    _fleet = agents.watchFleet().listen(_onFleet);
    _chats = agents.chatChanges.listen((change) {
      if (change.gone) _held.remove(change.chat.id);
    });
  }

  /// Stops following the fleet, once the ends on their way are written.
  Future<void> close() async {
    _closed = true;
    for (final wait in _endWaits.values) {
      wait.complete(null);
    }
    _endWaits.clear();
    await _fleet?.cancel();
    await _chats?.cancel();
    await Future.wait([for (final open in _open.values) open.written]);
    await _released.close();
  }

  /// Whether the line of the approval [approvalId], by its own id or its
  /// late ask's, waits for its end to be written: its ack, or its dialog's
  /// label, stays in hc until then.
  bool holds(String approvalId) => _open.values.any(
    (open) => open.row.approvalId == approvalId || open.row.askId == approvalId,
  );

  /// The terminal of each approval whose end was written (or failed to
  /// be), whose labels may be tidied now.
  Stream<String> get released => _released.stream;

  /// Tells that this server sets out to answer an agent's own dialog
  /// [approvalId] with its key: until [keyed], the dialog going is No
  /// answer, and while its key is on its way, until [keyEnded], its end
  /// waits.
  void keying(String approvalId) {
    _keys.remove(approvalId);
    _keys[approvalId] = null;
    _onItsWay.add(approvalId);
    while (_keys.length > _keysKept) {
      _onItsWay.remove(_keys.keys.first);
      _keys.remove(_keys.keys.first);
    }
  }

  /// Tells that terminal.keys returned for the key that answers the
  /// dialog [approvalId], Allow's or Deny's.
  void keyed(String approvalId, {required bool allow}) {
    if (_keys.containsKey(approvalId)) _keys[approvalId] = allow;
  }

  /// Tells that the call that keys the dialog [approvalId] ended, its key
  /// [keyed] or not: a dialog that went meanwhile ends now, as its key
  /// tells.
  void keyEnded(String approvalId) {
    _onItsWay.remove(approvalId);
    final key = _wentKeying.remove(approvalId);
    if (key == null) return;
    if (_open[key] case final open?) _end(key, open);
  }

  /// The ended lines of chat [chatId], for its pages, oldest first.
  Future<List<ChatItem>> linesOf(int chatId) async =>
      _withEnded(chatId, (await _heldOf(chatId)).values);

  /// Chat [chatId]'s ended lines as held: each page of it takes them twice or
  /// more, its turn and its map too, so none is read again. A read that
  /// fails is made again at the next ask.
  Future<Map<String, ChatItem>> _heldOf(int chatId) async {
    final held = _held[chatId] ??= _linesRead(chatId);
    try {
      return await held;
    } on Object {
      if (identical(_held[chatId], held)) unawaited(_held.remove(chatId));
      rethrow;
    }
  }

  Future<Map<String, ChatItem>> _linesRead(int chatId) async {
    final rows = await withSession(
      (session) => ApprovalLine.db.find(
        session,
        where: (t) => t.chatId.equals(chatId) & t.end.notEquals(null),
      ),
    );
    return {
      // One whose row is still being written with them.
      for (final line in _withEnded(chatId, rows.map(lineOf))) line.id: line,
    };
  }

  /// Chat [chatId]'s newest [recentKept] ended lines, oldest first, for a
  /// stream's resync.
  Future<List<ChatItem>> recentOf(int chatId) async {
    final lines = await linesOf(chatId);
    return lines.length > recentKept
        ? lines.sublist(lines.length - recentKept)
        : lines;
  }

  /// The line of chat [chatId]'s approval [approvalId] once it went, as a
  /// stream's approvalResolved brings it: at once for one that ended, and
  /// once it ends for a dialog that went while its key was on its way,
  /// when that call ends ([keyEnded]; S499); null for one this server
  /// didn't see go.
  FutureOr<ChatItem?> wentLine(int chatId, String approvalId) {
    final key = _keyOf(chatId, approvalId);
    if (_ended[key] case final line?) return line;
    if (_wentKeying[approvalId] == key) {
      return (_endWaits[key] ??= Completer<ChatItem?>()).future;
    }
    return null;
  }

  /// [row]'s line in its chat.
  static ChatItem lineOf(ApprovalLine row) => ChatItem(
    id: 'approval:${row.approvalId}',
    kind: ChatItemKind.approval,
    truncated: false,
    running: false,
    queued: false,
    approval: _approvalOf(row),
    approvalEnd: row.end,
    wentAt: row.wentAt,
    at: row.at,
  );

  /// [row]'s approval, as its card last showed it.
  static ApprovalRequest _approvalOf(ApprovalLine row) => ApprovalRequest(
    id: row.approvalId,
    agentId: row.agentId,
    kind: row.kind,
    tool: row.tool,
    summary: row.summary,
    requestedAt: row.requestedAt,
    askId: row.askId,
  );

  /// [lines] of chat [chatId] with those that ended here and aren't read
  /// back yet, oldest first.
  List<ChatItem> _withEnded(int chatId, Iterable<ChatItem> lines) {
    final byId = {for (final line in lines) line.id: line};
    for (final MapEntry(:key, :value) in _ended.entries) {
      if (key.startsWith('$chatId ')) byId.putIfAbsent(value.id, () => value);
    }
    return byId.values.toList()..sort((a, b) => a.at.compareTo(b.at));
  }

  void _onFleet(FleetEvent event) {
    switch (event.kind) {
      case FleetEventKind.snapshot:
        final views = event.agents ?? const <AgentView>[];
        _follow(views, (_) => true);
      case FleetEventKind.added || FleetEventKind.changed:
        final view = event.agent;
        if (view == null) return;
        _follow([view], (open) => open.row.agentId == view.id);
      case FleetEventKind.removed:
        _follow(const [], (open) => open.row.agentId == event.agentId);
      case FleetEventKind.unknown:
        return;
    }
  }

  /// Takes [views]' pending approvals as the fleet lists them now: each
  /// new one came, and each [among] the open ones that isn't listed went,
  /// but a dialog whose card waits for what its screen asks, which still
  /// asks (S430; dialogAwaitsItsAsk).
  void _follow(List<AgentView> views, bool Function(_Open open) among) {
    final pending = {
      for (final view in views)
        for (final approval in view.pendingApprovals)
          _keyOf(view.chatId, approval.id): (view.chatId, approval),
    };
    for (final MapEntry(:key, value: open) in _open.entries.toList()) {
      if (!open.went &&
          among(open) &&
          !pending.containsKey(key) &&
          !_awaitsItsAsk(open.row)) {
        _went(key, open);
      }
    }
    for (final MapEntry(:key, value: (chatId, approval)) in pending.entries) {
      switch (_open[key]) {
        case final open?:
          _shows(open, approval);
        case null:
          _came(key, chatId, approval);
      }
    }
  }

  /// Whether [row]'s dialog still asks, its card waiting for what its
  /// screen asks (dialogAwaitsItsAsk).
  bool _awaitsItsAsk(ApprovalLine row) {
    if (row.kind != ApprovalKind.dialog) return false;
    final terminal = agents.gateway.terminals[row.agentId];
    return terminal != null &&
        dialogAwaitsItsAsk(terminal, row.approvalId, agents.dialogAfter);
  }

  void _came(String key, int chatId, ApprovalRequest approval) {
    final open = _open[key] = _Open(
      ApprovalLine(
        chatId: chatId,
        approvalId: approval.id,
        askId: approval.askId,
        agentId: approval.agentId,
        kind: approval.kind,
        tool: approval.tool,
        summary: summaryLine(approval.summary, summaryMax),
        requestedAt: approval.requestedAt,
        at: _now().toUtc(),
      ),
    );
    open.written =
        withSession(
          (session) => ApprovalLine.db.insertRow(session, open.row),
        ).then<void>(
          (row) => open.row = row,
          onError: (Object error) {
            // Its end writes it whole.
            _log(
              'could not keep chat $chatId\'s Allow? ${approval.id}: $error',
            );
          },
        );
  }

  /// Keeps what [approval]'s card shows now on [open]'s line, waiting:
  /// the tool and what it asks of a card whose words came after its line,
  /// as a Grok dialog's, read off its screen once a server that never read
  /// it gave way to one that does (S430); and what asks it, as a dialog's
  /// hook does once its late ask came (S657). Written once its row is.
  void _shows(_Open open, ApprovalRequest approval) {
    final summary = summaryLine(approval.summary, summaryMax);
    final row = open.row;
    if (open.went ||
        (row.kind == approval.kind &&
            row.askId == approval.askId &&
            row.tool == approval.tool &&
            row.summary == summary)) {
      return;
    }
    ApprovalLine shown(ApprovalLine row) => row.copyWith(
      kind: approval.kind,
      askId: approval.askId,
      tool: approval.tool,
      summary: summary,
    );
    open.row = shown(open.row);
    open.written = open.written
        .then((_) async {
          final row = open.row = shown(open.row);
          // One whose insert failed is written whole at its end.
          if (row.id == null) return;
          await withSession(
            (session) => ApprovalLine.db.updateRow(
              session,
              row,
              columns: (t) => [t.kind, t.askId, t.tool, t.summary],
            ),
          );
        })
        .catchError((Object error) {
          _log(
            'could not keep what chat ${open.row.chatId}\'s Allow? '
            '${approval.id} shows: $error',
          );
        });
  }

  void _went(String key, _Open open) {
    open.went = true;
    // Its key on its way: its end waits for that call (keyEnded).
    if (_onItsWay.contains(open.row.approvalId)) {
      _wentKeying[open.row.approvalId] = key;
      return;
    }
    _end(key, open);
  }

  /// Writes the end of [open], which went, as [_endOf] reads it now.
  void _end(String key, _Open open) {
    final ended = open.row.copyWith(
      end: _endOf(open.row),
      wentAt: _now().toUtc(),
    );
    final line = lineOf(ended);
    _ended.remove(key);
    _ended[key] = line;
    while (_ended.length > _endedKept) {
      _ended.remove(_ended.keys.first);
    }
    if (_held[ended.chatId] case final held?) {
      held.then((lines) => lines[line.id] = line).ignore();
    }
    _endWaits.remove(key)?.complete(line);
    _keys.remove(ended.approvalId);
    open.written = open.written
        .then((_) async {
          final row = open.row;
          final whole = ended.copyWith(id: row.id);
          await withSession(
            (session) => row.id == null
                ? ApprovalLine.db.insertRow(session, whole)
                : ApprovalLine.db.updateRow(
                    session,
                    whole,
                    columns: (t) => [t.end, t.wentAt],
                  ),
          );
        })
        .catchError((Object error) {
          _log(
            'could not write the end of chat ${ended.chatId}\'s Allow? '
            '${ended.approvalId}: $error',
          );
        })
        .whenComplete(() {
          if (identical(_open[key], open)) _open.remove(key);
          if (!_released.isClosed) _released.add(ended.agentId);
        });
  }

  /// What became of [row]'s approval as it goes, from hc's labels on its
  /// terminal and the keys this server pressed.
  ApprovalEnd _endOf(ApprovalLine row) {
    final terminal = agents.gateway.terminals[row.agentId];
    final labels = terminal != null && chatIdOf(terminal) == row.chatId
        ? terminal.labels
        : const <String, String>{};
    if (row.kind != ApprovalKind.dialog) {
      switch (labels['$ackPrefix${row.askId ?? row.approvalId}']) {
        // The dialog it came as may have been answered, as its ask landed.
        case null || 'expired':
          break;
        case 'allow':
          return ApprovalEnd.allowed;
        // The hook denies anything but `allow`.
        case _:
          return ApprovalEnd.denied;
      }
    }
    if (_keys.containsKey(row.approvalId)) {
      return switch (_keys[row.approvalId]) {
        true => ApprovalEnd.allowed,
        false => ApprovalEnd.denied,
        null => ApprovalEnd.noAnswer,
      };
    }
    final dialog = dialogOf(row.approvalId);
    return switch (dialog == null
        ? null
        : labels['$dialogPrefix${dialog.turn}']) {
      'allow' => ApprovalEnd.allowed,
      'deny' => ApprovalEnd.denied,
      _ => ApprovalEnd.noAnswer,
    };
  }

  static String _keyOf(int chatId, String approvalId) => '$chatId $approvalId';
}

/// An approval whose line isn't written whole yet.
final class _Open {
  _Open(this.row);

  /// Its row, with its id once its insert landed.
  ApprovalLine row;

  /// Whether it went: its end is on its way.
  var went = false;

  /// Its writes so far, one after another.
  Future<void> written = Future.value();
}
