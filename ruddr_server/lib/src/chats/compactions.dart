import 'dart:async';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

/// The `/compact`s the server sent (SPEC §22, Why it ran), each recorded
/// before it goes in, so that a chat's compaction line takes its cause.
/// Kept in memory as well, for the transcripts' readers.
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
      (session) => Compaction.db.find(session, orderBy: (t) => t.at),
    );
    for (final row in rows) {
      (_byChat[row.chatId] ??= []).add(row);
    }
  }

  /// Records that the server sends chat [chatId]'s agent `/compact` now,
  /// at [at], for [cause], and returns the record.
  Future<Compaction> record(
    int chatId,
    CompactionCause cause,
    DateTime at,
  ) async {
    final row = await withSession(
      (session) => Compaction.db.insertRow(
        session,
        Compaction(chatId: chatId, cause: cause, at: at),
      ),
    );
    (_byChat[chatId] ??= []).add(row);
    return row;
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

  /// The cause of chat [chatId]'s compaction line at [at]: the newest
  /// record at or before it, within [recordFor]; null when none is.
  CompactionCause? causeAt(int chatId, DateTime at) {
    for (final row in (_byChat[chatId] ?? <Compaction>[]).reversed) {
      if (row.dropped || row.at.isAfter(at)) continue;
      return at.difference(row.at) <= recordFor ? row.cause : null;
    }
    return null;
  }
}

/// Sends `/compact` to the agents (SPEC §22): when you ask (Compact now),
/// and by the idle rule, 50 minutes after a turn's end with a context over
/// 150k tokens, at most once per idle stretch, for each chat whose row has
/// it on (Chat.autoCompact).
///
/// It goes through the agent's lane (AgentService.typeWhenReady), and only
/// when the agent's last turn has ended and nothing waits: its status is
/// idle or done, hc has answered all the server typed into it, its own
/// queue is empty, and its transcript marked a turn's end after anything
/// the server typed. When it isn't so, yours waits for it, and the idle
/// rule's is dropped until the next idle stretch. The rule is timed in
/// memory, from each row's last turn's end, which the transcripts tell
/// again after a restart.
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
       _logLine = logLine ?? ((_) {});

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

  /// The chats you asked to compact, until it goes in.
  final _asked = <int>{};

  /// The chats whose `/compact` is going in now.
  final _going = <int>{};

  /// Each chat's idle rule's timer, and the turn's end it counts from.
  final _timers = <int, ({Timer timer, DateTime from})>{};

  /// Each chat's idle stretch the rule already ran or dropped in, by the
  /// turn's end it began at.
  final _ran = <int, DateTime>{};

  final _subscriptions = <StreamSubscription<Object?>>[];

  void start() {
    _subscriptions
      ..add(
        list.changes.listen((event) {
          if (event.row case final row?) _changed(row.chatId);
        }),
      )
      ..add(
        agents.watchFleet().listen((event) {
          switch (event.kind) {
            case FleetEventKind.snapshot:
              for (final agent in event.agents ?? <AgentView>[]) {
                _changed(agent.chatId);
              }
            case FleetEventKind.added || FleetEventKind.changed:
              if (event.agent case final agent?) _changed(agent.chatId);
            default:
          }
        }),
      )
      ..add(
        agents.lanesAnswered.listen((agentId) {
          if (agents.agents[agentId]?.chatId case final chatId?) {
            _changed(chatId);
          }
        }),
      );
    for (final row in list.rows) {
      _changed(row.chatId);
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

  /// Compacts chat [chatId]'s agent for you: at once when its last turn
  /// has ended and nothing waits, else once that is so.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no live agent.
  Future<void> compact(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    if (agents.chat(chatId) == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (!(agents.agentOf(chatId)?.live ?? false)) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no agent running to compact',
      );
    }
    _asked.add(chatId);
    _changed(chatId);
  }

  /// Compacts chat [chatId]'s agent for [cause], as a pause does (§21): now,
  /// if its last turn has ended and nothing waits, recorded first; unless
  /// not [byTurn], once it is idle and nothing waits, as after Pause now's
  /// interruption, whose turn may mark no end; with [held], whatever
  /// waits for it in the database, which waits behind it, as for a
  /// role's compaction (S133). Returns whether `/compact` went in.
  Future<bool> compactFor(
    int chatId,
    CompactionCause cause, {
    bool byTurn = true,
    bool held = false,
  }) => settled(chatId, byTurn: byTurn, held: held)
      ? _send(chatId, cause, byTurn: byTurn, held: held)
      : Future.value(false);

  /// Whether a `/compact` goes into chat [chatId]'s agent now.
  bool going(int chatId) => _going.contains(chatId);

  /// Whether chat [chatId]'s agent's last turn has ended and nothing waits
  /// (§22): what `/compact` and a pause's mark wait for. Its status is idle
  /// or done; hc answered all the lane typed; Claude's own queue is empty;
  /// nothing waits for it in the database or is going in (§21), unless
  /// [held], as what waits there waits behind a role's compaction
  /// (S133); its chat
  /// isn't marked pausing, after which nothing is typed, and its pick
  /// isn't going in (S85; Picks); and, unless not
  /// [byTurn], its transcript marked a turn's end after anything the server
  /// typed, as an interrupted turn may not. With [failed], what a resume
  /// waits for (S146; AutoResume), its status may be error too, as a turn
  /// that failed leaves it, while no Allow? of its waits.
  bool settled(
    int chatId, {
    bool byTurn = true,
    bool held = false,
    bool failed = false,
  }) {
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) return false;
    if (agents.chat(chatId)?.pausing ?? true) return false;
    // Its pick goes in (S85): nothing else does meanwhile.
    if (agents.picking(chatId)) return false;
    final state = agent.status?.state;
    final rests =
        state == AgentState.idle ||
        state == AgentState.done ||
        (failed && state == AgentState.error);
    if (!rests) return false;
    if (failed && agent.pendingApprovals.isNotEmpty) return false;
    if (agents.unansweredIn(agent.id) > 0) return false;
    if (transcripts.queueEmpty(chatId) == false) return false;
    if (!held && agents.waitingCount(chatId) > 0) return false;
    if (!byTurn) return true;
    final ended = list.rowOf(chatId)?.lastTurnEndedAt;
    final typed = agents.typedAt(agent.id);
    return typed == null || (ended != null && ended.isAfter(typed));
  }

  /// Waits until [done], or [timeout]; whether [done] came first. Asked at
  /// each change of a chat, a row, the fleet or a lane: what [settled] and
  /// a row's compaction read (S85's picks; S79's units).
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

  void _changed(int chatId) {
    if (_asked.contains(chatId)) {
      if (!(agents.agentOf(chatId)?.live ?? false)) {
        _asked.remove(chatId);
        _logLine('chat $chatId\'s agent ended before its /compact went in');
      } else if (settled(chatId)) {
        unawaited(_send(chatId, CompactionCause.you));
      }
    }
    _arm(chatId);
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
  /// The whole rule is checked again just before `/compact` goes in.
  void _idle(int chatId, DateTime from) {
    _ran[chatId] = from;
    if (!settled(chatId)) {
      unawaited(_dropped(chatId, from));
      return;
    }
    unawaited(_send(chatId, CompactionCause.idle, idleFrom: from));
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

  /// Types `/compact` into chat [chatId]'s agent for [cause], recorded
  /// first, if it is still ready when its turn in the lane comes: for the
  /// idle rule's, of the idle stretch since [idleFrom], while the whole
  /// rule still holds. A Compact you asked for that didn't go in tries
  /// again once this one is done, as what made it ready meanwhile found
  /// this one going. The idle rule's attempt that doesn't go in, whatever
  /// stopped it, another Compact going among them, is dropped for its
  /// stretch. With [held], what waits in the database waits behind it
  /// ([settled]). Returns whether it went in.
  Future<bool> _send(
    int chatId,
    CompactionCause cause, {
    DateTime? idleFrom,
    bool byTurn = true,
    bool held = false,
  }) async {
    final agent = agents.agentOf(chatId);
    if (agent == null || !_going.add(chatId)) {
      if (idleFrom != null) await _dropped(chatId, idleFrom);
      return false;
    }
    Compaction? record;
    try {
      final typed = await agents.typeWhenReady(
        agent.id,
        '/compact',
        ready: () =>
            settled(chatId, byTurn: byTurn, held: held) &&
            (idleFrom == null || _idleHolds(chatId, idleFrom)),
        before: () async {
          record = await log.record(chatId, cause, _now().toUtc());
        },
        // A record stands only for a `/compact` that went in.
        undo: () async {
          if (record case final row?) await log.forget(row);
        },
      );
      // Its row says so until it ends (S50).
      if (typed) list.compactingFrom(chatId, record?.at ?? _now().toUtc());
      if (typed && cause == CompactionCause.you) _asked.remove(chatId);
      if (!typed && idleFrom != null) await _dropped(chatId, idleFrom);
      return typed;
    } on Object catch (error) {
      _logLine('could not compact chat $chatId: $error');
      if (cause == CompactionCause.you) _asked.remove(chatId);
      if (idleFrom != null) await _dropped(chatId, idleFrom);
      return false;
    } finally {
      _going.remove(chatId);
      if (_asked.contains(chatId)) _changed(chatId);
    }
  }
}
