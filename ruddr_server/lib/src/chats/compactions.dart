import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../agents/compaction_log.dart';
import '../generated/protocol.dart';
import '../refusals.dart';
import '../server_clock.dart';
import '../sleeps.dart';
import '../transcripts/transcript_service.dart';
import 'chat_list.dart';

export '../agents/compaction_log.dart' show CompactionLog, CompactionWrites;

/// Asks the agents' records for their compactions (SPEC §22; compaction.md,
/// One path): when you ask (Compact now), when its coordinator asks, by its
/// name (S165, rollback/p1 A; `ruddr agent compact`), and by the idle
/// rule, 50 minutes after a turn's end with a context over 150k tokens, at
/// most once per idle stretch, for each chat whose switch is on
/// (Chat.autoCompact).
///
/// Each is one ask of its chat's record, which keeps the one record of it:
/// it joins one open, goes in at the agent's rest, and ends on its proof or
/// its limit. This keeps nothing of a compaction's own: the idle rule's
/// timers, timed in memory from each row's last turn's end, which the
/// transcripts tell again after a restart, and the history the records'
/// stores write ([CompactionLog]), which its lines take their causes from.
final class Compactor {
  Compactor({
    required this.agents,
    required this.transcripts,
    required this.list,
    required this.log,
    this.idleAfter = const Duration(minutes: 50),
    this.threshold = 150000,
    this.coldAfter = const Duration(hours: 1),
    DateTime Function()? now,
    void Function(String message)? logLine,
  }) : _now = now ?? serverNow,
       _logLine = logLine ?? ((_) {}) {
    agents
      ..compactionLog = log
      ..comesBackLarge = comesBackLarge;
  }

  final AgentService agents;
  final TranscriptService transcripts;
  final ChatList list;
  final CompactionLog log;

  /// How long after a turn's end the idle rule compacts.
  final Duration idleAfter;

  /// The context, in tokens, the idle rule compacts above.
  final int threshold;

  /// How long after its last turn an agent that's brought back compacts
  /// before its first (S708; handbrake/p2 C), its context over [threshold]:
  /// that turn would read all of it again.
  final Duration coldAfter;

  final DateTime Function() _now;
  final void Function(String message) _logLine;

  /// Each chat's idle rule's timer, and the turn's end it counts from.
  final _timers = <int, ({Timer timer, DateTime from})>{};

  /// Each chat's idle stretch the rule already asked in, by the turn's end
  /// it began at.
  final _ran = <int, DateTime>{};

  final _subscriptions = <StreamSubscription<Object?>>[];
  var _closed = false;

  /// Follows the rows, the fleet and the records for the idle rule from
  /// now on, each change given once the server's state is whole
  /// ([AgentService.ready], S216), and arms each row then: an overdue rule
  /// fires on its agent as hc runs it.
  void start() {
    if (_closed) return;
    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(list.changes, (event) {
      if (event.row case final row?) _arm(row.chatId);
    });
    follow(agents.watchFleet(), (event) {
      for (final agent in [...?event.agents, ?event.agent]) {
        _arm(agent.chatId);
      }
    });
    follow(agents.moved, (event) {
      _endedFirst(event);
      _notSeen(event);
      _showOn(event.chatId);
      _arm(event.chatId);
    });
    unawaited(_armRows());
  }

  /// Arms each row once the server's state is whole.
  Future<void> _armRows() async {
    try {
      await agents.ready;
    } on Object {
      return;
    }
    if (_closed) return;
    for (final row in list.rows) {
      _showOn(row.chatId);
      _arm(row.chatId);
    }
  }

  Future<void> close() async {
    _closed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    for (final timer in _timers.values) {
      timer.timer.cancel();
    }
    _timers.clear();
  }

  /// Says so when a compaction its chat's record still owed ended with its
  /// agent, before its `/compact` went in (§22).
  void _endedFirst(AgentMovedEvent event) {
    final after = {
      for (final it in event.moved.record.compactions) it.id: it,
    };
    for (final it in event.before.compactions) {
      if (it.phase != m.CompactionPhase.owed) continue;
      if (after[it.id]?.phase == m.CompactionPhase.refused) {
        _logLine(
          'chat ${event.chatId}\'s agent ended before its /compact went in',
        );
      }
    }
  }

  /// Says so when a compaction ended with no proof within its limit
  /// (compaction-path/p2 A): its holds let go, and its callers go on.
  void _notSeen(AgentMovedEvent event) {
    for (final _ in notSeenIn(event)) {
      _logLine(
        'chat ${event.chatId}\'s compaction wasn\'t seen: no compaction '
        'line, context drop or rest after its work within its limit',
      );
    }
  }

  /// Compacts chat [chatId]'s agent for you, as its record's Compact now:
  /// at its next rest; one open takes it. One at rest with no process is
  /// started for it first (S785), and this completes once hc runs it.
  ///
  /// Throws [AgentException]: `notFound` for a chat that isn't this
  /// server's; `stopped` for one with no agent to compact, paused among
  /// them; and as [AgentService.resume] for one that didn't start.
  Future<void> compact(int chatId) => _compactNow(chatId, const m.CompactNow());

  /// Compacts member chat [chatId]'s agent at its coordinator's ask, by its
  /// name (S165, rollback/p1 A; `ruddr agent compact`), keeping [focus]: at
  /// its rest, what comes for it until then going in first, and what comes
  /// once its `/compact` is typed held behind it, in order after it (S296,
  /// R2). Claude takes its foci as `/compact`'s instructions, on one line;
  /// Codex, whose `/compact` takes no text (0.169), takes a bare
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
      case m.Moved(:final record)
          when record.restsDown && record.openMove != null:
        await agents.untilBack(chatId);
      case m.Moved() || m.Refused(kind: m.Refusal.shares):
        return;
      case m.Refused(:final reason, :final says):
        throw refusal(
          AgentErrorKind.stopped,
          'chat $chatId: $reason',
          says: says,
        );
    }
  }

  /// Whether chat [chatId]'s context is over [threshold], as its row last
  /// read it: what a pause that compacts asks.
  bool isLarge(int chatId) =>
      (list.rowOf(chatId)?.contextTokens ?? 0) > threshold;

  /// Whether chat [chatId]'s agent, brought back now, compacts before its
  /// first turn (S708): its context large ([isLarge]), and more than
  /// [coldAfter] since its last request, as its cache counts
  /// ([ChatList.lastRequestAt]), by the server's one clock (S674). A clock
  /// set back past that request counts as none: it comes back as it was.
  bool comesBackLarge(int chatId) => switch (list.lastRequestAt(chatId)) {
    final last? => isLarge(chatId) && _now().difference(last) > coldAfter,
    null => false,
  };

  /// Whether a `/compact` of chat [chatId]'s agent went in and its
  /// compaction hasn't ended, as its record has it once it took what it
  /// heard by now ([AgentService.recordHeard]; S422).
  Future<bool> going(int chatId) async {
    final record = await agents.recordHeard(chatId);
    return record?.compactions.any((it) => it.open && it.handed) ?? false;
  }

  /// Whether what comes for chat [chatId]'s agent waits behind a
  /// compaction its coordinator or its role asked (S165), as its record
  /// has it once it took what it heard by now ([AgentService.recordHeard];
  /// S422).
  Future<bool> holds(int chatId) async =>
      (await agents.recordHeard(chatId))?.holdingCompaction != null;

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
  /// [settled] reads it: its one reading of rest (ruling 8), so none sees
  /// rest while a compaction is going (compaction.md, At rest).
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

  /// Puts on chat [chatId]'s row since when a `/compact` handed to hc is
  /// under way, whatever its cause, the oldest open, or that none is (S50),
  /// as its record has it: ended, done or not seen, it no longer says so.
  void _showOn(int chatId) {
    DateTime? since;
    for (final it in agents.recordOf(chatId)?.compactions ?? const []) {
      final typed = it.typedAt;
      if (!it.open || !it.handed || typed == null) continue;
      if (since == null || typed.isBefore(since)) since = typed;
    }
    if (list.rowOf(chatId)?.compactingSince != since) {
      list.compactingFrom(chatId, since);
    }
  }

  /// Whether the idle rule holds for chat [chatId] idle since [from]
  /// (§22): it has a live agent to take `/compact`, whose record takes the
  /// rule's ask as it stands, not while it starts or comes back (L444), it
  /// is still the row's last turn's end, its rule is on, and its context is
  /// over [threshold]. The record's move that brings the agent back arms
  /// it.
  bool _idleHolds(int chatId, DateTime from) {
    final row = list.rowOf(chatId);
    final tokens = row?.contextTokens;
    return (agents.agentOf(chatId)?.live ?? false) &&
        row != null &&
        row.lastTurnEndedAt == from &&
        row.autoCompact == true &&
        tokens != null &&
        tokens > threshold &&
        agents.refusalOf(chatId, const m.IdleCompact()) == null;
  }

  /// Whether the idle rule is due for chat [chatId]'s idle stretch since
  /// [from]: it holds, and the stretch had no idle ask yet, its record's
  /// open or its history's, as they tell after a restart too.
  bool _idleDue(int chatId, DateTime from) =>
      _idleHolds(chatId, from) &&
      _ran[chatId] != from &&
      !log.idleSince(chatId, from) &&
      !(agents
              .recordOf(chatId)
              ?.compactions
              .any((it) => it.open && it.asked(m.CompactionFor.idle)) ??
          false);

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
        timer: serverTimer(from.add(idleAfter).difference(_now()), () {
          _timers.remove(chatId);
          // Its stretch had its turn first: the row's change arms nothing.
          _idle(chatId, from);
          list.setCompactsAt(chatId, null);
        }),
        from: from,
      );
    }
    // The row tells when, as the rule will (§22), while its agent rests:
    // a turn under way, and its end times it again (S152).
    list.setCompactsAt(
      chatId,
      _rests(chatId) ? from.add(idleAfter) : null,
    );
  }

  /// Whether chat [chatId]'s agent rests since its turn's end
  /// (S152): its status is idle or done, and its transcripts told no line
  /// after that end, as a turn that starts again does.
  bool _rests(int chatId) {
    final state = agents.agentOf(chatId)?.status?.state;
    return (state == AgentState.idle || state == AgentState.done) &&
        !list.wroteSinceEnd(chatId);
  }

  /// The idle rule's turn for chat [chatId], idle since [from]: each
  /// change of its row timed it again or stopped it, so it still applies.
  /// Its record takes it as an ask that waits for rest within its stretch,
  /// until the next turn starts, and never drops (compaction.md, Each
  /// compactor). Only an ask its record took spends the stretch (L444):
  /// one it refused leaves it to the move that lets it take one.
  void _idle(int chatId, DateTime from) {
    if (!_idleHolds(chatId, from)) return;
    _ran[chatId] = from;
    // A turn its transcript began since, whoever began it, ended its
    // stretch; the machine refuses one typed meanwhile too.
    if (list.wroteSinceEnd(chatId)) return;
    unawaited(() async {
      try {
        if (await agents.ask(chatId, const m.IdleCompact()) case m.Refused(
          :final reason,
        )) {
          _logLine('chat $chatId\'s idle compaction wasn\'t asked: $reason');
          if (_ran[chatId] == from) _ran.remove(chatId);
        }
      } on Object catch (error) {
        _logLine('could not ask chat $chatId\'s idle compaction: $error');
      }
    }());
  }
}

/// The compactions [event] ended with no proof within their limit
/// (compaction-path/p2 A): each one open before its [m.CompactionLate],
/// not seen after it.
Iterable<m.CompactionRec> notSeenIn(AgentMovedEvent event) {
  if (event.move is! m.CompactionLate) return const [];
  final before = {for (final it in event.before.compactions) it.id: it};
  return [
    for (final it in event.moved.record.compactions)
      if (it.phase == m.CompactionPhase.notSeen &&
          (before[it.id]?.open ?? false))
        it,
  ];
}
