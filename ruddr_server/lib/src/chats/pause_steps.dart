import 'dart:async';

import '../agents/agent_programs.dart';
import '../agents/agent_service.dart';
import '../generated/protocol.dart';
import '../transcripts/chat_tail.dart';
import 'chat_list.dart';

/// An agent's screen, and the message its turn began with, where its
/// program needs it to read the one (AgentProgram.askedOnScreen).
typedef _Screen = ({String text, String? asked});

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
///
/// Nothing of its step is told before its transcript is followed
/// ([ChatList.hasTail]; S768): a server that starts again asks its step at
/// hc's first word, before that, and a screen shows one in a command as it
/// shows one that thinks.
final class PauseSteps {
  PauseSteps({required this.agents, required this.list});

  final AgentService agents;
  final ChatList list;

  /// Returns once the step chat [chatId]'s agent is on is over, or once its
  /// pause no longer [waits] for it.
  Future<void> untilOver(
    int chatId, {
    required bool Function() waits,
  }) async {
    await _untilFollowed(chatId, waits: waits);
    await _until(chatId, waits: waits, over: () => true);
  }

  /// Whether chat [chatId]'s agent's turn can be stopped for it to compact
  /// (S708): told at once in a turn it took a step in, one it runs still
  /// too, else once its first step there is over, or that turn is; or, once
  /// its pause no longer [waits] for that, of the step it's on then, as one
  /// its minute cuts. Stopped before that step, Claude and
  /// Grok put the message that began its turn back in their box, out of
  /// their session, where a `/compact` would join it (the probe, on 2.1.358
  /// and 2.0.25).
  Future<bool> untilCuttable(
    int chatId, {
    required bool Function() waits,
  }) async {
    await _untilFollowed(chatId, waits: waits);
    await list.readToEnd(chatId);
    if (list.tookStep(chatId)) return true;
    final screen = await _screenFor(chatId);
    // One that began its first command while its screen was read has just
    // begun it: that command has its minute (S751).
    final step = screen == null ? _toldStep(chatId) : _onScreen(chatId, screen);
    if (step == AgentStep.call) return true;
    bool over() =>
        list.tookStep(chatId) || (agents.recordOf(chatId)?.turnOver ?? true);
    await _until(chatId, waits: waits, over: over);
    return over() || await _inStep(chatId);
  }

  /// Returns once chat [chatId]'s transcript is followed, what its open turn
  /// holds read, or once its pause no longer [waits] (S768).
  Future<void> _untilFollowed(
    int chatId, {
    required bool Function() waits,
  }) async {
    if (list.hasTail(chatId) || !waits()) return;
    final done = Completer<void>();
    void look() {
      if (!done.isCompleted && (list.hasTail(chatId) || !waits())) {
        done.complete();
      }
    }

    void end() {
      if (!done.isCompleted) done.complete();
    }

    final follows = <StreamSubscription<Object?>>[
      list.tailMoves.listen((moved) {
        if (moved == chatId) look();
      }, onDone: end),
      agents.moved.listen((event) {
        if (event.chatId == chatId) look();
      }, onDone: end),
    ];
    try {
      await done.future;
    } finally {
      for (final follow in follows) {
        unawaited(follow.cancel());
      }
    }
  }

  /// Whether chat [chatId]'s agent took a step in its turn, or runs its
  /// first: Grok's transcript holds a call once it ended alone, and its
  /// words to hc name it.
  Future<bool> _inStep(int chatId) async {
    await list.readToEnd(chatId);
    return list.tookStep(chatId) || await _stepOf(chatId) == AgentStep.call;
  }

  /// Returns once chat [chatId]'s agent is on no step and [over] says so
  /// too, or once its pause no longer [waits]. What it's on is read again as
  /// its transcript, its words or its record move, never on a timer.
  Future<void> _until(
    int chatId, {
    required bool Function() waits,
    required bool Function() over,
  }) async {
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
        final screen = await _screenFor(chatId);
        // Told in one go with [over]: a command that began while its screen
        // was read is the step it's on (S751).
        final step = _step(chatId, screen: screen);
        final stepOver = switch (step) {
          AgentStep.none => landed || !writes || !_works(chatId),
          AgentStep.message => landed,
          AgentStep.call || AgentStep.compaction => false,
        };
        if (stepOver && over()) return;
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
  Future<AgentStep> _stepOf(int chatId) async =>
      _step(chatId, screen: await _screenFor(chatId));

  /// The screen that tells what chat [chatId]'s agent is on, where nothing
  /// else does.
  Future<_Screen?> _screenFor(int chatId) async {
    if (_toldStep(chatId) != null) return null;
    final agent = agents.agentOf(chatId)!;
    final text = (await agents.screen(agent.id)).text;
    return (
      text: text,
      asked: await list.transcripts.askedInTurn(chatId),
    );
  }

  /// What chat [chatId]'s agent is on, by what's told of it as of now, else
  /// by [screen], read a moment before. With neither, what's told of it moved
  /// since that read: it's on something, until it's read again.
  AgentStep _step(int chatId, {required _Screen? screen}) =>
      _toldStep(chatId) ??
      (screen == null ? AgentStep.call : _onScreen(chatId, screen));

  /// What [screen], chat [chatId]'s agent's, shows it's on.
  AgentStep _onScreen(int chatId, _Screen screen) => programOf(
    agents.agentOf(chatId)!.kind,
  )!.stepOn(screen.text, asked: screen.asked);

  /// What hc's word of chat [chatId]'s agent and its transcript tell it's on:
  /// null when its screen alone does.
  AgentStep? _toldStep(int chatId) {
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
    return program.stepIn(status.message);
  }

  /// Whether hc says chat [chatId]'s agent works.
  bool _works(int chatId) =>
      agents.agentOf(chatId)?.status?.state == AgentState.working;

  static bool _isMessage(ChatItem item) =>
      item.kind == ChatItemKind.assistantText ||
      item.kind == ChatItemKind.progressNote;
}
