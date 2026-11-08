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

  /// Whether chat [chatId]'s agent is ready for `/compact` now (§22): its
  /// last turn ended and nothing waits.
  bool _ready(int chatId) {
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) return false;
    final state = agent.status?.state;
    if (state != AgentState.idle && state != AgentState.done) return false;
    if (agents.unansweredIn(agent.id) > 0) return false;
    if (transcripts.queueEmpty(chatId) == false) return false;
    final ended = list.rowOf(chatId)?.lastTurnEndedAt;
    final typed = agents.typedAt(agent.id);
    return typed == null || (ended != null && ended.isAfter(typed));
  }

  void _changed(int chatId) {
    if (_asked.contains(chatId)) {
      if (!(agents.agentOf(chatId)?.live ?? false)) {
        _asked.remove(chatId);
        _logLine('chat $chatId\'s agent ended before its /compact went in');
      } else if (_ready(chatId)) {
        unawaited(_send(chatId, CompactionCause.you));
      }
    }
    _arm(chatId);
  }

  /// Whether the idle rule holds for chat [chatId] idle since [from]
  /// (§22): it is still the row's last turn's end, its rule is on, and its
  /// context is over [threshold].
  bool _idleHolds(int chatId, DateTime from) {
    final row = list.rowOf(chatId);
    final tokens = row?.contextTokens;
    return row != null &&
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
      return;
    }
    if (timed != null && timed.from == from) return;
    timed?.timer.cancel();
    // An overdue one, as after a restart, fires at once.
    _timers[chatId] = (
      timer: Timer(from.add(idleAfter).difference(_now()), () {
        _timers.remove(chatId);
        _idle(chatId, from);
      }),
      from: from,
    );
  }

  /// The idle rule's turn for chat [chatId], idle since [from]: each
  /// change of its row timed it again or stopped it, so it still applies.
  /// The whole rule is checked again just before `/compact` goes in.
  void _idle(int chatId, DateTime from) {
    _ran[chatId] = from;
    if (!_ready(chatId)) {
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
  /// stretch.
  Future<void> _send(
    int chatId,
    CompactionCause cause, {
    DateTime? idleFrom,
  }) async {
    final agent = agents.agentOf(chatId);
    if (agent == null || !_going.add(chatId)) {
      if (idleFrom != null) await _dropped(chatId, idleFrom);
      return;
    }
    Compaction? record;
    try {
      final typed = await agents.typeWhenReady(
        agent.id,
        '/compact',
        ready: () =>
            _ready(chatId) &&
            (idleFrom == null || _idleHolds(chatId, idleFrom)),
        before: () async {
          record = await log.record(chatId, cause, _now().toUtc());
        },
        // A record stands only for a `/compact` that went in.
        undo: () async {
          if (record case final row?) await log.forget(row);
        },
      );
      if (typed && cause == CompactionCause.you) _asked.remove(chatId);
      if (!typed && idleFrom != null) await _dropped(chatId, idleFrom);
    } on Object catch (error) {
      _logLine('could not compact chat $chatId: $error');
      if (cause == CompactionCause.you) _asked.remove(chatId);
      if (idleFrom != null) await _dropped(chatId, idleFrom);
    } finally {
      _going.remove(chatId);
      if (_asked.contains(chatId)) _changed(chatId);
    }
  }
}
