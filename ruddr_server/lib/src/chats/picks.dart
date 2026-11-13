import 'dart:async';

import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import 'compactions.dart';

/// Your picks of what a chat's agent runs on, typed into its session as you
/// would type them (S85; picker.md, When a pick applies and The pick is
/// typed, p9 D; docs/probes/s85-probe.txt, the second probe). A live
/// agent's pick waits for its idle moment, as a relaunch does (Relaunches):
/// its turn ended and nothing waits on it (Compactor.settled), and no pause
/// of yours under way, which takes it at its resume instead. Then:
///
/// 1. it compacts, so the switch re-reads no long history (the owner,
///    2026-11-13), unless its session has had no turn, which Claude
///    refuses ("Not enough messages to compact."); a compaction that fails,
///    or doesn't say its end within [compactWait], holds the pick no
///    longer;
/// 2. at its idle moment again, its turn ended after all that was typed,
///    so a message that went in meanwhile has its whole turn first, the
///    agent's own commands go in back to back, what comes for it meanwhile
///    held (AgentService.holdForPick), and with no second compaction:
///    Claude's `/model <id>`, then `/effort <level>`, each only when it
///    differs, its "Switch model?" or "Change effort level?" answered with
///    Enter, its first choice; Codex's one `/model <id> --reasoning=<level>`,
///    for its session only;
/// 3. the agent took it once its session names the pick (its status line,
///    Claude's; its thread settings, Codex's), within [takeWithin] of each
///    command: its line says it there. One it refuses, in its own words on
///    its screen, changes nothing, and the pick goes: you pick again.
///
/// The newest choice wins: one you make while a pick goes in waits for that
/// one's command under way to answer, then goes in from what the session
/// names, in the same hold, so what came meanwhile waits for its last
/// command too, and only its line says it.
///
/// Looked at as you pick, and each time the chat, its row or its agent
/// changes; one look at a time each.
final class Picks {
  Picks({
    required this.agents,
    required this.compactor,
    this.compactWait = const Duration(minutes: 5),
    this.takeWithin = const Duration(seconds: 15),
    this.screenEvery = const Duration(milliseconds: 250),
    void Function(String message)? logLine,
  }) : _logLine = logLine ?? ((_) {});

  final AgentService agents;
  final Compactor compactor;

  /// How long a pick waits for the compaction it sent to end.
  final Duration compactWait;

  /// How long the agent has to name what it runs on after each command.
  final Duration takeWithin;

  /// How often the agent's screen is read for its question while a command
  /// goes in.
  final Duration screenEvery;

  final void Function(String message) _logLine;

  /// The looks at chats under way: one at a time each, which a second
  /// shares.
  final _looking = <int, Completer<void>>{};

  /// The chats looked at again once their look under way ends.
  final _again = <int>{};

  final _subscriptions = <StreamSubscription<Object?>>[];

  /// The chats whose pick compacted their agent already: its commands go in
  /// at its next idle moment with no second compaction, as after a message
  /// that went in meanwhile had its turn.
  final _compacted = <int>{};

  /// Follows the chats once their rows are read: each chat that changes,
  /// its row in the chat list, its agent in the fleet, and the answers to
  /// what was typed, as Relaunches does; a pick waiting from before a
  /// restart is looked at as the server starts.
  Future<void> start() async {
    try {
      await agents.loaded;
    } on Object {
      return;
    }
    _subscriptions
      ..add(agents.chatChanges.listen((chat) => _soon(chat.id!)))
      ..add(
        compactor.list.changes.listen((event) {
          if (event.row case final row?) _soon(row.chatId);
        }),
      )
      ..add(
        agents.watchFleet().listen((event) {
          if (event.agent?.chatId case final chatId?) _soon(chatId);
        }),
      )
      ..add(
        agents.lanesAnswered.listen((agentId) {
          if (agents.chatIdOfAgent(agentId) case final chatId?) {
            _soon(chatId);
          }
        }),
      );
    for (final chatId in agents.chats.keys.toList()) {
      _soon(chatId);
    }
  }

  Future<void> close() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
  }

  /// Has chat [chatId]'s agent run on [model], by its name in its agent's
  /// list, at [effort] (AgentService.pick), typed in now if it is at its
  /// idle moment. Returns once its row says the pick waiting, or none for
  /// one of what it runs on; its agent takes it after.
  ///
  /// Throws what AgentService.pick throws.
  Future<void> pick(
    int chatId, {
    required String model,
    required String effort,
  }) async {
    await agents.pick(chatId, model: model, effort: effort);
    _soon(chatId);
  }

  /// Looks at [chatId] once what told its change is taken in.
  void _soon(int chatId) {
    if (!agents.pickWaits(chatId)) {
      // A pick that went, its compaction with it.
      _compacted.remove(chatId);
      return;
    }
    scheduleMicrotask(() => unawaited(_consider(chatId)));
  }

  /// Takes chat [chatId]'s pick if one waits and its agent is at its idle
  /// moment. A look under way is shared, and looks again once it ends.
  Future<void> _consider(int chatId) {
    if (!agents.pickWaits(chatId)) return Future.value();
    if (_looking[chatId] case final under?) {
      _again.add(chatId);
      return under.future;
    }
    final look = Completer<void>.sync();
    _looking[chatId] = look;
    unawaited(_look(chatId, look));
    return look.future;
  }

  Future<void> _look(int chatId, Completer<void> look) async {
    try {
      if (_ready(chatId)) await _take(chatId);
    } on Object catch (error) {
      _logLine('could not take chat $chatId\'s pick: $error');
    } finally {
      if (_again.remove(chatId) && agents.pickWaits(chatId)) {
        unawaited(_look(chatId, look));
      } else {
        _looking.remove(chatId);
        look.complete();
      }
    }
  }

  /// Whether chat [chatId]'s agent is at its idle moment for its pick: its
  /// turn ended with nothing waiting on it, no pause of yours under way, as
  /// its row says from the request on (§21), and its row has read its
  /// transcripts, which tell whether it had a turn to compact.
  bool _ready(int chatId) =>
      compactor.settled(chatId) &&
      !(compactor.list.rowOf(chatId)?.pausing ?? false) &&
      compactor.list.transcriptsRead(chatId);

  bool _live(int chatId) => agents.agentOf(chatId)?.live ?? false;

  Future<void> _take(int chatId) async {
    // 1. Its compaction, once, unless its session has had no turn to
    // compact.
    if (!_compacted.contains(chatId) &&
        compactor.list.rowOf(chatId)?.lastTurnEndedAt != null &&
        await compactor.compactFor(chatId, CompactionCause.you)) {
      _compacted.add(chatId);
      final ended = await _until(
        () =>
            !_live(chatId) ||
            compactor.list.rowOf(chatId)?.compactingSince == null,
        timeout: compactWait,
      );
      if (!ended) {
        _logLine(
          'chat $chatId\'s compaction didn\'t end in time: its pick goes on',
        );
      }
    }
    // 2. Its commands, at its idle moment still, by the lane's rule: its
    // turn ended after all that was typed. A message that went in meanwhile
    // has its turn first, and the pick waits for its end, its next look.
    var pick = agents.pickWaiting(chatId);
    final agent = agents.agentOf(chatId);
    if (pick == null || agent == null || !agent.live) return;
    if (!_ready(chatId)) return;
    // What comes meanwhile waits until the newest pick's last command has
    // gone in: one you make while a pick goes in follows it in the same
    // hold, from what the session names then, so no turn runs on half a
    // pick.
    agents.holdForPick(chatId, holding: true);
    _Typed typed;
    try {
      while (true) {
        typed = agents.chat(chatId)?.agentKind == AgentKind.codex
            ? await _codex(chatId, agent.id, pick!)
            : await _claude(chatId, agent.id, pick!);
        if (typed == _Typed.took && _overtaken(chatId, pick)) {
          typed = _Typed.overtaken;
        }
        if (typed != _Typed.overtaken) break;
        pick = agents.pickWaiting(chatId);
        if (pick == null) return;
      }
    } finally {
      agents.holdForPick(chatId, holding: false);
    }
    // 3. Its line, where it took.
    _compacted.remove(chatId);
    if (typed == _Typed.took) {
      await agents.pickTaken(chatId, pick);
    } else {
      await agents.pickNotTaken(chatId, pick);
    }
  }

  /// Whether you picked again since [pick] began to go into chat
  /// [chatId]'s agent: the newest choice wins.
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
  /// Enter. Refused for one hc didn't take, an agent that ended, or one
  /// that named nothing in time. A command typed goes on to its answer,
  /// whatever you pick meanwhile, so the next one starts from what the
  /// session names.
  Future<_Typed> _command(
    int chatId,
    String agentId,
    ({String model, String effort}) pick,
    String command, {
    required bool Function() took,
  }) async {
    if (_overtaken(chatId, pick)) return _Typed.overtaken;
    final typed = await agents.typeWhenReady(
      agentId,
      command,
      ready: () => _live(chatId),
    );
    if (!typed) return _Typed.refused;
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
      await _until(took, timeout: screenEvery);
    }
  }

  /// Waits until [done], or [timeout]; whether [done] came first. Asked at
  /// each change of a chat, a row, the fleet or a lane.
  Future<bool> _until(bool Function() done, {Duration? timeout}) async {
    if (done()) return true;
    final reached = Completer<bool>();
    void check(Object? _) {
      if (!reached.isCompleted && done()) reached.complete(true);
    }

    final subscriptions = [
      compactor.list.changes.listen(check),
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
}

/// What became of a pick the server typed in: its agent took it, didn't, or
/// you picked again meanwhile.
enum _Typed { took, refused, overtaken }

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
