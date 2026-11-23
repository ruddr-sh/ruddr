import 'dart:async';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import 'compactions.dart';

/// Agents follow the launch (SPEC §8.6): each live agent launched under an
/// older launch than the server's is relaunched under this one at its next
/// idle moment, in its own chat, the same session coming back with the same
/// model, effort and permission mode (AgentService.relaunch). A coordinator
/// goes once its members behind went. So does an agent whose role's file
/// now leaves out other than its launch did (S121, S124; LeftOut): a change
/// to its `skills-off` or `connectors`, Claude's `tools-off` or Codex's
/// `features-off`, never its body alone. And so does one given a role
/// after it was made (S133; AgentService.setRole), or no role, which the
/// relaunch takes; a Codex session, which keeps the instructions it
/// started with when it's resumed, then compacts once it's in, as you
/// would, so it acts on the role's from then, unless it has had no turn
/// yet. Its row says it owes that compaction (Chat.compactsForRole),
/// whichever launch took the role, a resume whose answer hc lost
/// included, so a restart compacts it too; what comes for its agent
/// waits until it went in (AgentService.followRoleCompactions).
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
///
/// A chat whose role starts its agents fresh on a skills change, and
/// whose session lacks the skills (S125; AgentService.waitsForFresh),
/// starts fresh at that same idle moment instead, by Start fresh's own
/// path (AgentService.startFreshByRole), its role's file read again
/// then; one whose role says otherwise by then, or that fails to
/// start, is typed its skills (AgentService.skillsInstead). Looked at
/// too as it starts to wait.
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
       _logLine = logLine ?? ((_) {}) {
    // What comes for an agent that owes its role's compaction waits for
    // it from here, before hc's first report, whose idle agents would
    // take what waited on disk otherwise.
    agents.followRoleCompactions();
  }

  final AgentService agents;
  final Compactor compactor;

  /// Whether a background task chat `chatId`'s live agent started still
  /// runs.
  final Future<bool> Function(int chatId) backgroundRunning;

  /// The roles the server writes, by name (Roles.written, S121): their
  /// chats are looked at once each is written, so one already idle whose
  /// role's keys changed what it leaves out relaunches then.
  final Stream<String>? rolesWritten;

  /// When each chat in a role is looked at with nothing else to wake it
  /// (S121): every minute unless given, so a hand edit of a role's file
  /// reaches its resting agents within one.
  final Stream<Object?> roleLooks;
  final void Function(String message) _logLine;

  /// The chats looked at now: one look at a time each; and those that
  /// started to wait for their fresh start meanwhile, looked at again
  /// once it ends.
  final _looking = <int>{};
  final _again = <int>{};

  /// The chats waiting for their fresh start whose wait for an idle
  /// moment was logged, once each.
  final _toldWaiting = <int>{};

  /// The chats whose role's compaction is under way ([_compactFor]).
  final _compacting = <int>{};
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
      )
      ..add(
        agents.freshesOwed.listen((chatId) {
          if (_looking.contains(chatId)) {
            _again.add(chatId);
          } else {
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

  /// Looks at each chat in [role], or in any role for none (S121), Claude's
  /// and Codex's (S124).
  void _lookInRoles(String? role) {
    for (final chat in agents.chats.values.toList()) {
      if (chat.role != null && (role == null || chat.role == role)) {
        unawaited(_consider(chat.id!));
      }
    }
  }

  /// A member back from its relaunch, its mark gone as its row says, lets
  /// its coordinator go; a chat given a role is looked at itself, and one
  /// whose launch owes its role's compaction compacts (S133). Looked at
  /// once the change is told, not within it.
  /// A deleted chat has nothing left to relaunch (S161).
  void _onChat(ChatChange change) {
    final chat = change.chat;
    if (change.gone || chat.relaunching) return;
    if (chat.takesRole != null) {
      scheduleMicrotask(() => unawaited(_consider(chat.id!)));
    }
    if (chat.compactsForRole != null) {
      scheduleMicrotask(() => _compactOwed(chat.id!));
    }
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
      _compactOwed(chatId);
      unawaited(_consider(chatId));
    }
  }

  /// Relaunches chat [chatId]'s agent if it is behind, takes a role it was
  /// given (S133, AgentService.takesRole), or its role's file leaves out
  /// other than it did (S121, AgentService.leftOutChanged), and
  /// at its idle moment, its members behind gone first; never one Pause
  /// all holds, whose resume takes the launch then (S95). Its role's file
  /// is read only at an idle moment. One waiting for its fresh start
  /// (S125) starts fresh then instead ([_startFresh]), its wait logged
  /// once.
  Future<void> _consider(int chatId) async {
    if (agents.chat(chatId)?.inPauseAll ?? false) return;
    final fresh = agents.waitsForFresh(chatId);
    if (!fresh) _toldWaiting.remove(chatId);
    final behind = agents.behind(chatId);
    if ((fresh || !behind) && !compactor.settled(chatId)) {
      if (fresh && _toldWaiting.add(chatId)) {
        _logLine('chat $chatId starts fresh at its next idle moment');
      }
      return;
    }
    if (!_looking.add(chatId)) return;
    try {
      // A fresh start takes the launch now too.
      if (fresh) return await _startFresh(chatId);
      if (!behind &&
          !agents.takesRole(chatId) &&
          !await agents.leftOutChanged(chatId)) {
        return;
      }
      if (!_ready(chatId)) {
        // Its turn ended, but a member of its team is away.
        if (compactor.settled(chatId)) {
          _logLine('chat $chatId\'s relaunch waits for its members');
        }
        return;
      }
      if (await backgroundRunning(chatId)) return;
      // Its fresh start came due meanwhile, as its role was read: it takes
      // the launch in the relaunch's place. Nothing is awaited from here to
      // the relaunch's mark, so none comes due after.
      if (agents.waitsForFresh(chatId)) return await _startFresh(chatId);
      if (await agents.relaunch(chatId, ready: () => _ready(chatId))) {
        _logLine('chat $chatId relaunched under the launch now');
      } else {
        _logLine('chat $chatId\'s relaunch waits for its next idle moment');
      }
    } on Object catch (error) {
      _logLine('could not relaunch chat $chatId: $error');
    } finally {
      _looking.remove(chatId);
      if (_again.remove(chatId)) unawaited(_consider(chatId));
    }
  }

  /// Starts chat [chatId]'s agent fresh for the skills its session lacks,
  /// as its role says, read again now, at its idle moment ([_ready]),
  /// which its mark checks again; else, when its role says otherwise
  /// now or it fails to start, its skills are typed in.
  Future<void> _startFresh(int chatId) async {
    if (await agents.startsFresh(chatId) != StartsFresh.onSkillsChange) {
      _toldWaiting.remove(chatId);
      agents.skillsInstead(chatId);
      return;
    }
    if (!_ready(chatId) || await backgroundRunning(chatId)) return;
    try {
      if (await agents.startFreshByRole(
        chatId,
        ready: () => _ready(chatId),
      )) {
        _toldWaiting.remove(chatId);
        _logLine('chat $chatId started fresh for its skills');
      }
    } on Object catch (error) {
      _toldWaiting.remove(chatId);
      agents.skillsInstead(chatId, error: error);
    }
  }

  /// Compacts chat [chatId]'s agent for its role ([_compactFor]) when its
  /// live launch owes it, unless that's under way; once it ends, again
  /// for a later launch that owes its own.
  void _compactOwed(int chatId) {
    final launch = agents.agentOf(chatId)?.id;
    if (launch == null ||
        !agents.owesRoleCompaction(chatId) ||
        !_compacting.add(chatId)) {
      return;
    }
    unawaited(
      _compactFor(chatId, launch)
          .catchError((Object error) {
            _logLine('could not compact chat $chatId for its role: $error');
          })
          .whenComplete(() {
            _compacting.remove(chatId);
            if (agents.agentOf(chatId)?.id != launch) _compactOwed(chatId);
          }),
    );
  }

  /// Compacts chat [chatId]'s Codex session, in on a role it was given
  /// (S133), once its transcripts are read: Codex resumed keeps the
  /// instructions it started with, and takes its launch's from its next
  /// compaction. Its `/compact` goes in at its idle moment, ahead of
  /// what waits for it in the database (Compactor.compactFor's `held`),
  /// which goes in after it (AgentService.roleCompacted). One that has
  /// had no turn has nothing to compact, and neither has a session whose
  /// transcripts aren't read within two minutes, logged: what waits goes
  /// in at once. One whose agent pauses or ends first owes it still, for
  /// its next launch. Each is its agent's of terminal [launch]: once
  /// another is the chat's, it's that one's to compact.
  Future<void> _compactFor(int chatId, String launch) async {
    final list = compactor.list;
    bool owes() =>
        agents.owesRoleCompaction(chatId) &&
        agents.agentOf(chatId)?.id == launch;
    if (!await compactor.until(
      () => list.transcriptsRead(chatId) || !owes(),
      timeout: const Duration(minutes: 2),
    )) {
      _logLine(
        'chat $chatId\'s transcripts weren\'t read: it doesn\'t compact for '
        'its role',
      );
      return agents.roleCompacted(chatId, launch: launch);
    }
    if (!owes()) return;
    if (list.rowOf(chatId)?.lastTurnEndedAt == null) {
      _logLine(
        'chat $chatId has had no turn: it has nothing to compact for its role',
      );
      return agents.roleCompacted(chatId, launch: launch);
    }
    _logLine('chat $chatId compacts to take its role\'s instructions');
    var again = false;
    while (true) {
      // A try that didn't go in waits for the next change.
      var skip = again;
      await compactor.until(() {
        if (skip) return skip = false;
        return !owes() ||
            (compactor.settled(chatId, held: true) && !compactor.going(chatId));
      });
      if (!owes()) return;
      if (await compactor.compactFor(
        chatId,
        CompactionCause.you,
        held: true,
      )) {
        await agents.roleCompacted(chatId, launch: launch);
        _logLine('chat $chatId\'s /compact went in for its role');
        return;
      }
      again = true;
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
