import 'dart:async';

import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/chat_tail.dart';
import 'chat_list.dart';

/// Tells when the step an agent is on as a pause was pulled is over (S699;
/// shell.md, *A handbrake, not a button*; other-agents.md, part 4), so it
/// stops there, before the next one:
///
/// - a call it runs, a command or a subagent's run, once its result is in
///   its transcript, and with it every other call of the same message, which
///   its agent runs as one;
/// - a message it writes, once it's whole there, and the call it ends in,
///   which some agents start as they write it, once that has its result;
/// - a compaction of its own in the middle of its turn, once it's done;
/// - at once for one that thinks or waits for its model, as nothing of it is
///   kept.
///
/// What it's on is read from its transcript's calls, else from its words to
/// hc where they name each step ([AgentProgram.stepIn]), else from its
/// screen ([AgentProgram.stepOn]). It keeps no clock: its pause's one
/// deadline ends its wait (`Pauses`).
final class PauseSteps {
  PauseSteps({required this.agents, required this.list});

  final AgentService agents;
  final ChatList list;

  /// Returns once the step chat [chatId]'s agent is on is over, or once its
  /// pause no longer [waits] for it. What it's on is read again as its
  /// transcript, its words or its record move, never on a timer.
  Future<void> untilOver(int chatId, {required bool Function() waits}) async {
    // A message of its own came whole since: one its screen still shows is
    // that one, drawn a moment longer.
    var landed = false;
    // It writes a message whose words its screen alone holds: its transcript
    // takes it once it's whole, with the call it ends in, and as Claude
    // writes that call its working row is back, as while it thinks.
    var writes = false;
    var moved = Completer<void>();
    void wake() {
      if (!moved.isCompleted) moved.complete();
    }

    final follows = <StreamSubscription<Object?>>[
      list.tailEvents.listen((told) {
        if (told.chatId != chatId) return;
        if (told.event case TailItems(
          :final items,
        ) when items.any(_isMessage)) {
          landed = true;
        }
        wake();
      }, onDone: wake),
      agents.moved.listen((event) {
        if (event.chatId == chatId) wake();
      }, onDone: wake),
      agents.watchFleet().listen((event) {
        if (event.agent?.chatId == chatId) wake();
      }, onDone: wake),
    ];
    try {
      while (waits()) {
        moved = Completer<void>();
        // What its agent wrote by now is read first: its call's line, its
        // result, its words.
        await list.readToEnd(chatId);
        final step = await _stepOf(chatId);
        final over = switch (step) {
          AgentStep.none => landed || !writes || !_works(chatId),
          AgentStep.message => landed,
          AgentStep.call || AgentStep.compaction => false,
        };
        if (over) return;
        writes =
            step == AgentStep.message || (writes && step == AgentStep.none);
        if (waits()) await moved.future;
      }
    } finally {
      for (final follow in follows) {
        unawaited(follow.cancel());
      }
    }
  }

  /// What chat [chatId]'s agent is on now.
  Future<AgentStep> _stepOf(int chatId) async {
    final agent = agents.agentOf(chatId);
    final status = agent?.status;
    // hc hasn't told: nothing says its step is over.
    if (agent == null || status == null) return AgentStep.call;
    // What it asks of you holds the call it's about.
    if (status.state == AgentState.blocked) return AgentStep.call;
    if (list.runsCall(chatId)) return AgentStep.call;
    if (status.state != AgentState.working) return AgentStep.none;
    final program = programOf(agent.kind);
    if (program == null) return AgentStep.none;
    return program.stepIn(status.message) ??
        program.stepOn((await agents.screen(agent.id)).text);
  }

  /// Whether hc says chat [chatId]'s agent works.
  bool _works(int chatId) =>
      agents.agentOf(chatId)?.status?.state == AgentState.working;

  static bool _isMessage(ChatItem item) =>
      item.kind == ChatItemKind.assistantText ||
      item.kind == ChatItemKind.progressNote;
}
