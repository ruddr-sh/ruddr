import 'dart:async';

import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

/// The `/compact`s the server sent (SPEC §22, Why it ran), each recorded
/// before it goes in, so that a chat's compaction line takes its cause.
/// Since S165, each compaction the server keeps, from its ask, or its freeze
/// when none asked, to its end ([Compactor]). Kept in memory as well, for
/// the transcripts' readers.
final class CompactionLog {
  CompactionLog({required this.withSession});

  final WithSession withSession;

  /// How long after a record its compaction line may come: a compaction
  /// of a large context takes a while, and a record older than this is
  /// another's.
  static const recordFor = Duration(minutes: 15);

  final _byChat = <int, List<Compaction>>{};

  /// Reads the records kept.
  Future<void> start() async {
    final rows = await withSession(
      (session) => Compaction.db.find(session, orderBy: (t) => t.id),
    );
    for (final row in rows) {
      (_byChat[row.chatId] ??= []).add(row);
    }
  }

  /// The compactions not done (S165), the first made first, which the
  /// compactor takes up again as the server starts.
  List<Compaction> get open => [
    for (final rows in _byChat.values)
      for (final row in rows)
        if ((row.state ?? CompactionState.done) != CompactionState.done) row,
  ]..sort((a, b) => a.id!.compareTo(b.id!));

  /// Records that the server sent chat [chatId]'s agent `/compact` at
  /// [at], for [cause], handed to hc then and done, and returns the record.
  Future<Compaction> record(
    int chatId,
    CompactionCause cause,
    DateTime at,
  ) => insert(
    Compaction(
      chatId: chatId,
      cause: cause,
      at: at,
      state: CompactionState.done,
      handedAt: at,
    ),
  );

  /// Writes [row], a new one, and keeps it.
  Future<Compaction> insert(Compaction row) async {
    final saved = await withSession(
      (session) => Compaction.db.insertRow(session, row),
    );
    (_byChat[saved.chatId] ??= []).add(saved);
    return saved;
  }

  /// Keeps [row], one written before, as it is now: in memory at once, so
  /// a line read meanwhile reads it, then on disk, in [transaction] when
  /// given.
  Future<void> write(
    Compaction row, {
    Session? session,
    Transaction? transaction,
  }) async {
    keep(row);
    if (session != null) {
      await Compaction.db.updateRow(session, row, transaction: transaction);
    } else {
      await withSession((session) => Compaction.db.updateRow(session, row));
    }
  }

  /// Keeps [row], one written before, in memory as it is now.
  void keep(Compaction row) {
    final rows = _byChat[row.chatId];
    final at = rows?.indexWhere((each) => each.id == row.id) ?? -1;
    if (at >= 0) rows![at] = row;
  }

  /// Records that the idle rule's attempt in chat [chatId]'s idle stretch
  /// since [from] was dropped (§22): the stretch has had its turn.
  Future<void> drop(int chatId, DateTime from) async {
    final row = await withSession(
      (session) => Compaction.db.insertRow(
        session,
        Compaction(
          chatId: chatId,
          cause: CompactionCause.idle,
          at: from,
          dropped: true,
        ),
      ),
    );
    (_byChat[chatId] ??= []).add(row);
  }

  /// Drops [row], for a `/compact` that didn't go in: it names no line.
  Future<void> forget(Compaction row) async {
    _byChat[row.chatId]?.removeWhere((each) => each.id == row.id);
    await withSession((session) => Compaction.db.deleteRow(session, row));
  }

  /// Whether the idle rule had its turn in chat [chatId]'s idle stretch
  /// since [from]: sent `/compact` at or after it, or was dropped in it,
  /// before a restart too.
  /// To the millisecond, as the database keeps a record's time.
  bool idleSince(int chatId, DateTime from) =>
      (_byChat[chatId] ?? const <Compaction>[]).any(
        (row) =>
            row.cause == CompactionCause.idle &&
            row.at.millisecondsSinceEpoch >= from.millisecondsSinceEpoch,
      );

  /// The cause of chat [chatId]'s compaction line at [at]: the latest
  /// compaction handed to hc at or before it (S165), within [recordFor];
  /// null when none is. One whose handoff time is unknown names no line.
  CompactionCause? causeAt(int chatId, DateTime at) {
    Compaction? latest;
    for (final row in _byChat[chatId] ?? const <Compaction>[]) {
      final handed = row.handedAt;
      if (row.dropped || handed == null || handed.isAfter(at)) continue;
      if (latest == null || handed.isAfter(latest.handedAt!)) latest = row;
    }
    if (latest == null) return null;
    return at.difference(latest.handedAt!) <= recordFor ? latest.cause : null;
  }
}

/// Sends `/compact` to the agents (SPEC §22), each as its record's
/// compaction (S156, S168): when you ask (Compact now), when its
/// coordinator asks, by its name (S165, rollback/p1 A; `ruddr agent
/// compact`), and by the idle rule, 50 minutes after a turn's end with a
/// context over 150k tokens, at most once per idle stretch, for each chat
/// whose row has it on (Chat.autoCompact).
///
/// Its record types it through the agent's lane, once the agent's last
/// turn has ended and nothing waits: its status is idle or done, hc has
/// answered all the server typed into it, its own queue is empty, and its
/// transcript marked a turn's end after anything the server typed. Yours
/// waits for that; the idle rule's is dropped until the next idle stretch
/// when it isn't so. The rule is timed in memory, from each row's last
/// turn's end, which the transcripts tell again after a restart.
///
/// A compaction ends on its own evidence alone (S175): its compaction
/// line, or its context's drop between two readings after its `/compact`
/// went in; never on its agent working and then resting. Each `/compact`
/// is kept with its cause ([CompactionLog]) as it goes in, so its line
/// takes that cause.
final class Compactor {
  Compactor({
    required this.agents,
    required this.transcripts,
    required this.list,
    required this.log,
    this.idleAfter = const Duration(minutes: 50),
    this.threshold = 150000,
    DateTime Function()? now,
    void Function(String message)? logLine,
  }) : _now = now ?? DateTime.now,
       _logLine = logLine ?? ((_) {}) {
    agents
      ..compactionTyped = _typed
      ..compactionFailed = _failed
      ..compactedSince = _compactedSince;
  }

  final AgentService agents;
  final TranscriptService transcripts;
  final ChatList list;
  final CompactionLog log;

  /// How long after a turn's end the idle rule compacts.
  final Duration idleAfter;

  /// The context, in tokens, the idle rule compacts above.
  final int threshold;

  final DateTime Function() _now;
  final void Function(String message) _logLine;

  /// Each chat's idle rule's timer, and the turn's end it counts from.
  final _timers = <int, ({Timer timer, DateTime from})>{};

  /// Each chat's idle stretch the rule already ran or dropped in, by the
  /// turn's end it began at.
  final _ran = <int, DateTime>{};

  /// The row of each compaction of a chat's record whose `/compact` was
  /// handed to hc, by chat and its record's id, till it ends: back to
  /// asked when it goes back to what waits, gone when it ends with none.
  final _handed = <(int, int), Compaction>{};

  /// The write of each such row as its compaction went back or ended,
  /// while it runs.
  final _writing = <(int, int), Future<void>>{};

  final _subscriptions = <StreamSubscription<Object?>>[];

  void start() {
    _subscriptions
      ..add(
        list.changes.listen((event) {
          if (event.row case final row?) _arm(row.chatId);
        }),
      )
      ..add(
        agents.watchFleet().listen((event) {
          for (final agent in [...?event.agents, ?event.agent]) {
            _arm(agent.chatId);
          }
        }),
      )
      ..add(
        agents.moved.listen((event) {
          _endedFirst(event);
          _notSeen(event);
          _handedBack(event);
          _showOn(event.chatId);
          _arm(event.chatId);
        }),
      );
    for (final row in list.rows) {
      _showOn(row.chatId);
      _arm(row.chatId);
    }
  }

  /// Says so when a compaction its chat's record still owed ended with its
  /// agent, before its `/compact` went in (§22), as before its record.
  void _endedFirst(AgentMovedEvent event) {
    final after = {
      for (final it in event.moved.record.compactions) it.id: it,
    };
    for (final it in event.before.compactions) {
      if (it.phase != m.CompactionPhase.owed) continue;
      final now = after[it.id];
      final ended = event.moved.record.terminalAt(it.terminal)?.live == false;
      if (now?.phase == m.CompactionPhase.refused && ended) {
        _logLine(
          'chat ${event.chatId}\'s agent ended before its /compact went in',
        );
      }
    }
  }

  /// Takes up the compactions S165 kept open as a server before S168
  /// stopped: each chat's record takes up its own at its restart, as they
  /// stood ([AgentService.takeUp]): yours and its coordinator's asks with
  /// their foci, what a frozen one's command took, and one handed to hc,
  /// whose evidence tells whether it went in; one that answers no ask ends,
  /// as S165 ended it. Each row is done once its record took it up, which
  /// carries it from there. Asked before the agents start.
  Future<void> restore() async {
    final open = log.open;
    if (open.isEmpty) return;
    final kept = <int, List<m.KeptCompaction>>{};
    final rows = <int, List<Compaction>>{};
    for (final row in open) {
      (rows[row.chatId] ??= []).add(row);
      if (_keptOf(row) case final it?) (kept[row.chatId] ??= []).add(it);
    }
    agents.takeUp(kept);
    _subscriptions.add(
      agents.moved.listen((event) {
        if (event.move case m.Recovered(restart: true)) {
          final done = rows.remove(event.chatId);
          if (done != null) unawaited(_closeKept(event.chatId, done));
        }
      }),
    );
  }

  /// When chat [chatId]'s transcript's newest page holds a compaction line
  /// at or after [since], the latest's time, as S165 settled a `/compact`
  /// whose answer was lost; null for none, or when it can't be read.
  Future<DateTime?> _compactedSince(int chatId, DateTime since) async {
    try {
      final page = await transcripts.page(chatId);
      DateTime? latest;
      for (final item in page.items) {
        if (item.kind != ChatItemKind.compaction || item.at.isBefore(since)) {
          continue;
        }
        if (latest == null || item.at.isAfter(latest)) latest = item.at;
      }
      return latest;
    } on Object catch (error) {
      _logLine('could not read chat $chatId\'s transcript to settle: $error');
      return null;
    }
  }

  /// [row], one S165 kept open, as its chat's record takes it up; null for
  /// one that answers no ask.
  static m.KeptCompaction? _keptOf(Compaction row) {
    final key = row.key;
    final cause = switch (row.asks) {
      CompactionCause.agent => m.CompactionFor.member,
      CompactionCause.you => m.CompactionFor.you,
      _ => null,
    };
    if (key == null || cause == null) return null;
    final handed = row.state == CompactionState.handing;
    return m.KeptCompaction(
      key,
      cause: cause,
      foci: row.foci ?? const [],
      typedFoci: row.state == CompactionState.asked ? 0 : row.typed ?? 0,
      handed: handed,
      // Its handoff's time, else when S165 kept it: whatever came after the
      // restart is after it.
      handedAt: handed ? row.handedAt ?? row.at : null,
    );
  }

  /// Ends chat [chatId]'s compactions S165 kept, [rows], once its record
  /// took them up.
  Future<void> _closeKept(int chatId, List<Compaction> rows) async {
    for (final row in rows) {
      try {
        await log.write(row.copyWith(state: CompactionState.done));
      } on Object catch (error) {
        _logLine('could not close chat $chatId\'s compaction: $error');
      }
    }
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    for (final timer in _timers.values) {
      timer.timer.cancel();
    }
    _timers.clear();
  }

  /// Compacts chat [chatId]'s agent for you, as its record's Compact now:
  /// at once when its last turn has ended and nothing waits, else at its
  /// turn's end; one under way takes it.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no live agent to compact.
  Future<void> compact(int chatId) => _compactNow(chatId, const m.CompactNow());

  /// Compacts member chat [chatId]'s agent at its coordinator's ask, by its
  /// name (S165, rollback/p1 A; `ruddr agent compact`), keeping [focus]: at
  /// its turn's end, what comes for it meanwhile held behind it, in order
  /// after it. Claude takes its foci as `/compact`'s instructions, on one
  /// line; Codex, whose `/compact` takes no text (0.169), takes a bare
  /// `/compact`, then the foci as a note once it compacted, ahead of what
  /// waited. An ask while one is open joins it, its focus added.
  ///
  /// Throws [AgentException] as [compact].
  Future<void> compactMember(int chatId, {String focus = ''}) =>
      _compactNow(chatId, m.CompactNow(focus: focus, by: m.Asker.agent));

  Future<void> _compactNow(int chatId, m.CompactNow move) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    switch (await agents.ask(chatId, move)) {
      case m.Moved() || m.Refused(kind: m.Refusal.shares):
        return;
      case m.Refused(:final reason):
        throw AgentException(
          kind: AgentErrorKind.stopped,
          message: 'chat $chatId: $reason',
        );
    }
  }

  /// Compacts chat [chatId]'s agent for [cause] now, as its record's: the
  /// idle rule's, or yours (a unit's). Returns whether its record took it:
  /// for the idle rule's, only at rest.
  Future<bool> compactFor(
    int chatId,
    CompactionCause cause, {
    bool byRule = false,
  }) async {
    // The idle rule's own looks again at its stretch as it goes in; a
    // unit's, before its next, goes in at its rest, as before.
    if (byRule) {
      _byRule.add(chatId);
    } else {
      _byRule.remove(chatId);
    }
    final move = cause == CompactionCause.idle
        ? const m.IdleCompact()
        : const m.CompactNow();
    return await agents.ask(chatId, move) is m.Moved;
  }

  /// The chats whose idle compaction asked is the idle rule's
  /// ([compactFor]'s byRule), whose second look reads its stretch.
  final _byRule = <int>{};

  /// Whether a `/compact` of chat [chatId]'s agent went in and its
  /// compaction hasn't ended, as its record has it.
  bool going(int chatId) =>
      agents
          .recordOf(chatId)
          ?.compactions
          .any(
            (it) => it.open && it.typedAt != null,
          ) ??
      false;

  /// Whether what comes for chat [chatId]'s agent waits behind a
  /// compaction its coordinator asked for (S165), as its record has it.
  bool holds(int chatId) => switch (agents.recordOf(chatId)?.stand) {
    m.Compacting(cause: m.CompactCause.member) => true,
    _ => false,
  };

  /// Whether chat [chatId]'s agent's last turn has ended and nothing waits
  /// (§22), as its record has it: at rest, interrupted or stopped, its
  /// status idle or done, hc's answers all in, Claude's own queue empty,
  /// nothing held for it, unless [held], and its transcript marked a
  /// turn's end after anything the server typed. With [failed], what a
  /// resume waits for (S146; AutoResume), its status may be error too, as a
  /// turn that failed leaves it.
  bool settled(int chatId, {bool held = false, bool failed = false}) {
    final record = agents.recordOf(chatId);
    return record != null && settledIn(record, held: held, failed: failed);
  }

  /// Whether [record]'s agent's last turn has ended and nothing waits, as
  /// [settled] reads it: its one reading of rest (ruling 8).
  static bool settledIn(
    m.AgentRecord record, {
    bool held = false,
    bool failed = false,
  }) {
    final rests = switch (record.stand) {
      m.Running() || m.Interrupted() || m.Stopped() => true,
      _ => false,
    };
    return rests &&
        record.settledWith(held: held ? 0 : record.held, failed: failed);
  }

  /// Waits until [done], or [timeout]; whether [done] came first. Asked at
  /// each change of a chat, a row, the fleet, a lane or a record.
  Future<bool> until(bool Function() done, {Duration? timeout}) async {
    if (done()) return true;
    final reached = Completer<bool>();
    void check(Object? _) {
      if (!reached.isCompleted && done()) reached.complete(true);
    }

    final subscriptions = [
      list.changes.listen(check),
      agents.watchFleet().listen(check),
      agents.lanesAnswered.listen(check),
      agents.chatChanges.listen(check),
      agents.moved.listen(check),
    ];
    final timer = timeout == null
        ? null
        : Timer(timeout, () {
            if (!reached.isCompleted) reached.complete(false);
          });
    try {
      return await reached.future;
    } finally {
      timer?.cancel();
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    }
  }

  /// Chat [chatId]'s `/compact` for [cause], its record's compaction [id],
  /// goes in now: kept first, so its line takes its cause, and the idle
  /// rule's stretch has had its turn. Then its second look, as before
  /// (S165): whether it may still go in, as it might when its record asked
  /// it; one that may not goes back to what waits, or is dropped.
  Future<bool> _typed(int chatId, int id, CompactionCause cause) async {
    final at = _now().toUtc();
    try {
      final row = switch (_handed[(chatId, id)]) {
        final row? => row.copyWith(
          state: CompactionState.done,
          at: at,
          handedAt: at,
        ),
        null => await log.record(chatId, cause, at),
      };
      if (_handed.containsKey((chatId, id))) await log.write(row);
      _handed[(chatId, id)] = row;
    } on Object catch (error) {
      _logLine('could not keep chat $chatId\'s compaction: $error');
    }
    final may = _mayGoIn(chatId, id);
    // Handed to hc now: its row says it compacts from here.
    if (may) _showOn(chatId);
    return may;
  }

  /// Whether chat [chatId]'s compaction [id] may still go in: its record
  /// still asks it, the agent at rest as its cause needs, and the idle
  /// rule's still holding for its stretch.
  bool _mayGoIn(int chatId, int id) {
    final record = agents.recordOf(chatId);
    final it = record?.compactions.where((each) => each.id == id).firstOrNull;
    if (record == null || it == null || it.phase != m.CompactionPhase.asked) {
      return false;
    }
    final ahead =
        it.cause == m.CompactionFor.role || it.cause == m.CompactionFor.member;
    if (!record.settledWith(held: ahead ? 0 : record.held)) return false;
    if (it.cause != m.CompactionFor.idle || !_byRule.remove(chatId)) {
      return true;
    }
    final from = _ran[chatId];
    return from != null && _idleHolds(chatId, from);
  }

  /// A handed compaction's row as its record's compaction went on: back
  /// to asked as it went back to what waits, gone, and the idle rule's
  /// stretch dropped, as it ended with no compaction, kept as it compacted.
  void _handedBack(AgentMovedEvent event) {
    final chatId = event.chatId;
    final after = {
      for (final it in event.moved.record.compactions) it.id: it,
    };
    for (final it in event.before.compactions) {
      final row = _handed[(chatId, it.id)];
      if (row == null) continue;
      final now = after[it.id];
      switch (now?.phase) {
        case m.CompactionPhase.owed:
          // No longer handed to hc: it names no line until it goes in.
          final back = Compaction(
            id: row.id,
            chatId: row.chatId,
            cause: row.cause,
            at: row.at,
            state: CompactionState.asked,
          );
          _handed[(chatId, it.id)] = back;
          _track((chatId, it.id), _keep(back));
        case m.CompactionPhase.refused || null:
          _handed.remove((chatId, it.id));
          _track(
            (chatId, it.id),
            _forget(row, idle: it.cause == m.CompactionFor.idle),
          );
        // Its line, if it comes, still takes its cause.
        case m.CompactionPhase.compacted || m.CompactionPhase.skipped:
          _handed.remove((chatId, it.id));
        default:
          break;
      }
    }
  }

  /// Says so when a coordinator's compaction of its member ended with no
  /// evidence within its wait (compaction-path/p2 A): what it held goes
  /// in.
  void _notSeen(AgentMovedEvent event) {
    if (event.move is! m.CompactionLate) return;
    final before = {for (final it in event.before.compactions) it.id: it};
    for (final it in event.moved.record.compactions) {
      if (it.cause == m.CompactionFor.member &&
          it.phase == m.CompactionPhase.skipped &&
          (before[it.id]?.open ?? false)) {
        _logLine(
          'chat ${event.chatId}\'s compaction wasn\'t seen: no compaction '
          'line or context drop within its wait; what it held goes in',
        );
      }
    }
  }

  /// Keeps [write] as compaction [key]'s, while it runs.
  void _track((int, int) key, Future<void> write) {
    _writing[key] = write;
    unawaited(
      write.whenComplete(() {
        if (identical(_writing[key], write)) _writing.remove(key);
      }),
    );
  }

  /// Chat [chatId]'s `/compact`, its record's compaction [id], didn't go
  /// in for [error]: told once its row went back.
  Future<void> _failed(int chatId, int? id, Object error) async {
    if (id != null) await _writing[(chatId, id)];
    _logLine('could not compact chat $chatId: $error');
  }

  /// Writes [row] as it is now.
  Future<void> _keep(Compaction row) async {
    try {
      await log.write(row);
    } on Object catch (error) {
      _logLine('could not keep chat ${row.chatId}\'s compaction: $error');
    }
  }

  /// Forgets [row], a `/compact` that didn't go in: it names no line. The
  /// idle rule's drops its stretch.
  Future<void> _forget(Compaction row, {required bool idle}) async {
    try {
      await log.forget(row);
    } on Object catch (error) {
      _logLine('could not forget chat ${row.chatId}\'s compaction: $error');
    }
    final from = _ran[row.chatId];
    if (idle && from != null) await _dropped(row.chatId, from);
  }

  /// Puts on chat [chatId]'s row since when a `/compact` that went in is
  /// under way, whatever its cause, the oldest open, or that none is (S50),
  /// as its record has it: once it's handed to hc, past its second look,
  /// or hc took it.
  void _showOn(int chatId) {
    DateTime? since;
    for (final it in agents.recordOf(chatId)?.compactions ?? const []) {
      final typed = it.typedAt;
      final handed =
          it.phase == m.CompactionPhase.typed ||
          _handed[(chatId, it.id)]?.state == CompactionState.done;
      if (!it.open || typed == null || !handed) continue;
      if (since == null || typed.isBefore(since)) since = typed;
    }
    if (list.rowOf(chatId)?.compactingSince != since) {
      list.compactingFrom(chatId, since);
    }
  }

  /// Whether the idle rule holds for chat [chatId] idle since [from]
  /// (§22): it has a live agent to take `/compact`, it is still the row's
  /// last turn's end, its rule is on, and its context is over [threshold].
  bool _idleHolds(int chatId, DateTime from) {
    final row = list.rowOf(chatId);
    final tokens = row?.contextTokens;
    return (agents.agentOf(chatId)?.live ?? false) &&
        row != null &&
        row.lastTurnEndedAt == from &&
        row.autoCompact == true &&
        tokens != null &&
        tokens > threshold;
  }

  /// Whether the idle rule is due for chat [chatId]'s idle stretch since
  /// [from]: it holds, and the stretch had no idle compaction yet, as the
  /// records tell after a restart too.
  bool _idleDue(int chatId, DateTime from) =>
      _idleHolds(chatId, from) &&
      _ran[chatId] != from &&
      !log.idleSince(chatId, from);

  /// Times chat [chatId]'s idle rule from its last turn's end, when it
  /// applies, or stops its timer.
  void _arm(int chatId) {
    final from = list.rowOf(chatId)?.lastTurnEndedAt;
    final applies = from != null && _idleDue(chatId, from);
    final timed = _timers[chatId];
    if (!applies) {
      timed?.timer.cancel();
      _timers.remove(chatId);
      list.setCompactsAt(chatId, null);
      return;
    }
    if (timed == null || timed.from != from) {
      timed?.timer.cancel();
      // An overdue one, as after a restart, fires at once.
      _timers[chatId] = (
        timer: Timer(from.add(idleAfter).difference(_now()), () {
          _timers.remove(chatId);
          // Its stretch had its turn first: the row's change arms nothing.
          _idle(chatId, from);
          list.setCompactsAt(chatId, null);
        }),
        from: from,
      );
    }
    // The row tells when, as the rule will (§22), while its agent rests:
    // a turn under way drops the rule's attempt, and its end times it
    // again (S152).
    list.setCompactsAt(
      chatId,
      _rests(chatId, from) ? from.add(idleAfter) : null,
    );
  }

  /// Whether chat [chatId]'s agent rests since its turn's end [from]
  /// (S152): its status is idle or done, and its transcripts told no line
  /// after that end, as a turn that starts again does.
  bool _rests(int chatId, DateTime from) {
    final state = agents.agentOf(chatId)?.status?.state;
    return (state == AgentState.idle || state == AgentState.done) &&
        !list.wroteAfter(chatId, from);
  }

  /// The idle rule's turn for chat [chatId], idle since [from]: each
  /// change of its row timed it again or stopped it, so it still applies.
  /// Its record takes it only at rest, with no compaction open, as it
  /// stands once it took what came before; else it's dropped for the
  /// stretch.
  void _idle(int chatId, DateTime from) {
    _ran[chatId] = from;
    if (!_idleHolds(chatId, from)) {
      unawaited(_dropped(chatId, from));
      return;
    }
    unawaited(() async {
      if (!await compactFor(chatId, CompactionCause.idle, byRule: true)) {
        await _dropped(chatId, from);
      }
    }());
  }

  /// Drops the idle rule's attempt in chat [chatId]'s idle stretch since
  /// [from] until the next stretch (§22), on disk first, so a restart in
  /// the stretch keeps it dropped.
  Future<void> _dropped(int chatId, DateTime from) async {
    try {
      await log.drop(chatId, from);
    } on Object catch (error) {
      _logLine('could not record chat $chatId\'s dropped compaction: $error');
    }
    _logLine('chat $chatId was not idle at its idle compaction: dropped');
  }
}
