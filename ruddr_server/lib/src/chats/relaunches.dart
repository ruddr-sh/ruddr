import 'dart:async';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import 'compactions.dart';

/// Agents follow the launch (SPEC §8.6): each live agent launched under an
/// older launch than the server's is relaunched under this one at its next
/// idle moment, in its own chat, the same session coming back with the same
/// model, effort and permission mode (AgentService.relaunch). A coordinator
/// goes once its members behind went. So does a Claude agent whose role's
/// file now leaves out other than its launch did (S121; LeftOut): a change
/// to its `skills-off`, `tools-off` or `connectors`, never its body alone.
///
/// The idle moment: its turn ended, as hc says (`idle` or `done`; an
/// approval waiting is a turn hc says is `blocked`); nothing waits on it,
/// nothing held or typed going in, no pause and no compaction
/// (Compactor.settled); and nothing it started still runs, a background
/// task included ([backgroundRunning], TranscriptService's). Looked at as
/// hc reports the agent and each time it, its chat or its row in the chat
/// list changes, a turn's end among them, and again in its lane just
/// before the mark; a chat in a role, too, as the server writes the role
/// ([rolesWritten]), for one already idle at once, and at each of
/// [roleLooks], for a hand edit of its file while its agent rests.
final class Relaunches {
  Relaunches({
    required this.agents,
    required this.compactor,
    required this.backgroundRunning,
    this.rolesWritten,
    Stream<Object?>? roleLooks,
    void Function(String message)? logLine,
  }) : roleLooks =
           roleLooks ?? Stream<Object?>.periodic(const Duration(minutes: 1)),
       _logLine = logLine ?? ((_) {});

  final AgentService agents;
  final Compactor compactor;

  /// Whether a background task chat `chatId`'s live agent started still
  /// runs.
  final Future<bool> Function(int chatId) backgroundRunning;

  /// The roles the server writes, by name (Roles.written, S121): their
  /// chats are looked at once each is written, so one already idle whose
  /// role's three keys changed relaunches then.
  final Stream<String>? rolesWritten;

  /// When each chat in a role is looked at with nothing else to wake it
  /// (S121): every minute unless given, so a hand edit of a role's file
  /// reaches its resting agents within one.
  final Stream<Object?> roleLooks;
  final void Function(String message) _logLine;

  /// The chats looked at now: one look at a time each.
  final _looking = <int>{};
  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Follows the fleet once the chat rows are read: hc's first report of
  /// the agents, as the server starts or once hc is there, and each change
  /// after; each chat that changes, whose coordinator a member's mark going
  /// lets go; and what else ends a turn's wait, as the compactor's does: the
  /// chat list's rows, a turn's end read from its transcript included, and
  /// the answers to what was typed. And the chats in a role: each written
  /// role's, and all of them at each of [roleLooks].
  Future<void> start() async {
    try {
      await agents.loaded;
    } on Object catch (error) {
      _logLine('could not look at the agents to relaunch: $error');
      return;
    }
    _subscriptions
      ..add(agents.watchFleet().listen(_onFleet))
      ..add(agents.chatChanges.listen(_onChat))
      ..add(
        compactor.list.changes.listen((event) {
          if (event.row case final row?) unawaited(_consider(row.chatId));
        }),
      )
      ..add(
        agents.lanesAnswered.listen((agentId) {
          if (agents.agents[agentId]?.chatId case final chatId?) {
            unawaited(_consider(chatId));
          }
        }),
      );
    if (rolesWritten case final written?) {
      _subscriptions.add(written.listen(_lookInRoles));
    }
    _subscriptions.add(roleLooks.listen((_) => _lookInRoles(null)));
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }

  /// Looks at each chat in [role], or in any role for none (S121): only a
  /// Claude chat's role leaves anything out.
  void _lookInRoles(String? role) {
    for (final chat in agents.chats.values.toList()) {
      if (chat.agentKind == AgentKind.claude &&
          chat.role != null &&
          (role == null || chat.role == role)) {
        unawaited(_consider(chat.id!));
      }
    }
  }

  /// A member back from its relaunch, its mark gone as its row says, lets
  /// its coordinator go. Looked at once the change is told, not within it.
  void _onChat(Chat chat) {
    if (chat.relaunching) return;
    if (chat.coordinatorChatId case final coordinator?) {
      scheduleMicrotask(() => unawaited(_consider(coordinator)));
    }
  }

  void _onFleet(FleetEvent event) {
    final chats = switch (event.kind) {
      FleetEventKind.snapshot => [
        for (final agent in event.agents ?? <AgentView>[]) agent.chatId,
      ],
      FleetEventKind.added || FleetEventKind.changed => [
        ?event.agent?.chatId,
      ],
      _ => const <int>[],
    };
    for (final chatId in chats) {
      unawaited(_consider(chatId));
    }
  }

  /// Relaunches chat [chatId]'s agent if it is behind, or its role's file
  /// leaves out other than it did (S121, AgentService.leftOutChanged), and
  /// at its idle moment, its members behind gone first; never one Pause
  /// all holds, whose resume takes the launch then (S95). Its role's file
  /// is read only at an idle moment.
  Future<void> _consider(int chatId) async {
    if (agents.chat(chatId)?.inPauseAll ?? false) return;
    final behind = agents.behind(chatId);
    if (!behind && !compactor.settled(chatId)) return;
    if (!_looking.add(chatId)) return;
    try {
      if (!behind && !await agents.leftOutChanged(chatId)) return;
      if (!_ready(chatId)) {
        // Its turn ended, but a member of its team is away.
        if (compactor.settled(chatId)) {
          _logLine('chat $chatId\'s relaunch waits for its members');
        }
        return;
      }
      if (await backgroundRunning(chatId)) return;
      if (await agents.relaunch(chatId, ready: () => _ready(chatId))) {
        _logLine('chat $chatId relaunched under the launch now');
      } else {
        _logLine('chat $chatId\'s relaunch waits for its next idle moment');
      }
    } on Object catch (error) {
      _logLine('could not relaunch chat $chatId: $error');
    } finally {
      _looking.remove(chatId);
    }
  }

  /// Whether chat [chatId]'s agent may be relaunched now, but for its
  /// background tasks: its turn ended with nothing waiting on it, and no
  /// member of its team away.
  bool _ready(int chatId) => compactor.settled(chatId) && !_membersAway(chatId);

  /// Whether a member of chat [chatId]'s team is behind or coming back
  /// from its own relaunch.
  bool _membersAway(int chatId) => agents.chats.values.any(
    (chat) =>
        chat.coordinatorChatId == chatId &&
        (chat.relaunching || agents.behind(chat.id!)),
  );
}
