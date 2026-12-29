import 'dart:async';

import '../generated/protocol.dart' show AgentException;
import '../server_clock.dart';
import 'agent_machine.dart' as m;
import 'agent_moves.dart' show AgentMovedEvent;
import 'agent_service.dart';
import 'agent_versions.dart';

/// Agents move onto a newer Claude Code or Codex on their own (S147;
/// agents.md, Onto a new Claude Code or Codex), as their records keep it.
///
/// Each live agent on an older version than the one installed ([versions])
/// is asked to move ([m.MoveTo]), with the time that version was found: as
/// the version is found, and as its terminal's version comes to be known.
/// Its record keeps the move for its agent's next work, which it goes ahead
/// of, at once and with whatever else its launch owes (S782;
/// [m.AgentRecord.launchesFirst]): none goes at a rest of its own, but for
/// Update all now ([updateAll]), and for one whose subscription you picked,
/// which goes with that relaunch.
///
/// Those the fleet admits one at a time ([m.StartMove]), [apart] from the
/// latest start any record holds, so the minute holds between actual
/// starts, across a restart too, and once that move's old terminal has
/// stopped. The records are the whole queue: the move whose agent's turn
/// ended first goes first, its record checking it again as it's admitted;
/// a coordinator's once no member of its team is away
/// ([AgentService.membersAway]), members first. Why not AutoResume's
/// slots: those plan each try's time ahead, where a move's minute counts
/// from the start before it.
final class VersionMoves {
  VersionMoves({
    required this.agents,
    required this.versions,
    this.apart = const Duration(minutes: 1),
    DateTime Function()? now,
    VersionTimer? timer,
    void Function(String message)? log,
  }) : _now = now ?? serverNow,
       _timer = timer ?? Timer.new,
       _log = log ?? ((_) {});

  final AgentService agents;
  final AgentVersions versions;

  /// How far apart the moves start.
  final Duration apart;

  final DateTime Function() _now;
  final VersionTimer _timer;
  final void Function(String message) _log;

  final _subscriptions = <StreamSubscription<Object?>>[];

  /// How to stop being told of the versions found.
  void Function()? _stopFinding;

  /// The admission waiting for its minute, and when it's due.
  Timer? _next;
  DateTime? _nextAt;

  /// Whether a move is being admitted now, and whether another look was
  /// asked meanwhile.
  var _admitting = false;
  var _again = false;
  var _closed = false;

  /// Whether Update all now is asking its moves: they're admitted once it
  /// asked them all, in its order.
  var _holding = false;

  /// Follows the versions installed and the agents' records, once the
  /// server's state is whole ([AgentService.ready], S216), the records
  /// squared with hc's first snapshot: what's asked already, and due, from
  /// before a restart, goes on as it stood.
  Future<void> start() async {
    if (_closed) return;
    _subscriptions.add(
      agents.followWhole<AgentMovedEvent>(agents.moved, _onMoved),
    );
    try {
      await agents.ready;
    } on AgentException catch (error) {
      _log('could not follow the agents\' versions: ${error.message}');
      return;
    }
    if (_closed) return;
    _stopFinding = versions.whenFound((_) => _askAll());
    unawaited(_askAll());
    _admit();
  }

  Future<void> close() async {
    _closed = true;
    _next?.cancel();
    _stopFinding?.call();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }

  /// Update all now (S147): every live agent on an older version is asked
  /// to move at its rest, one asked already too; those resting now
  /// go a minute apart, those mid-turn at their rest. Returns the chats
  /// resting now that move, in the order they go.
  Future<List<int>> updateAll() async {
    await agents.loaded;
    final chatIds = agents.records.keys.toList()..sort();
    _holding = true;
    try {
      for (final chatId in chatIds) {
        await _ask(chatId, now: true);
      }
    } finally {
      _holding = false;
    }
    final due = [for (final (chatId, _) in _due()) chatId];
    _admit();
    return due;
  }

  /// Chat [chatId]'s record moved: its terminal's version known or
  /// changed asks its move; and the queue is looked at again, as any
  /// record's move may make one due, end an old terminal a start waits
  /// for, or bring a coordinator's last member back.
  void _onMoved(AgentMovedEvent event) {
    final before = event.before;
    final after = event.moved.record;
    if (before.runningVersion != after.runningVersion) {
      unawaited(_ask(event.chatId));
    }
    _admit();
  }

  /// Asks each live agent on an older version to move; completes once
  /// each record took its ask, or refused it.
  Future<void> _askAll() => Future.wait([
    for (final chatId in agents.records.keys.toList()) _ask(chatId),
  ]);

  /// Asks chat [chatId]'s live agent, on an older version than the one
  /// installed, to move onto it; with [now], at its current rest. One
  /// asked for that version already is left as it is, Update all now's
  /// aside. Returns whether its record took it.
  Future<bool> _ask(int chatId, {bool now = false}) async {
    final chat = agents.chat(chatId);
    final record = agents.recordOf(chatId);
    if (chat == null || record == null || record.liveTerminal == null) {
      return false;
    }
    final target = versions.installed(chat.agentKind);
    final foundAt = versions.foundAt(chat.agentKind);
    final running = record.runningVersion;
    if (target == null ||
        foundAt == null ||
        running == null ||
        !AgentVersions.newer(target, running)) {
      return false;
    }
    final open = record.openVersionMove;
    if (open != null && open.target == target && (!now || open.now)) {
      return false;
    }
    final asked = await agents.moveTo(
      chatId,
      target,
      foundAt: foundAt,
      now: now,
    );
    return asked is m.Moved;
  }

  /// The moves due at their agents' rest now, by chat and record id: the
  /// one whose agent's turn ended first first; a coordinator's once no
  /// member of its team is away.
  List<(int, int)> _due() {
    final due = <(int, int, DateTime?)>[
      for (final MapEntry(key: chatId, value: record) in agents.records.entries)
        if (record.admissible case final it? when !agents.membersAway(chatId))
          (chatId, it.id, record.liveTerminal?.endedAt),
    ];
    due.sort((a, b) {
      final ended = (a.$3 ?? _epoch).compareTo(b.$3 ?? _epoch);
      return ended != 0 ? ended : a.$1.compareTo(b.$1);
    });
    return [for (final (chatId, id, _) in due) (chatId, id)];
  }

  static final _epoch = DateTime.utc(1970);

  /// The latest move any record holds started, with its record.
  ({m.VersionRec move, m.AgentRecord record})? _latest() {
    ({m.VersionRec move, m.AgentRecord record})? latest;
    for (final record in agents.records.values) {
      for (final it in record.versionMoves) {
        final at = it.startedAt;
        if (at != null &&
            (latest == null || at.isAfter(latest.move.startedAt!))) {
          latest = (move: it, record: record);
        }
      }
    }
    return latest;
  }

  /// Whether [move], started, still waits for its old terminal to stop:
  /// its relaunch is stopping it.
  static bool _stopping(m.VersionRec move, m.AgentRecord record) =>
      move.phase == m.VersionPhase.launched &&
      record.moves.any(
        (it) =>
            it.open &&
            it.kind == m.MoveKind.relaunch &&
            it.attempt == move.attempt &&
            it.step == m.MoveStep.stopping,
      );

  /// Admits the first move due, once [apart] has passed since the latest
  /// start and that move's old terminal has stopped; or waits for that
  /// minute, or for the stop, which a record's move tells. One admission
  /// at a time.
  void _admit() {
    if (_closed) return;
    if (_admitting || _holding) {
      _again = true;
      return;
    }
    final now = _now();
    final due = _due();
    if (due.isEmpty) return;
    if (_latest() case (:final move, :final record)) {
      if (_stopping(move, record)) return;
      final at = move.startedAt!.add(apart);
      if (now.isBefore(at)) {
        if (_nextAt != at) {
          _next?.cancel();
          _nextAt = at;
          _next = _timer(at.difference(now), () {
            _nextAt = null;
            _admit();
          });
        }
        return;
      }
    }
    _admitting = true;
    unawaited(
      _startFirst(due, now).then((started) {
        _admitting = false;
        final again = _again;
        _again = false;
        if (started || again) _admit();
      }),
    );
  }

  /// Starts the first of [due] its record admits, at [at]; returns whether
  /// one started.
  Future<bool> _startFirst(List<(int, int)> due, DateTime at) async {
    for (final (chatId, id) in due) {
      if (_closed) return false;
      try {
        final asked = await agents.startMove(chatId, id, at: at);
        if (asked is m.Moved) {
          final target = asked.record.openVersionMove?.target;
          _log('chat $chatId moves onto $target');
          return true;
        }
      } on Object catch (error) {
        _log('could not move chat $chatId: $error');
      }
    }
    return false;
  }
}
