import 'dart:async';

import '../agents/agent_machine.dart' show Asker;
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import 'compactions.dart';

/// Your picks of what a chat's agent runs on, typed into its session as you
/// would type them (S85; picker.md, When a pick applies and The pick is
/// typed, p9 D; docs/probes/s85-probe.txt, the second probe). A live
/// agent's pick is its record's (S156): pending until it rests, as a
/// relaunch is, and no pause of yours under way, which takes it at its
/// resume instead. Then:
///
/// 1. its record compacts it, so the switch re-reads no long history (the
///    owner, 2026-11-13), unless its session has had no turn, which Claude
///    refuses ("Not enough messages to compact."), or its compaction switch
///    is off (compaction-path/p3 A); its commands wait for that
///    compaction's one end, done, not seen within its limit, or failed
///    (compaction.md, One path);
/// 2. at its rest again, so a message that went in meanwhile has its whole
///    turn first, its record's pick move types the agent's own commands
///    back to back, what comes for it meanwhile held: Claude's
///    `/model <id>`, then `/effort <level>`, each only when it differs, its
///    "Switch model?" or "Change effort level?" answered with Enter, its
///    first choice; Codex's one `/model <id> --reasoning=<level>`, for its
///    session only ([_type]);
/// 3. the agent took it once its session names the pick (its status line,
///    Claude's; its thread settings, Codex's), within [takeWithin] of each
///    command: its line says it there. One it refuses, in its own words on
///    its screen, changes nothing, and the pick goes: you pick again.
///
/// The newest choice wins: one you make while a pick goes in waits for that
/// one's command under way to answer, then goes in at the next rest.
final class Picks {
  Picks({
    required this.agents,
    required this.compactor,
    this.takeWithin = const Duration(seconds: 15),
    this.screenEvery = const Duration(milliseconds: 250),
    void Function(String message)? logLine,
  }) : _logLine = logLine ?? ((_) {}) {
    // It compacts first only once its session has had a turn (step 1), as
    // its list tells the record (ChatList).
    agents.typePick = _type;
  }

  final AgentService agents;
  final Compactor compactor;

  /// How long the agent has to name what it runs on after each command.
  final Duration takeWithin;

  /// How often the agent's screen is read for its question while a command
  /// goes in.
  final Duration screenEvery;

  final void Function(String message) _logLine;

  /// Has chat [chatId]'s agent run on [model], by its name in its agent's
  /// list, at [effort] (AgentService.pick), typed in at its rest. Returns
  /// once its row says the pick waiting, or none for one of what it runs
  /// on; its agent takes it after.
  ///
  /// Throws what AgentService.pick throws. [by] asked it: you, or its
  /// coordinator's agent, for its log.
  Future<void> pick(
    int chatId, {
    required String model,
    required String effort,
    Asker by = Asker.you,
  }) => agents.pick(chatId, model: model, effort: effort, by: by);

  /// Types [pick] into [terminal], chat [chatId]'s agent, as its record's
  /// pick move asks: whether its agent took it, null when it didn't go in,
  /// with why.
  Future<({bool? taken, String why})> _type(
    int chatId,
    String terminal,
    RunsOn pick,
  ) async {
    final choice = (model: pick.model, effort: pick.effort);
    try {
      final typed = agents.chat(chatId)?.agentKind == AgentKind.codex
          ? await _codex(chatId, terminal, choice)
          : await _claude(chatId, terminal, choice);
      return switch (typed) {
        _Typed.took => (taken: true, why: 'its session names it'),
        _Typed.refused => (
          taken: false,
          why: 'its session named no ${pick.model} · ${pick.effort}',
        ),
        _Typed.notTyped => (taken: null, why: 'hc took none of its commands'),
      };
    } on Object catch (error) {
      _logLine('could not type chat $chatId\'s pick: $error');
      return (taken: null, why: '$error');
    }
  }

  bool _live(int chatId) => agents.agentOf(chatId)?.live ?? false;

  /// Whether you picked again since [pick] began to go into chat
  /// [chatId]'s agent: the newest choice wins, at its next rest.
  bool _overtaken(int chatId, ({String model, String effort}) pick) =>
      agents.pickWaiting(chatId) != pick;

  /// Claude's `/model`, then its `/effort`, each when it differs from what
  /// the session names.
  Future<_Typed> _claude(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
  ) async {
    if (!agents.runsOnModel(chatId, pick.model)) {
      final model = await _command(
        chatId,
        agentId,
        pick,
        '/model ${pick.model}',
        took: () => agents.runsOnModel(chatId, pick.model),
      );
      if (model != _Typed.took) return model;
    }
    if (agents.runsOnPick(chatId, pick)) return _Typed.took;
    return _command(
      chatId,
      agentId,
      pick,
      '/effort ${pick.effort}',
      took: () => agents.runsOnPick(chatId, pick),
    );
  }

  /// Codex's `/model` with the pick as its arguments, for its session only.
  Future<_Typed> _codex(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
  ) => _command(
    chatId,
    agentId,
    pick,
    '/model ${pick.model} --reasoning=${pick.effort}',
    took: () => agents.runsOnPick(chatId, pick),
  );

  /// Types [command], of [pick], into [agentId], [chatId]'s agent, unless
  /// you picked again since, and waits until [took] says the session names
  /// what it asked, within [takeWithin], its screen read every
  /// [screenEvery] meanwhile and Claude's question about it answered with
  /// Enter. Refused for an agent that ended, or one that named nothing in
  /// time; not typed for one hc didn't take. A command typed goes on to
  /// its answer, whatever you pick meanwhile, so the next one starts from
  /// what the session names.
  Future<_Typed> _command(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
    String command, {
    required bool Function() took,
  }) async {
    if (_overtaken(chatId, pick)) return _Typed.notTyped;
    final typed = await agents.typeWhenReady(
      agentId,
      () => command,
      ready: () => _live(chatId),
    );
    if (!typed) return _Typed.notTyped;
    final waited = Stopwatch()..start();
    while (true) {
      if (took()) return _Typed.took;
      if (!_live(chatId) || waited.elapsed >= takeWithin) {
        return _Typed.refused;
      }
      try {
        final screen = await agents.screen(agentId);
        if (asksToSwitch(screen.text)) {
          await agents.pressAll(agentId, const ['enter']);
        }
      } on Object catch (error) {
        _logLine('could not read chat $chatId\'s screen for its pick: $error');
      }
      await compactor.until(took, timeout: screenEvery);
    }
  }
}

/// What became of a pick the server typed in: its agent took it, didn't,
/// or it didn't go in, as when you picked again meanwhile.
enum _Typed { took, refused, notTyped }

/// Whether [screen], an agent's, shows Claude asking to confirm a switch of
/// its model or effort (S85's second probe: "Switch model?", "Change effort
/// level?"), whose first choice, focused, says yes, at its foot: the last
/// lines, so a question answered higher up in what hc reads is none.
bool asksToSwitch(String screen) {
  final lines = screen.trimRight().split('\n');
  final foot = lines.skip(lines.length > 12 ? lines.length - 12 : 0);
  return foot.any(
    (line) =>
        line.contains('Switch model?') || line.contains('Change effort level?'),
  );
}
