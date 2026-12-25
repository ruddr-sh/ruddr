import 'dart:async';
import 'dart:convert';

import '../serial.dart';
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

  /// A step's time, in UTC, to the millisecond, as its row's columns
  /// kept it before its record (S167): a restart reads it as it was
  /// written.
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
  /// transaction, with what its row takes beside its record as it moves
  /// from `before`, the record as it was last stored. Throws when it
  /// couldn't and the move is then not taken; returns false when it
  /// couldn't and the move is taken all the same, in memory alone, as a
  /// report is: its record unsaved ([_unsaved]).
  final Future<bool> Function(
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

  /// The chats whose record moved in memory alone, its store failed (S170),
  /// each with what the store owes: the record as it was last stored, from
  /// which the next store takes what its row writes beside it, as a
  /// launch's own, and the log's rows that never went in. The next move taken
  /// stores it all, whether or not that move changes it.
  final _unsaved = <int, ({AgentRecord? stored, List<MoveLog> logs})>{};
  final _turns = KeyedSerial<int>('agent records');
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
  void forget(int chatId) {
    _records.remove(chatId);
    _unsaved.remove(chatId);
  }

  /// Completes once each move under way now is done.
  Future<void> get idle => _turns.idle;

  /// Completes once each move of chat [chatId]'s asked by now is done.
  Future<void> idleOf(int chatId) => _turns.idleOf(chatId);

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
        final owed = _unsaved[chatId];
        if (owed != null || _stores(before, move, moved)) {
          final stored = owed == null ? before : owed.stored;
          final logs = [...?owed?.logs, ...moved.logs];
          final whole = owed == null
              ? moved
              : Moved(
                  moved.record,
                  logs: logs,
                  effects: moved.effects,
                  stores: true,
                  reported: moved.reported,
                );
          if (await store(chatId, stored, whole, move: move)) {
            _unsaved.remove(chatId);
          } else {
            _unsaved[chatId] = (stored: stored, logs: logs);
          }
        }
        _records[chatId] = moved.record;
        _told(chatId, move, before, moved);
        return moved;
    }
  });

  /// A record's first move, its chat's row inserted with it by [insert],
  /// which returns the chat's id: refused there and then, as while a
  /// rename holds its project ([held]), or stored, then its effects run.
  /// [allPaused] is whether Pause all stands (S696; [AgentWorld.allPaused]).
  Future<(int?, Asked)> first(
    FirstMove move, {
    required bool held,
    required bool allPaused,
    required Future<int> Function(Moved moved) insert,
  }) async {
    final now = _clock();
    final asked = AgentMachine.first(
      move,
      AgentWorld(now: now, projectHeld: held, allPaused: allPaused),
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
  /// turn's move that leaves its state, its last turn, its background
  /// tasks, what it holds, its row, its compactions and the proof of its
  /// asks as they were.
  static bool _stores(AgentRecord before, AgentMove move, Moved moved) {
    if (!moved.stores) return false;
    if (!move.turn) return true;
    // A turn's move that changes its projection, as a failure's new
    // interruption on one interrupted already, is stored too (S168); so is
    // one that moves a compaction, as its `/compact` typed, handed to hc or
    // ended: a restart reads it as it was, and its history is written with
    // it (S190; compaction.md, One path); and so is each lane's outcome,
    // each change to an ask's transcript evidence and each turn's end that
    // proves one over, every time (S207).
    // So is each change to its background tasks (S239): a restart starts
    // from the tasks its last read showed; and to its wakes and its crons,
    // which a restart that finds it lost goes on with too, on its latest
    // terminal, live or lost as its transcript was read, and to when hc
    // made it, which a read after its loss filters by (S452), and to
    // whether its loss waits on that read, which a start makes for one a
    // server stopped before deciding. So is one
    // that opens or closes its live terminal's turn, or has it wait on you
    // or no more, which a restart that finds it lost goes on with (S233).
    // So is each change to what it holds (S296): a restart that read a
    // batch open whose messages went in kept its agent at work for good.
    // And so is each step of its pause (S699): a restart that finds its
    // terminal gone knows by its mark that its pause ended it.
    return before.openPause?.step != moved.record.openPause?.step ||
        before.phase != moved.record.phase ||
        before.held != moved.record.held ||
        before.lastTurn != moved.record.lastTurn ||
        before.liveTerminal?.inTurn != moved.record.liveTerminal?.inTurn ||
        before.liveTerminal?.waitedOnYou !=
            moved.record.liveTerminal?.waitedOnYou ||
        !_sameTasks(
          before.latestTerminal?.tasks,
          moved.record.latestTerminal?.tasks,
        ) ||
        !_sameTasks(
          before.latestTerminal?.wakes,
          moved.record.latestTerminal?.wakes,
        ) ||
        !_sameTasks(
          before.latestTerminal?.crons,
          moved.record.latestTerminal?.crons,
        ) ||
        before.latestTerminal?.createdAt !=
            moved.record.latestTerminal?.createdAt ||
        before.latestTerminal?.lossUnread !=
            moved.record.latestTerminal?.lossUnread ||
        AgentMachine.rowOf(before) != AgentMachine.rowOf(moved.record) ||
        _compactionsMoved(before.compactions, moved.record.compactions) ||
        _proof(before) != _proof(moved.record);
  }

  /// Whether [a] and [b] hold the same tasks, wakes or crons.
  static bool _sameTasks(Set<String>? a, Set<String>? b) =>
      (a ?? const {}).length == (b ?? const {}).length &&
      (a ?? const {}).containsAll(b ?? const {});

  /// Whether a compaction of [before] moved in [after]: one came or went,
  /// or its phase, its asks, its typing or its handoff changed.
  static bool _compactionsMoved(
    List<CompactionRec> before,
    List<CompactionRec> after,
  ) {
    if (before.length != after.length) return true;
    for (var i = 0; i < before.length; i++) {
      final (was, now) = (before[i], after[i]);
      if (was.id != now.id ||
          was.phase != now.phase ||
          was.asks.length != now.asks.length ||
          was.typedAt != now.typedAt ||
          was.handed != now.handed ||
          was.back != now.back) {
        return true;
      }
    }
    return false;
  }

  /// What proves [record]'s asks over or not (S207): each ask as stored,
  /// and each terminal's newest turn's end and the lines that proved.
  static String _proof(AgentRecord record) => jsonEncode([
    for (final it in record.asks) it.toJson(),
    for (final it in record.terminals)
      [
        it.endedAt?.toIso8601String(),
        [...it.proven.keys],
      ],
  ]);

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
  Future<T> _inTurn<T>(int chatId, Future<T> Function() step) =>
      _turns.run(chatId, step);
}
