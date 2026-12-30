import 'dart:async';

import '../agents/agent_machine.dart' as m;
import '../agents/agent_moves.dart' show AgentMovedEvent;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../reads_aside.dart' show CouldNot;
import 'compactions.dart';
import 'skill_lines.dart';

/// Agents follow the launch (SPEC §8.6), with their next work (S782;
/// startup.md, *The agents after a restart*): what Ruddr has for an agent at
/// rest is kept as its record's owed launch (AgentService.owe), and its
/// record launches it once work comes, ahead of that work, in its own chat,
/// the same session coming back with the same model, effort and permission
/// mode. Nothing goes at a rest of its own: nobody asked for it.
///
/// An agent owes one (AgentService.launchOwed) when:
/// - it was launched under an older launch than the server's, or its home
///   gained what it reads as it starts, Codex's permission hook (S189);
/// - its role's file now leaves out other than its launch did (S121, S124;
///   LeftOut): a change to its `skills-off` or `connectors`, Claude's
///   `tools-off` or Codex's `features-off`, never its body alone;
/// - it follows a tab whose latest moved (S568; other-agents.md, *Models
///   from the agent*);
/// - its role starts it fresh on a skills change, and its session lacks the
///   skills (S125): it starts fresh then instead.
///
/// It's looked at once its turn ended and nothing waits on it
/// (AgentRecord.rests), as hc reports the agent and each time it or its row
/// in the chat list changes, a turn's end among them; a chat in a role, too,
/// as the server writes the role ([rolesWritten]), and at each of
/// [roleLooks], for a hand edit of its file, as is one whose agent is behind;
/// and as its agent's list changes (ModelReads.changes). What it left running
/// is read as it's looked at, as its record launches nothing over it (S239).
///
/// The same look finds the skills of Ruddr's that changed since a Claude's
/// session loaded them ([skills], S289), told to it ahead of that work too:
/// a relaunch resumes it with the copy it loaded, which only loading the
/// skill again replaces.
///
/// A role given to it after it was made (S133; AgentService.setRole), or no
/// role, is yours, and goes at its rest, as its record's pending role
/// (S156): a Codex session, which keeps the instructions it started with
/// when it's resumed, then compacts once it's in, as its record's role
/// compaction does.
final class Relaunches {
  Relaunches({
    required this.agents,
    required this.compactor,
    this.rolesWritten,
    Stream<Object?>? roleLooks,
    this.skills,
    void Function(String message)? logLine,
  }) : roleLooks =
           roleLooks ?? Stream<Object?>.periodic(const Duration(minutes: 1)),
       _logLine = logLine ?? ((_) {});

  final AgentService agents;
  final Compactor compactor;

  /// The roles the server writes, by name (Roles.written, S121): their
  /// chats are looked at once each is written.
  final Stream<String>? rolesWritten;

  /// When each chat in a role, and each whose agent is behind, is looked
  /// at with nothing else to wake it (S121, S189): every minute unless
  /// given, so a hand edit of a role's file, or the installer's hook in
  /// Codex's home, is known of its resting agents within one.
  final Stream<Object?> roleLooks;

  /// The lines that tell sessions whose skills changed since they loaded
  /// them (S289); none without it.
  final SkillLines? skills;
  final void Function(String message) _logLine;

  /// The chats looked at now: one look at a time each; and those woken
  /// meanwhile, as by a role's change or a look, looked at again once it
  /// ends: a wake is never lost to a look that read the chat before it
  /// (S474).
  final _looking = <int>{};
  final _again = <int>{};

  final _subscriptions = <StreamSubscription<Object?>>[];

  /// Follows the fleet from now on, each change given once the server's
  /// state is whole ([AgentService.ready], S216): hc's first report of the
  /// agents, its records squared with it; and what else ends a turn's wait,
  /// as the compactor's does: the chat list's rows, a turn's end read from
  /// its transcript included, and the answers to what was typed. And the
  /// chats in a role: each written role's, and all of them at each of
  /// [roleLooks].
  Future<void> start() async {
    void follow<T>(Stream<T> events, void Function(T event) onEvent) =>
        _subscriptions.add(agents.followWhole<T>(events, onEvent));
    follow(agents.watchFleet(), _onFleet);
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
      if (event.moved.record.rests(m.StillRuns.untold) &&
          !event.before.rests(m.StillRuns.untold)) {
        scheduleMicrotask(() => unawaited(_consider(event.chatId)));
      }
      _launchedForWork(event);
      _roleCompaction(event);
    });
    if (rolesWritten case final written?) follow(written, _lookAgain);
    follow(roleLooks, (_) => _lookAgain(null));
    // An agent's list read anew may move a tab's latest (S568).
    if (agents.models?.reads?.changes case final changes?) {
      follow(changes, (_) => _lookAgain(null));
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

  /// Says that a chat's work brought the launch Ruddr had for it.
  void _launchedForWork(AgentMovedEvent event) {
    final owed = event.before.choices.owes;
    final open = event.moved.record.openMove;
    if (owed == null ||
        open == null ||
        event.before.openMove != null ||
        open.from is! m.Running) {
      return;
    }
    _logLine('chat ${event.chatId} launches with its work: ${owed.why}');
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
  /// latest (S568; AgentService.offItsTab), unless its record knows.
  void _lookAgain(String? role) {
    for (final chat in agents.chats.values.toList()) {
      final chatId = chat.id!;
      if (chat.role != null
          ? role == null || chat.role == role
          : role == null &&
                (agents.behind(chatId) || agents.offItsTab(chatId)) !=
                    (agents.recordOf(chatId)?.choices.owes != null)) {
        unawaited(_consider(chatId));
      }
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

  /// Looks at what Ruddr has for chat [chatId]'s agent, at rest: the launch
  /// its record owes, kept as it is now, and what it left running read for
  /// it; and the skills its session holds that changed ([skills]). Never one
  /// Pause all holds, whose resume takes the launch then (S95). One woken
  /// while it's looked at is looked at again once that look ends ([_again],
  /// S474).
  Future<void> _consider(int chatId) async {
    if (agents.rowOf(chatId)?.inPauseAll ?? false) return;
    if (!agents.rests(chatId, m.StillRuns.untold)) return;
    if (!_looking.add(chatId)) {
      _again.add(chatId);
      return;
    }
    try {
      final owed = await agents.launchOwed(chatId);
      if (await agents.owe(chatId, owed) && owed != null) {
        _logLine('chat $chatId launches with its next work: ${owed.why}');
      }
      if (agents.recordOf(chatId)?.owesLaunch ?? false) {
        await agents.readBackground(chatId);
      }
      if (agents.rests(chatId, m.StillRuns.untold)) {
        await skills?.look(chatId);
      }
    } on Object catch (error) {
      _logLine.couldNot('look at what chat $chatId owes', error);
    } finally {
      _looking.remove(chatId);
      if (_again.remove(chatId)) unawaited(_consider(chatId));
    }
  }
}
