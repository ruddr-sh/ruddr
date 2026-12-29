import 'dart:async';

import '../agents/agent_service.dart' show AgentService, WithSession;
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../serial.dart';
import '../server_clock.dart';

/// One of a member's items as the calls see it (S51's key): an Allow?, by
/// its id, or a stop, by its episode, with what its line says it asks.
typedef MemberItem = ({
  CallType type,
  String item,
  String? approvalId,
  String what,
});

/// A member's asks go through its coordinator (S55; shell.md, *Needs you
/// is what blocks*): its Allow?s and its stops reach its coordinator first,
/// each once, as a `<ruddr-watch>` line, and you only once forwarded.
///
/// One `member_ask` row per item, keyed as its call is: what its line says,
/// when the line went into the coordinator's agent, and its forward. The
/// calls tell which items each member has now ([see]); the decisions owe
/// the coordinator a line for each of them not yet given and not
/// forwarded ([owedTo]), as they owe your notes; the rail shows each
/// forward ([forwardOf], [stopForwardOf]).
final class MemberAsks implements OwedLines {
  MemberAsks({
    required this.withSession,
    required this.agents,
    DateTime Function()? now,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _log = log ?? ((_) {});

  final WithSession withSession;

  /// The chats, whose member names the lines carry.
  final AgentService agents;

  final DateTime Function() _now;
  final void Function(String message) _log;

  /// The rows, by [_keyOf].
  final _rows = <String, MemberAsk>{};

  /// Each member's items now, by [_keyOf], as the calls last saw them.
  final _current = <int, Set<String>>{};

  /// Each member's stop now, by [_keyOf].
  final _stops = <int, String>{};

  final _owed = StreamController<int>.broadcast(sync: true);
  final _changes = StreamController<int>.broadcast(sync: true);
  final _writes = Serial('member asks');

  /// The coordinators' chats owed a new line, as it comes: their watch
  /// gives it, else it's typed in.
  @override
  Stream<int> get owed => _owed.stream;

  /// The members' chats one of whose forwards changed, or whose stop did.
  Stream<int> get changes => _changes.stream;

  /// Reads the rows kept.
  Future<void> start() async {
    final rows = await withSession((session) => MemberAsk.db.find(session));
    _rows
      ..clear()
      ..addAll({for (final row in rows) _keyOf(row.type, row.item): row});
  }

  Future<void> close() async {
    await _writes.idle;
    await _owed.close();
    await _changes.close();
  }

  /// The row of the item [item] of [type]; null for none.
  MemberAsk? of(CallType type, String item) => _rows[_keyOf(type, item)];

  /// The stop of [chatId]'s whose row is [rowId]; null for none.
  MemberAsk? stopOf(int chatId, int rowId) {
    for (final row in _rows.values) {
      if (row.id == rowId &&
          row.chatId == chatId &&
          row.type == CallType.stopped) {
        return row;
      }
    }
    return null;
  }

  /// Whether [row]'s item is one its member has now.
  bool isCurrent(MemberAsk row) =>
      _current[row.chatId]?.contains(_keyOf(row.type, row.item)) ?? false;

  /// A stop's id as its line and `ruddr agent forward` name it: `s` and
  /// its row's.
  static String stopId(MemberAsk row) => 's${row.id}';

  /// The member [chatId]'s items now, [items], its coordinator
  /// [coordinatorChatId]'s: each new one gets its row, and its line is owed.
  /// One kept from before that's its member's again, as after a restart,
  /// is owed again unless it went in or to you.
  Future<void> see(
    int chatId,
    int coordinatorChatId,
    List<MemberItem> items,
  ) => _locked(() async {
    final before = _current[chatId] ?? const <String>{};
    _current[chatId] = {for (final item in items) _keyOf(item.type, item.item)};
    final stop = [
      for (final item in items)
        if (item.type == CallType.stopped) _keyOf(item.type, item.item),
    ].firstOrNull;
    final stopChanged = _stops[chatId] != stop;
    if (stop == null) {
      _stops.remove(chatId);
    } else {
      _stops[chatId] = stop;
    }
    var owed = false;
    for (final item in items) {
      final key = _keyOf(item.type, item.item);
      if (_rows[key] case final kept?) {
        if (!before.contains(key) && _isOwedTo(kept, coordinatorChatId)) {
          owed = true;
        }
        continue;
      }
      try {
        _rows[key] = await withSession(
          (session) => MemberAsk.db.insertRow(
            session,
            MemberAsk(
              chatId: chatId,
              coordinatorChatId: coordinatorChatId,
              type: item.type,
              item: item.item,
              approvalId: item.approvalId,
              what: item.what,
              at: _now().toUtc(),
            ),
          ),
        );
        owed = true;
      } on Object catch (error) {
        _log('could not keep chat $chatId\'s ${item.type.name} ask: $error');
      }
    }
    if (stopChanged && !_changes.isClosed) _changes.add(chatId);
    if (owed && !_owed.isClosed) _owed.add(coordinatorChatId);
  });

  /// Forgets what's kept here of [chatIds], deleted (S101; agents.md,
  /// Delete), whose rows went with their chats': each member's asks, and
  /// those owed to a coordinator among them.
  Future<void> forgetChats(Iterable<int> chatIds) => _locked(() async {
    final ids = chatIds.toSet();
    _rows.removeWhere(
      (_, row) =>
          ids.contains(row.chatId) || ids.contains(row.coordinatorChatId),
    );
    for (final chatId in ids) {
      _current.remove(chatId);
      _stops.remove(chatId);
    }
  });

  /// Forwards [row]'s item to you with [note]: the coordinator's, or the
  /// server's reason. False when it was forwarded already.
  Future<bool> forward(MemberAsk row, String note) => _locked(() async {
    final key = _keyOf(row.type, row.item);
    final kept = _rows[key] ?? row;
    if (kept.forward != null) return false;
    _rows[key] = await withSession(
      (session) => MemberAsk.db.updateRow(
        session,
        kept.copyWith(forward: note, forwardedAt: _now().toUtc()),
        columns: (t) => [t.forward, t.forwardedAt],
      ),
    );
    if (!_changes.isClosed) _changes.add(kept.chatId);
    return true;
  });

  /// The forward of member [chatId]'s Allow? [approvalId]; null for none.
  String? forwardOf(int chatId, String approvalId) => switch (_rows[_keyOf(
    CallType.approval,
    approvalId,
  )]) {
    final row? when row.chatId == chatId => row.forward,
    _ => null,
  };

  /// The forward of member [chatId]'s stop now; null for none.
  String? stopForwardOf(int chatId) => switch (_stops[chatId]) {
    final key? => _rows[key]?.forward,
    null => null,
  };

  /// Whether coordinator [chatId]'s agent is owed a line.
  @override
  bool owes(int chatId) => _rows.values.any((row) => _isOwedTo(row, chatId));

  /// The lines coordinator [chatId]'s agent is owed: one for each item of
  /// its members' that they have now, not given, and not forwarded, as a
  /// watch prints it, with its time and its row's id.
  @override
  List<OwedLine> owedTo(int chatId) => [
    for (final row in _rows.values)
      if (_isOwedTo(row, chatId)) (id: row.id!, at: row.at, line: _lineOf(row)),
  ];

  /// Keeps that the lines of the rows [ids] went into their coordinator's
  /// agent.
  @override
  Future<void> given(Iterable<int> ids) => _locked(() async {
    final wanted = ids.toSet();
    if (wanted.isEmpty) return;
    final now = _now().toUtc();
    for (final MapEntry(:key, value: row) in _rows.entries.toList()) {
      if (!wanted.contains(row.id) || row.toldAt != null) continue;
      _rows[key] = await withSession(
        (session) => MemberAsk.db.updateRow(
          session,
          row.copyWith(toldAt: now),
          columns: (t) => [t.toldAt],
        ),
      );
    }
  });

  bool _isOwedTo(MemberAsk row, int chatId) =>
      row.coordinatorChatId == chatId &&
      row.toldAt == null &&
      row.forward == null &&
      isCurrent(row);

  /// [row]'s line, as a watch prints it: what its member asks, and the
  /// commands that answer it.
  String _lineOf(MemberAsk row) {
    final name = agents.chat(row.chatId)?.memberName ?? 'chat ${row.chatId}';
    return switch (row.type) {
      CallType.approval =>
        '$name asks to use ${row.what} (approval ${row.approvalId}) · '
            'ruddr agent deny $name ${row.approvalId} · '
            'ruddr agent forward $name ${row.approvalId}',
      // One whose agent couldn't come back says so itself (S770).
      _ when agents.endedComingBack(row.chatId) =>
        '$name ${row.what}, chat ${row.chatId} (stop ${stopId(row)}) · '
            'ruddr agent forward $name ${stopId(row)}',
      _ =>
        '$name stopped: ${row.what} (stop ${stopId(row)}) · '
            'ruddr agent forward $name ${stopId(row)}',
    };
  }

  /// Runs [write] after the writes before it.
  Future<T> _locked<T>(Future<T> Function() write) => _writes.run(write);

  static String _keyOf(CallType type, String item) => '${type.name} $item';
}
