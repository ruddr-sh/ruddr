import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import 'compactions.dart';
import 'skill_lines.dart';

/// Agents follow the launch (SPEC §8.6): each live agent launched under an
/// older launch than the server's is relaunched under this one at its next
/// idle moment, in its own chat, the same session coming back with the same
/// model, effort and permission mode (AgentService.relaunch). A coordinator
/// goes once its members behind went. So does an agent whose role's file
/// now leaves out other than its launch did (S121, S124; LeftOut): a change
/// to its `skills-off` or `connectors`, Claude's `tools-off` or Codex's
/// `features-off`, never its body alone. And so does one given a role
/// after it was made (S133; AgentService.setRole), or no role, which its
/// record takes at its rest, as a pending role (S156); a Codex session,
/// which keeps the instructions it started with when it's resumed, then
/// compacts once it's in, as its record's role compaction does.
///
/// The idle moment: its turn ended, as hc says (`idle` or `done`; an
/// approval waiting is a turn hc says is `blocked`); nothing waits on it,
/// nothing held or typed going in, no pause and no compaction
/// (Compactor.settled); and nothing it started still runs, a background
/// task included, and no wake it set is pending ([backgroundRunning]): its
/// record's tasks and wakes, the one source that holds a fresh start, a
/// relaunch and a version move, read again from its transcript before
/// each look decides (S239, S452). Looked at as
/// hc reports the agent and each time it, its chat or its row in the chat
/// list changes, a turn's end among them, and again in its lane just
/// before the mark; a chat in a role, too, as the server writes the role
/// ([rolesWritten]), for one already idle at once, and at each of
/// [roleLooks], for a hand edit of its file while its agent rests, as is
/// one whose agent is behind its home (S189): Codex's permission hook,
/// which the installer adds while it rests.
///
/// A chat whose role starts its agents fresh on a skills change, and
/// whose session lacks the skills (S125; AgentService.waitsForFresh),
/// starts fresh at that same idle moment instead, by Start fresh's own
/// path (AgentService.startFreshByRole), its role's file read again
/// then; one whose role says otherwise by then, or that fails to
/// start, is typed its skills (AgentService.skillsInstead). Looked at
/// too as it starts to wait.
///
/// So does a chat that follows a tab, once that tab's latest moved
/// (S568; other-agents.md, *Models from the agent*; AgentService.offItsTab):
/// at its idle moment, as one behind the launch is, onto that latest, one
/// such chat at a time, the next once the last is back, as Opus's move
/// takes the many chats on it; looked at as its agent's list changes
/// (ModelReads.changes), and at each of [roleLooks], for a models.yaml
/// edit.
///
/// At an idle moment with nothing to relaunch, a Claude whose session
/// holds a skill of Ruddr's that changed since it loaded it is owed a line
/// saying so ([skills], S289): a relaunch resumes it with the copy it
/// loaded, which only loading the skill again replaces.
final class Relaunches {
  Relaunches({
    required this.agents,
    required this.compactor,
    Future<bool> Function(int chatId)? backgroundRunning,
    this.rolesWritten,
    Stream<Object?>? roleLooks,
    this.skills,
    void Function(String message)? logLine,
  }) : roleLooks =
           roleLooks ?? Stream<Object?>.periodic(const Duration(minutes: 1)),
       backgroundRunning =
           backgroundRunning ??
           ((chatId) async {
             await agents.readBackground(chatId);
             return agents.recordOf(chatId)?.liveTerminal?.holdsLaunch ?? false;
           }),
       _logLine = logLine ?? ((_) {});

  final AgentService agents;
  final Compactor compactor;

  /// Whether a background task chat `chatId`'s live agent started still
  /// runs, or a wake it set is pending: by default, whether its record
  /// holds one on its live terminal once its transcript was read again
  /// (S239, S452; TerminalRec.holdsLaunch).
  final Future<bool> Function(int chatId) backgroundRunning;

  /// The roles the server writes, by name (Roles.written, S121): their
  /// chats are looked at once each is written, so one already idle whose
  /// role's keys changed what it leaves out relaunches then.
  final Stream<String>? rolesWritten;

  /// When each chat in a role, and each whose agent is behind, is looked
  /// at with nothing else to wake it (S121, S189): every minute unless
  /// given, so a hand edit of a role's file, or the installer's hook in
  /// Codex's home, reaches its resting agents within one.
  final Stream<Object?> roleLooks;

  /// The lines owed to sessions whose skills changed since they loaded
  /// them (S289): each chat with nothing to relaunch is looked at for them
  /// at its idle moment; none without it.
  final SkillLines? skills;
  final void Function(String message) _logLine;

  /// The chats looked at now: one look at a time each; and those woken
  /// meanwhile, as by a role's change or a look, or that started to wait
  /// for their fresh start, looked at again once it ends: a wake is never
  /// lost to a look that read the chat before it (S474).
  final _looking = <int>{};
  final _again = <int>{};

  /// The chats waiting for their fresh start whose wait for an idle
  /// moment was logged, once each.
  final _toldWaiting = <int>{};

  /// The chat that relaunches onto its tab's latest now (S568), while it
  /// does: one at a time, so the many on one tab don't all start at once.
  int? _ontoLatest;

  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Follows the fleet from now on, each change given once the server's
  /// state is whole ([AgentService.ready], S216): hc's first report of the
  /// agents, its records squared with it, so no member reads as up to date
  /// before hc told its launch, and each change after; each chat that
  /// changes, whose coordinator a member's mark going lets go; and what
  /// else ends a turn's wait, as the compactor's does: the chat list's
  /// rows, a turn's end read from its transcript included, and the answers
  /// to what was typed. And the chats in a role: each written role's, and
  /// all of them at each of [roleLooks].
  Future<void> start() async {
    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(agents.watchFleet(), _onFleet);
    follow(agents.chatChanges, _onChat);
    follow(compactor.list.changes, (event) {
      if (event.row case final row?) unawaited(_consider(row.chatId));
    });
    follow(agents.lanesAnswered, (agentId) {
      if (agents.agents[agentId]?.chatId case final chatId?) {
        unawaited(_consider(chatId));
      }
    });
    // Its record coming to rest: the fleet tells hc's word before the
    // record hears it, so its idle moment is the record's (S168).
    follow(agents.moved, (event) {
      if (Compactor.settledIn(event.moved.record) &&
          !Compactor.settledIn(event.before)) {
        scheduleMicrotask(() => unawaited(_consider(event.chatId)));
      }
      // A member's move onto a newer version over lets its coordinator
      // go, as its relaunch's end does (S147).
      if (event.before.openVersionMove != null &&
          event.moved.record.openVersionMove == null) {
        if (agents.chat(event.chatId)?.coordinatorChatId
            case final coordinator?) {
          scheduleMicrotask(() => unawaited(_consider(coordinator)));
        }
      }
      _roleCompaction(event);
    });
    follow(agents.freshesOwed, (chatId) {
      if (_looking.contains(chatId)) {
        _again.add(chatId);
      } else {
        unawaited(_consider(chatId));
      }
    });
    if (rolesWritten case final written?) follow(written, _lookInRoles);
    follow(roleLooks, (_) => _lookInRoles(null));
    // An agent's list read anew may move a tab's latest (S568).
    if (agents.models?.reads?.changes case final changes?) {
      follow(changes, (_) => _lookInRoles(null));
    }
    try {
      await agents.ready;
    } on Object catch (error) {
      _logLine('could not look at the agents to relaunch: $error');
    }
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }

  /// Says how a Codex chat in on a role it was given compacts for it, as
  /// before (S133), as its record has it: owed by its launch once that's
  /// in, its session having had a turn; skipped as it joined when it had
  /// none; gone in once hc took its `/compact`.
  void _roleCompaction(AgentMovedEvent event) {
    final chatId = event.chatId;
    final before = {
      for (final it in event.before.compactions)
        if (it.asked(m.CompactionFor.role)) it.id: it,
    };
    for (final it in event.moved.record.compactions) {
      final was = before[it.id];
      if (was == null || !was.open) continue;
      if (event.move is m.Launched &&
          it.phase == m.CompactionPhase.owed &&
          compactor.list.rowOf(chatId)?.lastTurnEndedAt != null) {
        _logLine('chat $chatId compacts to take its role\'s instructions');
      } else if (it.phase == m.CompactionPhase.skipped &&
          event.move is! m.RoleCompactSkipped) {
        _logLine(
          'chat $chatId has had no turn: it has nothing to compact for its '
          'role',
        );
      } else if (was.phase == m.CompactionPhase.asked &&
          (it.phase == m.CompactionPhase.typed ||
              it.phase == m.CompactionPhase.compacted)) {
        _logLine('chat $chatId\'s /compact went in for its role');
      }
    }
  }

  /// Looks at each chat in [role], or in any role for none (S121), Claude's
  /// and Codex's (S124); for none, each whose agent is behind too, as one
  /// whose home gained what it reads as it starts while it rests, Codex's
  /// permission hook (S189; AgentService.behind), and each off its tab's
  /// latest (S568; AgentService.offItsTab).
  void _lookInRoles(String? role) {
    for (final chat in agents.chats.values.toList()) {
      if ((chat.role != null && (role == null || chat.role == role)) ||
          (role == null &&
              (agents.behind(chat.id!) || agents.offItsTab(chat.id!)))) {
        unawaited(_consider(chat.id!));
      }
    }
  }

  /// A member back from its relaunch, its mark gone as its record has it
  /// (S169), lets its coordinator go. Looked at once the change is told,
  /// not within it. A deleted chat has nothing left to relaunch (S161).
  void _onChat(ChatChange change) {
    final chat = change.chat;
    if (change.gone || _relaunching(chat.id!)) return;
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
  /// leaves out other than it did (S121, AgentService.leftOutChanged), as
  /// its record's relaunch, at its idle moment, its members behind gone
  /// first; never one Pause all holds, whose resume takes the launch then
  /// (S95), nor one whose record has it asked already. Its role's file
  /// is read only at an idle moment. One waiting for its fresh start
  /// (S125) starts fresh then instead ([_startFresh]), its wait logged
  /// once. One with nothing to relaunch has its skills looked at then
  /// ([_lookAtSkills], S289). One woken while it's looked at is looked at
  /// again once that look ends ([_again], S474).
  Future<void> _consider(int chatId) async {
    if (agents.rowOf(chatId)?.inPauseAll ?? false) return;
    if (agents.recordOf(chatId)?.choices.relaunch != null) return;
    final fresh = agents.waitsForFresh(chatId);
    if (!fresh) _toldWaiting.remove(chatId);
    final behind = agents.behind(chatId);
    // Off its tab's latest, it moves at its idle moment, one at a time
    // (S568), behind its launch too or not.
    final offTab = agents.offItsTab(chatId);
    if ((fresh || !behind) && !compactor.settled(chatId)) {
      if (fresh && _toldWaiting.add(chatId)) {
        _logLine('chat $chatId starts fresh at its next idle moment');
      }
      return;
    }
    if (!_looking.add(chatId)) {
      _again.add(chatId);
      return;
    }
    try {
      // A fresh start takes the launch now too.
      if (fresh) return await _startFresh(chatId);
      if (!behind && !offTab && !await agents.leftOutChanged(chatId)) {
        return await _lookAtSkills(chatId);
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
      final why = behind
          ? m.RelaunchCause.behind
          : offTab
          ? m.RelaunchCause.latest
          : m.RelaunchCause.leftOut;
      // Onto a tab's latest one at a time, its launch behind too or not:
      // the next once the last is back, as the look after it finds it
      // (S568).
      if (offTab) {
        if (_ontoLatest case final other? when other != chatId) return;
        _ontoLatest = chatId;
      }
      if (await agents.relaunch(chatId, why, now: true)) {
        _logLine(
          why == m.RelaunchCause.latest
              ? 'chat $chatId relaunched onto its tab\'s latest'
              : 'chat $chatId relaunched under the launch now',
        );
      } else if (agents.recordOf(chatId)?.openVersionMove
          case final m.VersionRec move?
          when move.phase == m.VersionPhase.asked) {
        // Its program's move takes the launch too, in the fleet's turn
        // (S147).
        _logLine(
          'chat $chatId\'s relaunch goes with its move onto ${move.target}',
        );
      } else if (agents.recordOf(chatId)?.choices.relaunch != null) {
        // What came meanwhile runs: its record relaunches it at its rest.
        _logLine('chat $chatId\'s relaunch waits for its next idle moment');
      } else {
        _logLine('chat $chatId runs nothing to relaunch now');
      }
    } on Object catch (error) {
      _logLine('could not relaunch chat $chatId: $error');
    } finally {
      _looking.remove(chatId);
      if (_again.remove(chatId)) unawaited(_consider(chatId));
      // Back, or not to come: the next off its tab goes now.
      if (_ontoLatest == chatId) {
        _ontoLatest = null;
        _lookInRoles(null);
      }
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
      if (await agents.startFreshByRole(chatId)) {
        _toldWaiting.remove(chatId);
        _logLine('chat $chatId started fresh for its skills');
      }
    } on Object catch (error) {
      _toldWaiting.remove(chatId);
      agents.skillsInstead(chatId, error: error);
    }
  }

  /// Looks at the skills chat [chatId]'s session holds ([skills], S289),
  /// at its idle moment with nothing to relaunch: its turn ended, and
  /// nothing waits on it ([Compactor.settled]). What it started may still
  /// run: the line it's owed is typed in as your notes are, which leaves
  /// its tasks running, as a relaunch would not (L348).
  Future<void> _lookAtSkills(int chatId) async {
    final skills = this.skills;
    if (skills == null || !compactor.settled(chatId)) return;
    await skills.look(chatId);
  }

  /// Whether chat [chatId]'s agent may be relaunched now, but for its
  /// background tasks: its turn ended with nothing waiting on it, and no
  /// member of its team away (AgentService.membersAway, the fleet's version
  /// moves' check too).
  bool _ready(int chatId) =>
      compactor.settled(chatId) && !agents.membersAway(chatId);

  /// Whether chat [chatId]'s agent is coming back from its relaunch, its
  /// mark in, as its record has it (S169).
  bool _relaunching(int chatId) => agents.rowOf(chatId)?.relaunching ?? false;
}
