import 'dart:async';

import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart' show AgentService, WithSession;
import '../chats/compactions.dart' show Compactor;
import '../decisions/owed_lines.dart';
import '../generated/protocol.dart';
import '../server_clock.dart';
import '../tells_in_order.dart';

/// The lines your saves of a Markdown file owe their chats (S408; docs.md,
/// Read, Edit, Markdown): a page's, to the chat holding it, and a file's in
/// Files, to the chat working where it is. Each is kept in the database as
/// it's owed, so a restart keeps it, and goes once, typed in as a line of
/// the `<ruddr-watch>` message ([OwedLines]) at its agent's next rest, as a
/// wake's fires, never mid-turn and never held with your notes: the file
/// changed on disk already, and its agent knows before it writes there
/// again (the coordinator's answer on S408).
final class SaveLines implements OwedLines {
  SaveLines({
    required this.withSession,
    required this.agents,
    DateTime Function()? now,
  }) : _now = now ?? serverNow;

  final WithSession withSession;

  /// The agents, whose records say when each rests.
  final AgentService agents;
  final DateTime Function() _now;

  /// The lines owed, by their rows' ids.
  final _lines = <int, SaveLine>{};

  final _owed = TellsInOrder<int>();
  StreamSubscription<AgentMovedEvent>? _moves;

  @override
  Stream<int> get owed => _owed.stream;

  /// Reads the lines still owed.
  Future<void> start() async {
    final rows = await withSession(
      (session) => SaveLine.db.find(
        session,
        where: (t) => t.toldAt.equals(null),
        orderBy: (t) => t.id,
      ),
    );
    _lines
      ..clear()
      ..addAll({for (final row in rows) row.id!: row});
  }

  /// Follows the agents as they rest, once the server's state is whole
  /// ([AgentService.ready]): a chat owed a line is told owed as its agent
  /// rests, its record's one reading of rest ([Compactor.settledIn]).
  Future<void> follow() async {
    _moves ??= agents.followWhole(
      agents.moved,
      (event) => _moved(event.chatId),
    );
    try {
      await agents.ready;
    } on Object {
      return;
    }
    for (final chatId in {for (final row in _lines.values) row.chatId}) {
      _moved(chatId);
    }
  }

  /// Owes chat [chatId] [line]: kept, then typed in at its agent's rest.
  Future<void> owe(int chatId, String line) async {
    final row = await withSession(
      (session) => SaveLine.db.insertRow(
        session,
        SaveLine(chatId: chatId, at: _now().toUtc(), line: line),
      ),
    );
    _lines[row.id!] = row;
    _moved(chatId);
  }

  /// Tells chat [chatId] owed, while its agent rests and a line waits.
  void _moved(int? chatId) {
    if (chatId != null && owes(chatId) && !_owed.isClosed) _owed.add(chatId);
  }

  /// Whether chat [chatId]'s agent rests: its last turn ended and nothing
  /// waits on it ([Compactor.settledIn]).
  bool _rests(int chatId) => switch (agents.recordOf(chatId)) {
    final record? => Compactor.settledIn(record),
    null => false,
  };

  /// Whether chat [chatId] is owed a line now: one waits, and its agent
  /// rests.
  @override
  bool owes(int chatId) =>
      _lines.values.any((row) => row.chatId == chatId) && _rests(chatId);

  /// The lines chat [chatId] is owed now: none while its agent works.
  @override
  List<OwedLine> owedTo(int chatId) => [
    if (_rests(chatId))
      for (final row in _lines.values)
        if (row.chatId == chatId) (id: row.id!, at: row.at, line: row.line),
  ];

  @override
  Future<void> given(Iterable<int> ids) async {
    final given = [for (final id in ids) ?_lines[id]];
    if (given.isEmpty) return;
    final at = _now().toUtc();
    await withSession(
      (session) => SaveLine.db.update(
        session,
        [for (final row in given) row.copyWith(toldAt: at)],
        columns: (t) => [t.toldAt],
      ),
    );
    for (final row in given) {
      _lines.remove(row.id);
    }
  }

  /// Forgets the lines owed to chats [ids], as their delete does (S101).
  Future<void> forgetChats(List<int> ids) async {
    if (ids.isEmpty) return;
    await withSession(
      (session) => SaveLine.db.deleteWhere(
        session,
        where: (t) => t.chatId.inSet(ids.toSet()),
      ),
    );
    _lines.removeWhere((_, row) => ids.contains(row.chatId));
  }

  /// Stops telling of lines owed, as the server stops.
  Future<void> close() async {
    await _moves?.cancel();
    await _owed.close();
  }
}
