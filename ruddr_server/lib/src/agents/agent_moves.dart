import 'dart:async';
import 'dart:convert';

import '../reads_aside.dart' show ReadsOver;
import '../serial.dart';
import '../tells_in_order.dart';
import 'agent_machine.dart';

/// What the store of a move takes ([AgentMoves.store]): chat [chatId]'s
/// record as it was last stored, [before], what the machine gave, [moved],
/// and the [move] itself.
typedef MoveToStore = ({
  int chatId,
  AgentRecord? before,
  Moved moved,
  AgentMove move,
});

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
    required this.storeTogether,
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

  /// Stores a move's record and its log's rows, in one transaction, with
  /// what its row takes beside its record as it moves from the record as it
  /// was last stored. Throws when it couldn't and the move is then not
  /// taken; returns false when it couldn't and the move is taken all the
  /// same, in memory alone, as a report is: its record unsaved ([_unsaved]).
  final Future<bool> Function(MoveToStore move) store;

  /// Stores several chats' moves, each as [store] does, all of them in one
  /// transaction or none (S713; [askTogether]): returns whether it did.
  final Future<bool> Function(List<MoveToStore> moves) storeTogether;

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
  final _moved = TellsInOrder<AgentMovedEvent>();

  /// Every move a record took, as it's stored, before its effects run.
  Stream<AgentMovedEvent> get moved => _moved.stream;

  /// Each chat whose record went ([forget]), which took no move for it: its
  /// chat was deleted, or was a new one whose launch never ran.
  Stream<int> get gone => _gone.stream;
  final _gone = TellsInOrder<int>();

  /// Chat [chatId]'s record as it stands now, or null for none.
  AgentRecord? recordOf(int chatId) => _records[chatId];

  /// The records, by chat.
  Map<int, AgentRecord> get records => Map.unmodifiable(_records);

  /// Keeps [record] as chat [chatId]'s, as its row holds it (a start).
  void keep(int chatId, AgentRecord record) => _records[chatId] = record;

  /// The chats whose record this version can't read ([keepUnread]).
  final _unread = <int>{};

  /// Why a chat's record takes no move while this version can't read it
  /// ([keepUnread]).
  static const needsNewer = Refused('it needs a newer Ruddr');

  /// Why it takes no move that says only what a read found, once the server's
  /// stop cuts the reads ([AgentMove.tellsRead]; S983).
  static const readsOver = Refused('the server stops, and no more is read');

  /// Whether [move] is refused so. Asked in its chat's turn, right before it's
  /// worked out, as one asked before the stop may wait there till after it.
  static bool _isOver(AgentMove move) => move.tellsRead && ReadsOver.stands;

  /// Keeps [standIn], an agent at rest, as chat [chatId]'s record while its
  /// own, which its row holds, can't be read by this version, as a newer one
  /// wrote it (S888). It's read as any, and takes no move: each is refused, so
  /// nothing is asked of its agent, and nothing written over what its row
  /// holds, which the newer version finds as it left it.
  void keepUnread(int chatId, AgentRecord standIn) {
    _unread.add(chatId);
    _records[chatId] = standIn;
  }

  /// Whether chat [chatId]'s record can't be read by this version
  /// ([keepUnread]).
  bool isUnread(int chatId) => _unread.contains(chatId);

  /// Forgets chat [chatId]'s record, as its row went, and tells [gone].
  void forget(int chatId) {
    _unsaved.remove(chatId);
    _folded.remove(chatId);
    _unread.remove(chatId);
    if (_records.remove(chatId) == null || _gone.isClosed) return;
    _gone.add(chatId);
  }

  /// Completes once each move under way now is done.
  Future<void> get idle => _turns.idle;

  /// Whether a move of chat [chatId]'s is asked or being stored, which its
  /// record doesn't tell yet ([recordOf]).
  bool isMoving(int chatId) => !_turns.isIdleOf(chatId);

  /// Completes once each move of chat [chatId]'s asked by now is done.
  Future<void> idleOf(int chatId) => _turns.idleOf(chatId);

  /// Asks [move] of chat [chatId]'s record: refused there and then, or
  /// stored, then its effects run. Completes once it's stored, or refused.
  /// A chat with no record refuses every move, and so does one whose record
  /// this version can't read ([keepUnread]).
  ///
  /// [holds] runs as its record takes [move], where that holds what its caller
  /// sent ([Hold]): before its effects do, one of which may type what's held.
  Future<Asked> ask(
    int chatId,
    AgentMove move, {
    void Function(Moved moved)? holds,
  }) {
    final report = AgentMachine.reports(move);
    if (report) (_asking[chatId] ??= []).add(move);
    return _inTurn(chatId, () async {
      try {
        final before = _records[chatId];
        if (before == null) {
          return const Refused('no record', words: 'It\'s no longer there.');
        }
        if (isUnread(chatId)) return needsNewer;
        if (_isOver(move)) return readsOver;
        final asked = _asked(chatId, before, move);
        if (asked case final Moved moved) {
          if (_toStore(chatId, before, move, moved) case final it?) {
            await _stored(it);
          }
          // Its record tells it from here.
          if (report) _askedNow(chatId, move);
          _take(chatId, before, move, moved, folded: report, holds: holds);
        }
        return asked;
      } finally {
        if (report) _askedNow(chatId, move);
      }
    });
  }

  /// The reports asked of each chat's record and not taken yet, in their order
  /// ([ahead]).
  final _asking = <int, List<AgentMove>>{};

  /// Each chat's record with the first [folded] of its [_asking] taken ([ahead]):
  /// each report is folded once, however many lines are read behind it. Dropped
  /// as another move is taken, which they were folded without.
  final _folded = <int, ({AgentRecord record, int folded})>{};

  /// Report [move] of chat [chatId] was taken, or refused.
  void _askedNow(int chatId, AgentMove move) {
    final asking = _asking[chatId];
    final at = asking?.indexWhere((it) => identical(it, move)) ?? -1;
    if (at < 0) return;
    asking!.removeAt(at);
    if (asking.isEmpty) _asking.remove(chatId);
    if (_folded[chatId] case (:final record, :final folded)) {
      if (at < folded && folded > 1) {
        _folded[chatId] = (record: record, folded: folded - 1);
      } else {
        _folded.remove(chatId);
      }
    }
  }

  /// Chat [chatId]'s record as the reports asked of it by now will leave it, once
  /// each is taken, as each is whether or not it's stored; null for none.
  AgentRecord? ahead(int chatId) {
    final now = _records[chatId];
    final asking = _asking[chatId];
    if (now == null || asking == null || isUnread(chatId)) return now;
    var (:record, :folded) = _folded[chatId] ?? (record: now, folded: 0);
    if (folded == asking.length) return record;
    final world = _world(chatId, _clock());
    for (final move in asking.skip(folded)) {
      if (AgentMachine.ask(record, move, world) case final Moved moved) {
        record = moved.record;
      }
    }
    _folded[chatId] = (record: record, folded: asking.length);
    return record;
  }

  /// What [took], a line of chat [chatId]'s transcripts, shows went in, as its
  /// record will tell it once [ask]ed: a message goes from where it waited as
  /// its line is read, never a write later, and two alike are told apart however
  /// soon they come (S857).
  List<WentIn> foresee(int chatId, Took took) => switch (ahead(chatId)) {
    final record? => switch (AgentMachine.ask(
      record,
      took,
      _world(chatId, _clock()),
    )) {
      Moved(:final effects) => [...effects.whereType<WentIn>()],
      Refused() => const [],
    },
    null => const [],
  };

  /// Asks each of [moves], one a chat's, as [ask] does, at once: stored
  /// together ([storeTogether]; S713), in one transaction that each chat's
  /// next move waits for as for its own, then each told and its effects run,
  /// in their order. When they can't be stored together, each is stored by
  /// itself, so one that can't be holds up no other. What the server's start
  /// recovers of its agents goes so, and nothing else. Each must be a report
  /// ([AgentMachine.reports]), which is taken whether or not it's stored.
  /// Completes once each is stored or refused.
  Future<void> askTogether(Map<int, AgentMove> moves) async {
    assert(moves.values.every(AgentMachine.reports), 'none a command');
    if (moves.isEmpty) return;
    await _turns.runAll(moves.keys, () async {
      final taken = [
        for (final MapEntry(key: chatId, value: move) in moves.entries)
          if (_records[chatId] case final before?
              when !isUnread(chatId) && !_isOver(move))
            if (_asked(chatId, before, move) case final Moved moved)
              (chatId: chatId, before: before, move: move, moved: moved),
      ];
      final stores = [
        for (final (:chatId, :before, :move, :moved) in taken)
          ?_toStore(chatId, before, move, moved),
      ];
      final together = stores.length > 1 && await storeTogether(stores);
      for (final it in stores) {
        if (together) {
          _unsaved.remove(it.chatId);
        } else {
          await _stored(it);
        }
      }
      for (final (:chatId, :before, :move, :moved) in taken) {
        _take(chatId, before, move, moved);
      }
    });
  }

  /// What the machine answers [move] of chat [chatId]'s record, [before], a
  /// refusal logged, but a stale one of its agent's own turn.
  Asked _asked(int chatId, AgentRecord before, AgentMove move) {
    final asked = AgentMachine.ask(before, move, _world(chatId, _clock()));
    if (asked case final Refused refused
        when refused.kind != Refusal.stale || !move.turn) {
      _log('chat $chatId: ${move.name} refused: $refused');
    }
    return asked;
  }

  /// What storing [moved], what the machine gave for [move] of chat
  /// [chatId]'s record, [before], takes, with what a failed store before it
  /// owes ([_unsaved]); null for one kept in memory alone ([_stores]).
  MoveToStore? _toStore(
    int chatId,
    AgentRecord before,
    AgentMove move,
    Moved moved,
  ) {
    final owed = _unsaved[chatId];
    if (owed == null) {
      if (!_stores(before, move, moved)) return null;
      return (chatId: chatId, before: before, moved: moved, move: move);
    }
    return (
      chatId: chatId,
      before: owed.stored,
      moved: Moved(
        moved.record,
        logs: [...owed.logs, ...moved.logs],
        effects: moved.effects,
        stores: true,
        reported: moved.reported,
      ),
      move: move,
    );
  }

  /// Stores [it] by itself; one that couldn't be is owed ([_unsaved]).
  Future<void> _stored(MoveToStore it) async {
    if (await store(it)) {
      _unsaved.remove(it.chatId);
    } else {
      _unsaved[it.chatId] = (stored: it.before, logs: it.moved.logs);
    }
  }

  /// Holds chat [chatId]'s record as [move] of it, [before], left it,
  /// [moved], tells it, and runs its effects.
  void _take(
    int chatId,
    AgentRecord before,
    AgentMove move,
    Moved moved, {
    bool folded = false,
    void Function(Moved moved)? holds,
  }) {
    _records[chatId] = moved.record;
    if (!folded) _folded.remove(chatId);
    if (moved.effects.any((it) => it is Hold)) holds?.call(moved);
    _told(chatId, move, before, moved);
  }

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
    await _gone.close();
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
    // or no more, or whose goal comes under way or no more (S787), which a
    // restart that finds it lost goes on with (S233).
    // So is each change to what it holds (S296): a restart that read a
    // batch open whose messages went in kept its agent at work for good.
    // And so is each step of its pause (S699): a restart that finds its
    // terminal gone knows by its mark that its pause ended it.
    // And so is each stop it begins, turns into another or ends (S747): its
    // chat's line is written with it.
    return before.openPause?.step != moved.record.openPause?.step ||
        before.phase != moved.record.phase ||
        before.held != moved.record.held ||
        before.lastTurn != moved.record.lastTurn ||
        before.liveTerminal?.inTurn != moved.record.liveTerminal?.inTurn ||
        before.liveTerminal?.waitedOnYou !=
            moved.record.liveTerminal?.waitedOnYou ||
        before.liveTerminal?.goalGoing !=
            moved.record.liveTerminal?.goalGoing ||
        // And what it waits on you for (S744).
        before.liveTerminal?.waitsFor != moved.record.liveTerminal?.waitsFor ||
        before.liveTerminal?.denied.length !=
            moved.record.liveTerminal?.denied.length ||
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
        AgentMachine.standingStopOf(before) !=
            AgentMachine.standingStopOf(moved.record) ||
        _compactionsMoved(before.compactions, moved.record.compactions) ||
        // Its agent at work since something was typed that no line tells of
        // yet, which a restart reads to tell it may have gone in (S750).
        before.liveTerminal?.lastWorking !=
                moved.record.liveTerminal?.lastWorking &&
            (moved.record.held > 0 ||
                moved.record.liveAsks.any(
                  (it) => it.isTurn && it.takenAt == null,
                )) ||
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
