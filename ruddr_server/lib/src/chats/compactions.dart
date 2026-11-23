import 'dart:async';
import 'dart:math' show Random;

import 'package:serverpod/serverpod.dart' show Session, Transaction;

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/adapter.dart' show typedNote;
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

/// One compaction of a chat (S165), from its ask, or its freeze when none
/// asked, to its end, kept as its row ([CompactionLog]): its state alone
/// says whether it has ended, and it holds what comes for its agent from an
/// agent's ask until then. Asked, it takes the asks that join it; frozen,
/// what it types is fixed, and nothing joins it; handing, it was, or is
/// being, handed to hc.
final class _Compaction {
  _Compaction(this.row);

  /// Its row, as it is now: written as each step decides it.
  Compaction row;

  CompactionState get state => row.state ?? CompactionState.done;

  String get key => row.key!;

  /// Each focus of the agents' asks it answers, the first first.
  List<String> get foci => row.foci ?? const [];

  /// Whether what comes for its agent waits behind it.
  bool get holds => row.holdsFrom != null;

  bool get open => state != CompactionState.done;

  /// The compaction whose completion answers it, asked while that one was
  /// frozen or handed to hc.
  _Compaction? after;

  /// When it was handed to hc, known; null before, or when a restart lost
  /// it.
  DateTime? handedAt;

  /// Its handoff's place among the readings of its chat's context and the
  /// sends; for one a restart took up as handed, the restart's. Null while
  /// not handed.
  int? sentTick;

  /// Whether hc took it.
  var taken = false;

  /// Whether hc's answer to it was lost, or a restart took it up as handed:
  /// whether it went in, only evidence tells (§21).
  var unconfirmed = false;

  /// Whether its unconfirmed send has waited the lane's settling time.
  var settleDue = false;

  /// Whether its agent worked after it was handed to hc.
  var worked = false;

  /// Whether a try of its `/compact` is under way.
  var trying = false;

  /// Whether a look at its evidence, as it settles, is under way.
  var settling = false;

  /// Whether its row was ever written, or is being written.
  var saved = false;

  /// Whether hc refused its `/compact`: it's tried again at its agent's
  /// next readiness, after it worked or once the server is back with hc,
  /// as a message hc refused is (§21).
  var refused = false;
}

/// Sends `/compact` to the agents (SPEC §22): when you ask (Compact now),
/// when an agent asks (S165; `ruddr agent compact`), and by the idle rule,
/// 50 minutes after a turn's end with a context over 150k tokens, at most
/// once per idle stretch, for each chat whose row has it on
/// (Chat.autoCompact).
///
/// It goes through the agent's lane (AgentService.typeWhenReady), and only
/// when the agent's last turn has ended and nothing waits: its status is
/// idle or done, hc has answered all the server typed into it, its own
/// queue is empty, and its transcript marked a turn's end after anything
/// the server typed. When it isn't so, yours waits for it, and the idle
/// rule's is dropped until the next idle stretch. The rule is timed in
/// memory, from each row's last turn's end, which the transcripts tell
/// again after a restart.
///
/// Each `/compact` it types is one compaction (S165), kept as its row:
/// asked, then frozen with what it types, then handed to hc, then done,
/// which alone says whether it has ended. It completes by its compaction
/// line, the context's drop between two readings after its handoff, or its
/// agent's rest after it worked on it; hc's answer settles the send only.
/// A restart takes each up as its row stood.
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

  /// Each chat's compactions, as they were made: those open, and those
  /// done that one still open was handed to hc before, which a late
  /// signal finds done. Their sends' order is their own ([_tick]).
  final _records = <int, List<_Compaction>>{};

  /// Each chat's writes of its compactions' rows, one after another.
  final _writes = <int, Future<void>>{};

  /// Each chat's last reading of its context, and its place among the
  /// readings and sends ([_tick]).
  final _readings = <int, ({int tokens, int tick})>{};

  /// The order of the readings of the chats' context and of the sends.
  var _tick = 0;

  /// The timers of the unconfirmed sends, till they settle.
  final _settles = <_Compaction, Timer>{};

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
                // Back with hc: a refused `/compact` is tried again.
                for (final record in [...?_records[agent.chatId]]) {
                  record.refused = false;
                }
                _changed(agent.chatId, seen: agent);
              }
            case FleetEventKind.added || FleetEventKind.changed:
              if (event.agent case final agent?) {
                _changed(agent.chatId, seen: agent);
              }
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
      )
      ..add(
        list.compactionLines.listen((line) => _lineAt(line.chatId, line.at)),
      )
      ..add(
        list.contextReadings.listen(
          (reading) => _read(reading.chatId, reading.tokens),
        ),
      );
    for (final row in list.rows) {
      _showOn(row.chatId);
      _changed(row.chatId);
    }
  }

  /// Takes up the compactions a stop left open (S165), as their rows stood,
  /// before the agents start: each that answers an ask, its hold put back
  /// in the agents before they type anything, its link to the compaction
  /// whose completion answers it, and an unconfirmed send's settling. Two
  /// asked fold into one. One that answers no ask was its caller's, which
  /// went with the stop: it's done.
  Future<void> restore() async {
    for (final row in log.open) {
      if (row.asks == null || row.key == null) {
        await _quietly(
          row.chatId,
          () => log.write(row.copyWith(state: CompactionState.done)),
        );
        continue;
      }
      final record = _Compaction(row)..saved = true;
      (_records[row.chatId] ??= []).add(record);
      if (row.holdsFrom case final from?) {
        agents.holdForCompaction(row.chatId, row.key!, from: from);
      }
      if (record.state == CompactionState.handing) {
        record
          ..handedAt = row.handedAt
          ..sentTick = ++_tick
          ..unconfirmed = true;
        _settleLater(row.chatId, record);
      }
    }
    for (final MapEntry(key: chatId, value: records) in _records.entries) {
      for (final record in records) {
        final after = record.row.after;
        if (after == null) continue;
        record.after = records
            .where((each) => each.key == after && each.open)
            .firstOrNull;
        if (record.after == null) {
          record.row = record.row.copyWith(after: null);
          unawaited(_save(chatId, record));
        }
      }
      final asked = [
        for (final record in records)
          if (record.state == CompactionState.asked) record,
      ];
      for (final later in asked.skip(1)) {
        _fold(chatId, asked.first, later);
      }
    }
    await Future.wait(_writes.values);
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    for (final timer in _timers.values) {
      timer.timer.cancel();
    }
    _timers.clear();
    for (final timer in _settles.values) {
      timer.cancel();
    }
    _settles.clear();
  }

  /// Compacts chat [chatId]'s agent for you: at once when its last turn
  /// has ended and nothing waits, else once that is so. The compaction
  /// asked for takes it; a frozen one, or one handed to hc whose answer
  /// hasn't come, answers it; else it's a compaction asked of its own,
  /// answered by the one under way, if any, as it completes.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no live agent.
  Future<void> compact(int chatId) async {
    await _compactable(chatId);
    if (_askedOf(chatId) case final asked?) {
      if (asked.row.asks == null) {
        asked.row = asked.row.copyWith(asks: CompactionCause.you);
        await _save(chatId, asked);
      }
    } else if (!(_records[chatId] ?? const <_Compaction>[]).any(
      (record) =>
          record.state == CompactionState.frozen ||
          (record.state == CompactionState.handing &&
              (record.sentTick == null ||
                  (!record.taken && !record.unconfirmed))),
    )) {
      await _ask(chatId, CompactionCause.you);
    }
    _changed(chatId);
  }

  /// Compacts chat [chatId]'s agent at an agent's ask (S165; `ruddr agent
  /// compact`), its own or its coordinator's, keeping [focus]: once its
  /// last turn has ended and nothing it typed waits. What comes for the
  /// agent from now waits in the database behind it
  /// (AgentService.holdForCompaction), so its own mail doesn't keep it
  /// from compacting, and goes in once it has completed. Claude takes its
  /// foci as `/compact`'s instructions, on one line; Codex, whose
  /// `/compact` takes no text (0.169), takes a bare `/compact`, then the
  /// foci as a note typed once it completed, ahead of what waited.
  ///
  /// One compaction answers every ask that comes before it ends, and no
  /// focus is lost (the coordinator, S165 r1): an ask joins the compaction
  /// asked for, adding its focus. One that comes once that one is frozen,
  /// or handed to hc, is a compaction asked of its own, linked to it, and
  /// answered as it completes: its foci go in right after, as a note
  /// ahead of its own held mail.
  ///
  /// Throws [AgentException] as [compact].
  Future<void> compactAsked(int chatId, {String focus = ''}) async {
    await _compactable(chatId);
    final kept = focus.trim();
    final asked = _askedOf(chatId);
    if (asked == null) {
      await _ask(chatId, CompactionCause.agent, focus: kept);
    } else {
      final holdsFrom =
          asked.row.holdsFrom ?? agents.holdForCompaction(chatId, asked.key);
      asked.row = asked.row.copyWith(
        cause: CompactionCause.agent,
        asks: CompactionCause.agent,
        foci: [...asked.foci, if (kept.isNotEmpty) kept],
        holdsFrom: holdsFrom,
      );
      await _save(chatId, asked);
    }
    _changed(chatId);
  }

  /// Makes chat [chatId]'s compaction asked for [asks] (S165), its row
  /// written: an agent's with [focus] and a hold from now; linked to the
  /// latest open one, frozen or handed to hc, whose completion answers it.
  Future<void> _ask(
    int chatId,
    CompactionCause asks, {
    String focus = '',
  }) async {
    final records = _records[chatId] ??= [];
    final under = records.where(
      (record) => record.open && record.state != CompactionState.asked,
    );
    final key = _newKey();
    final holds = asks == CompactionCause.agent;
    final record = _Compaction(
      Compaction(
        chatId: chatId,
        cause: asks,
        at: _now().toUtc(),
        state: CompactionState.asked,
        key: key,
        after: under.lastOrNull?.key,
        foci: [if (focus.isNotEmpty) focus],
        asks: asks,
        holdsFrom: holds ? agents.holdForCompaction(chatId, key) : null,
      ),
    )..after = under.lastOrNull;
    records.add(record);
    await _save(chatId, record);
  }

  /// A new compaction's key: 16 random hex digits, never reused.
  static String _newKey() {
    final random = Random.secure();
    return [
      for (var i = 0; i < 8; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  /// Throws [AgentException] for chat [chatId], as [compact] says, unless
  /// its agent can be compacted.
  Future<void> _compactable(int chatId) async {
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
  }

  /// Compacts chat [chatId]'s agent for [cause], as a pause does (§21): now,
  /// if its last turn has ended and nothing waits, recorded first; unless
  /// not [byTurn], once it is idle and nothing waits, as after Pause now's
  /// interruption, whose turn may mark no end; with [held], whatever
  /// waits for it in the database, which waits behind it, as for a
  /// role's compaction (S133). Returns whether `/compact` went in.
  ///
  /// It takes the compaction asked for, when there's one, and so answers
  /// its asks (S165); else it's a compaction of its own.
  Future<bool> compactFor(
    int chatId,
    CompactionCause cause, {
    bool byTurn = true,
    bool held = false,
  }) {
    if (!settled(chatId, byTurn: byTurn, held: held)) {
      return Future.value(false);
    }
    final records = _records[chatId] ??= [];
    final asked = _askedOf(chatId);
    if (asked?.trying ?? false) return Future.value(false);
    final takes = asked != null && asked.after == null;
    final record = takes ? asked : _newRecord(chatId, cause);
    if (!takes) records.add(record);
    // Its cause, before its freeze reads it, with nothing awaited between.
    record.row = record.row.copyWith(cause: cause);
    return _send(chatId, record, byTurn: byTurn, held: held || record.holds);
  }

  /// A compaction of chat [chatId] for [cause] that answers no ask (S165):
  /// the idle rule's, a pause's, a role's, a unit's or a pick's, written
  /// at its freeze.
  _Compaction _newRecord(int chatId, CompactionCause cause) => _Compaction(
    Compaction(
      chatId: chatId,
      cause: cause,
      at: _now().toUtc(),
      state: CompactionState.asked,
      key: _newKey(),
    ),
  );

  /// Whether a compaction of chat [chatId]'s agent was handed to hc and
  /// hasn't completed (S165).
  bool going(int chatId) =>
      _records[chatId]?.any(
        (record) => record.open && record.sentTick != null,
      ) ??
      false;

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

  /// Chat [chatId] changed, its agent as [seen] in the fleet's change
  /// when it came from one: each of its status's steps counts, a working
  /// told between two rests too.
  void _changed(int chatId, {AgentView? seen}) {
    if (_records[chatId] case final records? when records.isNotEmpty) {
      final agent = seen ?? agents.agentOf(chatId);
      // Taken up at a start, they wait for hc to tell their agents.
      if (agent == null && !agents.gateway.synced) {
        _arm(chatId);
        return;
      }
      if (agent == null || !agent.live) {
        if (_askedOf(chatId) != null) {
          _logLine('chat $chatId\'s agent ended before its /compact went in');
        }
        // Its terminal's end ends them all.
        for (final record in [...records]) {
          if (record.open) _close(chatId, record);
        }
      } else {
        final rests = AgentService.turnEnded(agent.status?.state);
        if (!rests) {
          for (final record in records) {
            record.refused = false;
          }
        }
        // Its agent works on the latest one handed to hc, then rests; one
        // whose handoff time a restart lost takes a drop alone (§21).
        if (_latestHanded(chatId) case final latest?
            when latest.open && latest.handedAt != null) {
          if (!rests) {
            latest.worked = true;
          } else if (latest.worked) {
            _complete(chatId, latest);
          }
        }
        // An unconfirmed send settles as the lane's does (§21), on
        // evidence only.
        for (final record in [...records]) {
          if (record.unconfirmed &&
              record.settleDue &&
              record.open &&
              !record.settling &&
              rests) {
            unawaited(_settle(chatId, record));
          }
        }
        final next =
            records
                .where(
                  (record) =>
                      record.state == CompactionState.frozen && !record.trying,
                )
                .firstOrNull ??
            switch (_askedOf(chatId)) {
              final asked?
                  when asked.after == null && !asked.trying && !asked.refused =>
                asked,
              _ => null,
            };
        if (next != null && settled(chatId, held: next.holds)) {
          unawaited(_send(chatId, next, held: next.holds));
        }
      }
    }
    _arm(chatId);
  }

  /// Chat [chatId]'s compaction asked for, at most one.
  _Compaction? _askedOf(int chatId) {
    for (final record in _records[chatId] ?? const <_Compaction>[]) {
      if (record.state == CompactionState.asked) return record;
    }
    return null;
  }

  /// The latest of chat [chatId]'s compactions to be handed to hc, by its
  /// last send, done or not, among those [before] takes when given.
  _Compaction? _latestHanded(
    int chatId, {
    bool Function(_Compaction record)? before,
  }) {
    _Compaction? latest;
    for (final record in _records[chatId] ?? const <_Compaction>[]) {
      final tick = record.sentTick;
      if (tick == null || !(before?.call(record) ?? true)) continue;
      if (latest == null || tick > latest.sentTick!) latest = record;
    }
    return latest;
  }

  /// Chat [chatId]'s compaction line at [at] completes the latest
  /// compaction handed to hc at or before it, if still open. One whose
  /// handoff time is unknown is never its.
  void _lineAt(int chatId, DateTime at) {
    final record = _latestHanded(
      chatId,
      before: (record) =>
          record.handedAt != null && !record.handedAt!.isAfter(at),
    );
    if (record != null && record.open) _complete(chatId, record);
  }

  /// A reading of chat [chatId]'s context of [tokens]: one below the one
  /// before it completes the latest compaction handed to hc, when both
  /// were read after its handoff, with no send between; a drop that
  /// straddles a send completes nothing, and never an earlier one.
  void _read(int chatId, int tokens) {
    final tick = ++_tick;
    final before = _readings[chatId];
    _readings[chatId] = (tokens: tokens, tick: tick);
    if (before == null || tokens >= before.tokens) return;
    final record = _latestHanded(chatId);
    if (record != null && record.open && before.tick > record.sentTick!) {
      _complete(chatId, record);
    }
  }

  /// Settles chat [chatId]'s unconfirmed [record] (§21), its agent at rest
  /// once the lane's settling time has passed: the transcript holding a
  /// compaction line after its known handoff completes it; with no
  /// evidence it's asked for again, and typed again.
  Future<void> _settle(int chatId, _Compaction record) async {
    record.settling = true;
    try {
      var evidence = false;
      if (record.handedAt case final handed?) {
        try {
          final page = await transcripts.page(chatId);
          evidence = page.items.any(
            (item) =>
                item.kind == ChatItemKind.compaction &&
                !item.at.isBefore(handed),
          );
        } on Object catch (error) {
          _logLine(
            'could not read chat $chatId\'s transcript to settle: '
            '$error',
          );
        }
      }
      if (!record.open) return;
      if (evidence) {
        _complete(chatId, record);
      } else {
        _unfreeze(chatId, record);
      }
    } finally {
      record.settling = false;
    }
    _changed(chatId);
  }

  /// Times chat [chatId]'s unconfirmed [record]'s settling, the lane's
  /// time from now (§21).
  void _settleLater(int chatId, _Compaction record) {
    _settles.remove(record)?.cancel();
    _settles[record] = Timer(agents.settleAfter, () {
      _settles.remove(record);
      record.settleDue = true;
      _changed(chatId);
    });
  }

  /// Chat [chatId]'s [record] goes back to asked, unfrozen, as hc refused
  /// it or its unconfirmed send settled with no evidence: what it fixed
  /// clears, its asks, foci and hold stay, and the compaction asked for
  /// meanwhile folds into it, so one stays asked. One that answers no ask
  /// goes, its row forgotten.
  void _unfreeze(int chatId, _Compaction record) {
    if (!record.open) return;
    _settles.remove(record)?.cancel();
    final asks = record.row.asks;
    if (asks == null) {
      _forget(chatId, record);
      return;
    }
    record
      ..row = record.row.copyWith(
        state: CompactionState.asked,
        cause: asks,
        at: _now().toUtc(),
        command: null,
        typed: null,
        handedAt: null,
      )
      ..handedAt = null
      ..sentTick = null
      ..taken = false
      ..unconfirmed = false
      ..settleDue = false
      ..worked = false;
    final other = [
      for (final each in _records[chatId] ?? const <_Compaction>[])
        if (!identical(each, record) && each.state == CompactionState.asked)
          each,
    ];
    if (other.isEmpty) {
      unawaited(_save(chatId, record));
    } else {
      for (final later in other) {
        _fold(chatId, record, later);
      }
    }
    _showOn(chatId);
  }

  /// Folds chat [chatId]'s asked [later] into its asked [earlier] (S165),
  /// in one transaction: its foci after the earlier's, in order, its hold
  /// joined from the lower seq, an agent's ask over yours, and its row
  /// closed as merged.
  void _fold(int chatId, _Compaction earlier, _Compaction later) {
    final agent =
        earlier.row.asks == CompactionCause.agent ||
        later.row.asks == CompactionCause.agent;
    final holdsFrom = agents.foldHold(
      chatId,
      into: earlier.key,
      from: later.key,
    );
    earlier.row = earlier.row.copyWith(
      foci: [...earlier.foci, ...later.foci],
      holdsFrom: holdsFrom,
      asks: agent ? CompactionCause.agent : earlier.row.asks,
      cause: agent ? CompactionCause.agent : earlier.row.cause,
    );
    later.row = later.row.copyWith(state: CompactionState.done);
    later.after = null;
    _records[chatId]?.remove(later);
    _persist(chatId, () async {
      await _idOf(chatId, earlier);
      await _idOf(chatId, later);
      await log.withSession(
        (session) => session.db.transaction((transaction) async {
          await log.write(
            earlier.row,
            session: session,
            transaction: transaction,
          );
          await log.write(
            later.row,
            session: session,
            transaction: transaction,
          );
        }),
      );
    });
  }

  /// Chat [chatId]'s [record] completed, once: its row done and its notes
  /// kept first, ahead of its held mail, in one transaction, its own foci
  /// its line didn't take, then those of the compaction linked to it,
  /// which it answers; then what both held goes in.
  void _complete(int chatId, _Compaction record) {
    if (!record.open) return;
    _settles.remove(record)?.cancel();
    record.row = record.row.copyWith(state: CompactionState.done);
    final linked = [
      for (final each in _records[chatId] ?? const <_Compaction>[])
        if (identical(each.after, record) && each.open) each,
    ];
    for (final each in linked) {
      each.row = each.row.copyWith(state: CompactionState.done);
      _records[chatId]?.remove(each);
    }
    final notes = [
      ?_noteOf(record.foci.skip(record.row.typed ?? 0).toList()),
      for (final each in linked) ?_noteOf(each.foci),
    ];
    _prune(chatId);
    _showOn(chatId);
    _persist(chatId, () async {
      await _idOf(chatId, record);
      for (final each in linked) {
        await _idOf(chatId, each);
      }
      await agents.keepFirstWith(chatId, notes, (session, transaction) async {
        await log.write(
          record.row,
          session: session,
          transaction: transaction,
        );
        for (final each in linked) {
          await log.write(
            each.row,
            session: session,
            transaction: transaction,
          );
        }
      });
      for (final each in [record, ...linked]) {
        if (each.holds) agents.releaseCompaction(chatId, each.key);
      }
    });
  }

  /// Closes chat [chatId]'s [record], its agent gone: its row done, what
  /// it held let go, its foci dropped.
  void _close(int chatId, _Compaction record) {
    _settles.remove(record)?.cancel();
    record.row = record.row.copyWith(state: CompactionState.done);
    _records[chatId]?.remove(record);
    _prune(chatId);
    _showOn(chatId);
    if (record.holds) agents.releaseCompaction(chatId, record.key);
    if (record.saved) unawaited(_save(chatId, record));
  }

  /// Forgets chat [chatId]'s [record], one that answers no ask and didn't
  /// go in: its row goes, and a compaction linked to it stands alone.
  void _forget(int chatId, _Compaction record) {
    _settles.remove(record)?.cancel();
    record.row = record.row.copyWith(state: CompactionState.done);
    _records[chatId]?.remove(record);
    for (final each in _records[chatId] ?? const <_Compaction>[]) {
      if (identical(each.after, record)) {
        each
          ..after = null
          ..row = each.row.copyWith(after: null);
        unawaited(_save(chatId, each));
      }
    }
    _prune(chatId);
    _showOn(chatId);
    _persist(chatId, () async {
      if (record.row.id != null) await log.forget(record.row);
    });
  }

  /// Drops chat [chatId]'s done compactions that no open one was handed
  /// to hc before: a late signal that would find one still finds none
  /// older than it open.
  void _prune(int chatId) {
    final records = _records[chatId];
    if (records == null) return;
    int? oldestOpen;
    for (final record in records) {
      if (record.open &&
          record.sentTick != null &&
          (oldestOpen == null || record.sentTick! < oldestOpen)) {
        oldestOpen = record.sentTick;
      }
    }
    records.removeWhere(
      (record) =>
          !record.open &&
          (record.sentTick == null ||
              oldestOpen == null ||
              record.sentTick! < oldestOpen),
    );
    if (records.isEmpty) _records.remove(chatId);
  }

  /// Puts on chat [chatId]'s row since when a compaction handed to hc is
  /// under way, the oldest open, or that none is (S50).
  void _showOn(int chatId) {
    _Compaction? oldest;
    for (final record in _records[chatId] ?? const <_Compaction>[]) {
      if (record.open &&
          record.sentTick != null &&
          (oldest == null || record.sentTick! < oldest.sentTick!)) {
        oldest = record;
      }
    }
    final since = oldest == null ? null : oldest.handedAt ?? oldest.row.at;
    if (list.rowOf(chatId)?.compactingSince != since) {
      list.compactingFrom(chatId, since);
    }
  }

  /// Writes chat [chatId]'s [record]'s row as it is when its turn comes,
  /// after the chat's writes before it; the first writes it new.
  Future<void> _save(int chatId, _Compaction record) {
    record.saved = true;
    return _persist(chatId, () async {
      final row = record.row;
      if (row.id == null) {
        final saved = await log.insert(row);
        final changed = !identical(record.row, row);
        record.row = record.row.copyWith(id: saved.id);
        // What changed while it was written.
        if (changed) await log.write(record.row);
      } else {
        await log.write(row);
      }
    });
  }

  /// Gives [record] its row's id, written new if it has none yet.
  Future<void> _idOf(int chatId, _Compaction record) async {
    if (record.row.id != null) return;
    final saved = await log.insert(record.row);
    record.row = record.row.copyWith(id: saved.id);
  }

  /// Runs [write] after chat [chatId]'s writes before it, one at a time,
  /// logging what fails.
  Future<void> _persist(int chatId, Future<void> Function() write) {
    final next = (_writes[chatId] ?? Future<void>.value()).then(
      (_) => _quietly(chatId, write),
    );
    return _writes[chatId] = next;
  }

  Future<void> _quietly(int chatId, Future<void> Function() write) async {
    try {
      await write();
    } on Object catch (error) {
      _logLine('could not keep chat $chatId\'s compaction: $error');
    }
  }

  /// Whether chat [chatId]'s `/compact` takes its focus as its instructions:
  /// Claude's does; Codex's takes none.
  bool _takesFocus(int chatId) =>
      agents.agentOf(chatId)?.kind != AgentKind.codex;

  /// What goes into chat [chatId]'s agent to compact it keeping [foci]:
  /// Claude's `/compact` takes them as its instructions, on one line;
  /// Codex's takes none.
  String _compactLine(int chatId, List<String> foci) {
    final line = foci.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return line.isEmpty || !_takesFocus(chatId) ? '/compact' : '/compact $line';
  }

  /// The note [foci] go in, typed right after a `/compact` that didn't
  /// take them; none for no focus.
  static String? _noteOf(List<String> foci) => foci.isEmpty
      ? null
      : typedNote([
          'compacted as asked, to carry on from this focus:',
          for (final focus in foci) ...focus.split('\n'),
        ]);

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
    // While one is open, the rule's attempt is dropped.
    if (_records[chatId]?.any((record) => record.open) ?? false) {
      unawaited(_dropped(chatId, from));
      return;
    }
    final record = _newRecord(chatId, CompactionCause.idle);
    (_records[chatId] ??= []).add(record);
    unawaited(_send(chatId, record, idleFrom: from));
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

  /// Types chat [chatId]'s [record]'s `/compact` into its agent, if it is
  /// still ready when its turn in the lane comes: for the idle rule's, of
  /// the idle stretch since [idleFrom], while the whole rule still holds.
  ///
  /// Frozen first (S165), in one step with the first look, nothing awaited
  /// between: its cause, what it types, with Claude's foci, how many it
  /// took, and its time, which no join changes after; then written; then,
  /// at the second look, handed to hc with exactly those, its handoff time
  /// taken just before and written after. A frozen one that answers an ask
  /// and doesn't go in at the second look stays frozen, handed at a later
  /// ready with what it wrote; one that answers none goes. hc's answer
  /// settles the send only: a refusal asks for it again; a lost answer
  /// leaves it unconfirmed, to evidence or the lane's settling. The idle
  /// rule's attempt that doesn't go in, whatever stopped it, is dropped for
  /// its stretch. With [held], what waits in the database waits behind it
  /// ([settled]). Returns whether hc took it.
  Future<bool> _send(
    int chatId,
    _Compaction record, {
    DateTime? idleFrom,
    bool byTurn = true,
    bool held = false,
  }) async {
    final agent = agents.agentOf(chatId);
    final sendable =
        record.state == CompactionState.asked ||
        record.state == CompactionState.frozen;
    if (agent == null || record.trying || !sendable) {
      if (sendable && record.row.asks == null && !record.trying) {
        _forget(chatId, record);
      }
      if (idleFrom != null) await _dropped(chatId, idleFrom);
      return false;
    }
    record.trying = true;
    var written = false;
    var handed = false;
    var undone = false;
    try {
      final typed = await agents.typeWhenReady(
        agent.id,
        () => record.row.command!,
        ready: () =>
            settled(chatId, byTurn: byTurn, held: held || record.holds) &&
            (idleFrom == null || _idleHolds(chatId, idleFrom)),
        before: () async {
          if (record.state == CompactionState.asked) {
            // The freeze: in one step with the first look.
            final foci = _takesFocus(chatId)
                ? [...record.foci]
                : const <String>[];
            record.row = record.row.copyWith(
              state: CompactionState.handing,
              command: _compactLine(chatId, foci),
              typed: foci.length,
              at: _now().toUtc(),
            );
          } else {
            record.row = record.row.copyWith(state: CompactionState.handing);
          }
          written = true;
          await _save(chatId, record);
        },
        sending: () {
          handed = true;
          final at = _now().toUtc();
          record
            ..handedAt = at
            ..sentTick = ++_tick
            ..taken = false
            ..unconfirmed = false
            ..settleDue = false
            ..worked = false
            ..row = record.row.copyWith(handedAt: at);
          // Its lines read it at once; its row takes it after the send.
          log.keep(record.row);
          _showOn(chatId);
        },
        undo: () async {
          undone = true;
        },
      );
      if (typed) {
        record.taken = true;
        await _save(chatId, record);
      } else {
        if (written) _notHanded(chatId, record);
        if (idleFrom != null) await _dropped(chatId, idleFrom);
      }
      return typed;
    } on Object catch (error) {
      _logLine('could not compact chat $chatId: $error');
      if (handed && !undone) {
        // hc may have typed it: evidence tells, else the lane's settling.
        record.unconfirmed = true;
        await _save(chatId, record);
        _settleLater(chatId, record);
      } else if (handed) {
        record.refused = true;
        _unfreeze(chatId, record);
      } else if (written) {
        _notHanded(chatId, record);
      }
      if (idleFrom != null) await _dropped(chatId, idleFrom);
      return false;
    } finally {
      record.trying = false;
      if (_records[chatId]?.any(
            (each) =>
                each.state == CompactionState.frozen ||
                each.state == CompactionState.asked,
          ) ??
          false) {
        _changed(chatId);
      }
    }
  }

  /// Chat [chatId]'s frozen [record] wasn't handed to hc at its second
  /// look: one that answers an ask stays frozen, its row so, handed at a
  /// later ready with what it wrote; one that answers none goes.
  void _notHanded(int chatId, _Compaction record) {
    if (!record.open) return;
    if (record.row.asks == null) {
      _forget(chatId, record);
      return;
    }
    record.row = record.row.copyWith(state: CompactionState.frozen);
    unawaited(_save(chatId, record));
  }
}
