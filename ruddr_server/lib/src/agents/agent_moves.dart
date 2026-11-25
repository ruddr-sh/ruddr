import 'dart:async';

import 'agent_machine.dart';

/// A move an agent's record took ([AgentMoves.moved]): the record before
/// it, and what the machine gave.
typedef AgentMovedEvent = ({
  int chatId,
  AgentMove move,
  AgentRecord before,
  Moved moved,
});

/// Each agent's moves, asked of its machine one at a time (S168, stage (b)
/// of S156's wiring; s156-stages-ask2.md, Write-ahead): a move is asked,
/// then its record and its log's rows are stored, in one transaction, then
/// its effects run, and each effect's outcome comes back as a move of its
/// own. The next move of an agent is asked only once the one before it is
/// stored, so two moves are stored in the order they were asked, whatever
/// their effects do. An effect never writes the record.
///
/// A move of the agent's own turn ([AgentMove.turn]) is kept in memory
/// alone, unless it moves the record to another state or changes its last
/// turn: hc and the transcripts tell the rest again after a restart, and
/// the next stored move stores it with the rest.
final class AgentMoves {
  AgentMoves({
    required this._now,
    required this._world,
    required this.store,
    required this.run,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  final DateTime Function() _now;

  /// A step's time, in UTC, to the millisecond, as the database keeps a
  /// row's columns: what a record holds is what its projection stores, so
  /// a restart reads it as it was written.
  DateTime _clock() {
    final now = _now();
    return DateTime.fromMillisecondsSinceEpoch(
      now.millisecondsSinceEpoch,
      isUtc: true,
    );
  }

  final AgentWorld Function(int chatId, DateTime now) _world;
  final void Function(String message) _log;

  /// Stores [moved]'s record and its log's rows for chat `chatId`, in one
  /// transaction; [first] for a record's first move. Throws when it
  /// couldn't: the move is then not taken.
  final Future<void> Function(
    int chatId,
    AgentRecord? before,
    Moved moved, {
    required AgentMove? move,
  })
  store;

  /// Runs [effect] for chat `chatId`, once its move is stored: its outcome
  /// comes back through [ask].
  final void Function(int chatId, AgentEffect effect) run;

  final _records = <int, AgentRecord>{};
  final _turns = <int, Future<void>>{};
  final _moved = StreamController<AgentMovedEvent>.broadcast(sync: true);

  /// Every move a record took, as it's stored, before its effects run.
  Stream<AgentMovedEvent> get moved => _moved.stream;

  /// Chat [chatId]'s record as it stands now, or null for none.
  AgentRecord? recordOf(int chatId) => _records[chatId];

  /// The records, by chat.
  Map<int, AgentRecord> get records => Map.unmodifiable(_records);

  /// Keeps [record] as chat [chatId]'s, as its row holds it (a start).
  void keep(int chatId, AgentRecord record) => _records[chatId] = record;

  /// Forgets chat [chatId]'s record, as its row went.
  void forget(int chatId) => _records.remove(chatId);

  /// Completes once each move under way now is done.
  Future<void> get idle => Future.wait(_turns.values.toList());

  /// Completes once each move of chat [chatId]'s asked by now is done.
  Future<void> idleOf(int chatId) => _turns[chatId] ?? Future<void>.value();

  /// Asks [move] of chat [chatId]'s record: refused there and then, or
  /// stored, then its effects run. Completes once it's stored, or refused.
  /// A chat with no record refuses every move.
  Future<Asked> ask(int chatId, AgentMove move) => _inTurn(chatId, () async {
    final before = _records[chatId];
    if (before == null) return const Refused('no record');
    final now = _clock();
    final asked = AgentMachine.ask(before, move, _world(chatId, now));
    switch (asked) {
      case final Refused refused:
        if (refused.kind != Refusal.stale || !move.turn) {
          _log('chat $chatId: ${move.name} refused: $refused');
        }
        return refused;
      case final Moved moved:
        if (_stores(before, move, moved)) {
          await store(chatId, before, moved, move: move);
        }
        _records[chatId] = moved.record;
        _told(chatId, move, before, moved);
        return moved;
    }
  });

  /// A record's first move, its chat's row inserted with it by [insert],
  /// which returns the chat's id: refused there and then, as while a
  /// rename holds its project ([held]), or stored, then its effects run.
  Future<(int?, Asked)> first(
    FirstMove move, {
    required bool held,
    required Future<int> Function(Moved moved) insert,
  }) async {
    final now = _clock();
    final asked = AgentMachine.first(
      move,
      AgentWorld(now: now, projectHeld: held),
    );
    if (asked is! Moved) return (null, asked);
    final chatId = await insert(asked);
    _records[chatId] = asked.record;
    _told(chatId, null, null, asked);
    return (chatId, asked);
  }

  /// Completes with chat [chatId]'s record once [done] holds for it, or
  /// null once it has none, or once [timeout] passed.
  Future<AgentRecord?> until(
    int chatId,
    bool Function(AgentRecord record) done, {
    Duration? timeout,
  }) async {
    if (_records[chatId] case final record?) {
      if (done(record)) return record;
    } else {
      return null;
    }
    final reached = Completer<AgentRecord?>();
    final subscription = _moved.stream.listen((event) {
      if (event.chatId != chatId || reached.isCompleted) return;
      final record = event.moved.record;
      if (record.deleted || done(record)) reached.complete(record);
    });
    final timer = timeout == null
        ? null
        : Timer(timeout, () {
            if (!reached.isCompleted) reached.complete(null);
          });
    try {
      return await reached.future;
    } finally {
      timer?.cancel();
      await subscription.cancel();
    }
  }

  Future<void> close() async {
    await idle;
    await _moved.close();
  }

  /// Whether [moved] is stored: what's stored of it changed, and it's no
  /// turn's move that leaves its state, its last turn and its row as they
  /// were.
  static bool _stores(AgentRecord before, AgentMove move, Moved moved) {
    if (!moved.stores) return false;
    if (!move.turn) return true;
    // A turn's move that changes its row's columns, as a failure's new
    // interruption on one interrupted already, is stored too (S168).
    return before.phase != moved.record.phase ||
        before.lastTurn != moved.record.lastTurn ||
        AgentMachine.rowOf(before) != AgentMachine.rowOf(moved.record);
  }

  void _told(
    int chatId,
    AgentMove? move,
    AgentRecord? before,
    Moved moved,
  ) {
    if (!_moved.isClosed && move != null && before != null) {
      _moved.add((chatId: chatId, move: move, before: before, moved: moved));
    }
    for (final effect in moved.effects) {
      run(chatId, effect);
    }
  }

  /// Runs [step] once [chatId]'s move before it is done, and holds the next
  /// until it is.
  Future<T> _inTurn<T>(int chatId, Future<T> Function() step) {
    final before = _turns[chatId] ?? Future<void>.value();
    final result = before.then((_) => step());
    final done = result.then<void>((_) {}, onError: (Object _) {});
    _turns[chatId] = done;
    unawaited(
      done.whenComplete(() {
        if (identical(_turns[chatId], done)) _turns.remove(chatId);
      }),
    );
    return result;
  }
}
