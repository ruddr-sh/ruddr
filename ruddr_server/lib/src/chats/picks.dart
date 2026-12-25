import 'dart:async';

import '../agents/agent_machine.dart' show Asker;
import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../agents/enter_pressed.dart' show OwnKey;
import '../agents/no_effort.dart';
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
///    refuses ("Not enough messages to compact."), or none since it last
///    compacted, whoever asked for that (S695), or its compaction switch
///    is off (compaction-path/p3 A); its commands wait for that
///    compaction's one end, done, not seen within its limit, or failed
///    (compaction.md, One path);
/// 2. at its rest again, so a message that went in meanwhile has its whole
///    turn first, its record's pick move types the agent's own commands
///    back to back, what comes for it meanwhile held: Claude's
///    `/model <id>`, then `/effort <level>`, each only when it differs, its
///    "Switch model?" or "Change effort level?" answered with one Enter, its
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
  /// pick move asks, by its program's commands (AgentProgram.pickSteps):
  /// whether its agent took it, null when it didn't go in, with why.
  Future<({bool? taken, String why})> _type(
    int chatId,
    String terminal,
    RunsOn pick,
  ) async {
    final choice = (model: pick.model, effort: pick.effort);
    final program = switch (agents.chat(chatId)) {
      final chat? => programOf(chat.agentKind),
      null => null,
    };
    if (program == null) {
      return (taken: null, why: 'its agent takes no pick');
    }
    try {
      final typed = await _steps(
        chatId,
        terminal,
        choice,
        program,
      );
      return switch (typed) {
        _Typed.took => (taken: true, why: 'its session names it'),
        _Typed.refused => (
          taken: false,
          why: 'its session named no ${runsOnWords(pick.model, pick.effort)}',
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

  /// [pick]'s commands, as [program] types them, each typed once the one before took, and
  /// each that goes only [PickStep.unlessNamed] skipped while the session
  /// names what it asks: Claude's `/model`, then its `/effort`, each when it
  /// differs from what the session names; Codex's `/model` with the pick as
  /// its arguments, for its session only.
  Future<_Typed> _steps(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
    AgentProgram program,
  ) async {
    for (final step in program.pickSteps(pick)) {
      bool took() => step.modelAlone
          ? agents.runsOnModel(chatId, pick.model)
          : agents.runsOnPick(chatId, pick);
      if (step.unlessNamed && took()) continue;
      final typed = await _command(
        chatId,
        agentId,
        pick,
        step.command,
        took: took,
        asks: program.asksToSwitch,
      );
      if (typed != _Typed.took) return typed;
    }
    return _Typed.took;
  }

  /// Types [command], of [pick], into [agentId], [chatId]'s agent, unless
  /// you picked again since, and waits until [took] says the session names
  /// what it asked, within [takeWithin], its screen read every
  /// [screenEvery] meanwhile and its agent's question about it, as [asks]
  /// reads it, answered with one Enter: Claude's. A question that still
  /// shows after it proves nothing of that Enter, so none follows it until
  /// a read shows the question gone, nor does any go in while the agent is
  /// blocked, on a permission that would take it as Yes (S653). An Enter hc
  /// refused was never pressed, so it goes at the next such look (S660).
  /// Refused for an agent that ended, or one that named nothing in time; not
  /// typed for one hc didn't take, or whose answer hc lost, once its agent
  /// named nothing in that time either (S750). A command typed goes on to its
  /// answer, whatever you pick meanwhile, so the next one starts from what
  /// the session names.
  Future<_Typed> _command(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
    String command, {
    required bool Function() took,
    required bool Function(String screen) asks,
  }) async {
    if (_overtaken(chatId, pick)) return _Typed.notTyped;
    final typed = await agents.typeWhenReady(
      agentId,
      () => command,
      ready: () => _live(chatId),
    );
    if (typed == false) return _Typed.notTyped;
    final waited = Stopwatch()..start();
    var answered = false;
    while (true) {
      if (took()) return _Typed.took;
      // What an agent whose transcript the server writes keeps of its
      // session, read again, as hc tells no rest after a pick (S317).
      agents.readMirror?.call(agentId);
      if (!_live(chatId) || waited.elapsed >= takeWithin) {
        // hc's answer lost, it may never have gone in (S750).
        return typed == null ? _Typed.notTyped : _Typed.refused;
      }
      try {
        final screen = await agents.screen(agentId);
        if (!asks(screen.text)) {
          answered = false;
        } else if (!answered && !await agents.blockedNow(agentId)) {
          // Refused, nothing was pressed: it goes again at a later look.
          answered = await agents.pressOwn(agentId, 'enter') != OwnKey.refused;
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

/// Whether [screen] asks to switch, as any agent's pick asks it
/// ([AgentProgram.asksToSwitch]): Claude's "Switch model?" or "Change
/// effort level?" at its foot. By its name from before S180, as S179's
/// contract suite reads it.
bool asksToSwitch(String screen) =>
    agentPrograms.any((program) => program.asksToSwitch(screen));
