import 'dart:async';

import '../agents/agent_machine.dart' show isSubagentTask;
import '../agents/agent_service.dart';
import '../chats/chat_list.dart';
import '../decisions/decision_service.dart';
import '../generated/protocol.dart';
import '../server_clock.dart';
import 'awake.dart';

/// What each chat's agent holds the computer awake by (S892; [AwakeFacts]), read
/// from what the server's own services hold in memory, never from hc, a
/// transcript or the disk, so it's asked at each change of theirs.
///
/// - **At work:** its turn is open, or it starts, resumes or compacts; it left
///   a command running, has a goal under way, or owes a line of Ruddr's; a
///   message is on its way to it, typed and not yet read as taken, or held
///   until it can go in; or a land of its team's is under way ([landsFor]).
///   Stopped by an interruption, as at a usage limit, only what it left running
///   counts; and while it waits for you, only a command it left running, for as
///   long as that runs (S1014): the rest waits with it.
/// - **Waiting for you:** on an Allow?, a question, a stop that needs you, or a
///   decision; a member's own only once its coordinator passed it on to you,
///   as it's that one's until then. By the latest of them, as each is its own
///   wait.
/// - **Going on by itself:** the soonest of its interruption's next try, the
///   time it asked Ruddr to wake it at ([wakeAt]), its own wakes and its
///   loop's next turn.
final class AwakeReads {
  AwakeReads({
    required this.agents,
    required this.list,
    required this.decisions,
    required this.landsFor,
    required this.wakeAt,
    required this.loopAt,
    DateTime Function()? now,
  }) : _now = now ?? serverNow;

  final AgentService agents;
  final ChatList list;
  final DecisionService decisions;

  /// The coordinators whose lands Ruddr sees to now (Units.landsFor).
  final Set<int> Function() landsFor;

  /// When a chat's agent first asked Ruddr to wake it at (Wakes.timeOf); null
  /// for none.
  final DateTime? Function(int chatId) wakeAt;

  /// When the loop of a chat's agent takes its next turn; null for none, or
  /// none known.
  final DateTime? Function(int chatId) loopAt;
  final DateTime Function() _now;

  final _subscriptions = <StreamSubscription<Object?>>[];

  /// The open decisions that wait for you, by their ids.
  final _onYou = <int, Decision>{};

  /// Since when each wait nothing dates was first seen, by its chat and its
  /// item.
  final _seen = <int, ({String item, DateTime at})>{};

  /// Has [moved] called as its services' chats, agents and decisions change;
  /// what tells of [landsFor], [wakeAt] and [loopAt] calls it itself.
  void follow(void Function() moved) {
    _subscriptions.addAll([
      list.changes.listen((_) => moved()),
      agents.moved.listen((_) => moved()),
      decisions.watch().listen((event) {
        if (event.kind == DecisionEventKind.snapshot) _onYou.clear();
        for (final row in [...?event.decisions, ?event.decision]) {
          _waitsOnYou(row) ? _onYou[row.id!] = row : _onYou.remove(row.id);
        }
        moved();
      }, onError: (Object _) {}),
    ]);
  }

  static bool _waitsOnYou(Decision row) =>
      row.state == DecisionState.waiting &&
      row.waitsOn != DecisionWaitsOn.agent &&
      row.answered == null;

  /// Each chat's, those archived left out.
  Map<int, AwakeFacts> facts() {
    final now = _now().toUtc();
    final lands = landsFor();
    final decided = <int, DateTime>{};
    for (final row in _onYou.values) {
      final since = row.waitsSince ?? row.openedAt;
      if (since == null) continue;
      final latest = decided[row.chatId];
      if (latest == null || since.isAfter(latest)) decided[row.chatId] = since;
    }
    return {
      for (final row in list.rows)
        if (row.archivedAt == null)
          row.chatId: _factsOf(
            row,
            now,
            lands: lands.contains(row.chatId),
            decided: decided[row.chatId],
          ),
    };
  }

  AwakeFacts _factsOf(
    ChatListRow row,
    DateTime now, {
    required bool lands,
    required DateTime? decided,
  }) {
    final chatId = row.chatId;
    final record = agents.recordOf(chatId);
    final live = record?.liveTerminal;
    final asked = _askedOf(row, now);
    final onYou = row.waitsOnYou == true || asked != null;
    final waits = [?asked, ?decided]..sort();
    // Paused by you, or by Pause all; at rest with no process, it's as any
    // that rests.
    final paused =
        row.inPauseAll == true ||
        (row.pausedAt != null && row.asleep != true && row.resuming != true);
    final running = live?.tasks ?? const <String>{};
    // What it goes on with by itself. Where an interruption stops it, as a
    // usage limit, that all waits with it, and its next try says until when.
    final takesUp =
        live != null &&
            (live.owesLine != null ||
                live.goalGoing ||
                record!.liveAsks.any(
                  (it) => it.isTurn && it.takenAt == null,
                )) ||
        (record?.held ?? 0) > 0;
    return (
      works:
          lands ||
          row.atWork == true ||
          row.turnOpen == true ||
          row.startingSince != null ||
          row.resuming == true ||
          row.compactingSince != null ||
          // A subagent may be what waits for you; a command never is.
          running.any((task) => !isSubagentTask(task)) ||
          !onYou && (running.isNotEmpty || row.interruption == null && takesUp),
      waits: waits.lastOrNull,
      resumes: _resumesOf(row, now, wakes: live?.wakes ?? const {}),
      paused: paused && row.pausing != true,
    );
  }

  /// Since when [row]'s agent asks something of you that isn't a decision;
  /// null for nothing.
  DateTime? _askedOf(ChatListRow row, DateTime now) {
    final chatId = row.chatId;
    final member = row.coordinatorChatId != null;
    final stop = list.stopNeedingYou(row);
    final asks = [
      for (final approval in row.pendingApprovals)
        if (!member || approval.forward != null) approval.requestedAt,
    ]..sort();
    if (asks.lastOrNull case final at?) return at;
    final item = switch (stop) {
      _ when member && row.stopForward == null => null,
      (:final item, at: _) => item,
      // Its terminal asks what no Allow? answers, as a question of its own.
      null when row.waitsOnYou == true && row.pendingApprovals.isEmpty =>
        'asks',
      null => null,
    };
    if (item == null) {
      _seen.remove(chatId);
      return null;
    }
    if (stop?.at ?? (stop == null ? row.status?.since : null)
        case final since?) {
      return since;
    }
    final seen = _seen[chatId];
    if (seen != null && seen.item == item) return seen.at;
    _seen[chatId] = (item: item, at: now);
    return now;
  }

  /// When [row]'s agent goes on by itself, the soonest that hasn't passed by
  /// more than [Awake.gap]; its own [wakes] are the times its record holds.
  DateTime? _resumesOf(
    ChatListRow row,
    DateTime now, {
    required Set<String> wakes,
  }) {
    final from = now.subtract(Awake.gap);
    final times = [
      if (row.interruption case Interruption(
        waitsForYouSince: null,
        :final resumesAt?,
      ))
        resumesAt,
      ?wakeAt(row.chatId),
      for (final wake in wakes) ?DateTime.tryParse(wake),
      ?loopAt(row.chatId),
    ].where((at) => at.isAfter(from)).toList()..sort();
    return times.firstOrNull;
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }
}
