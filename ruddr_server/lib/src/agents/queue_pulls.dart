import 'dart:async';

import '../generated/protocol.dart';
import '../reads_aside.dart' show ReadsOver;
import '../refusals.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/transcript_service.dart';
import 'agent_programs.dart';
import 'agent_service.dart';
import 'server_hc.dart';

/// Up in an empty composer takes a chat's queued messages back into it, as
/// Up does in Claude's own box (S57, shell.md's "Up takes the queue back").
///
/// A pull takes its agent's queue back into its empty box, then empties
/// the box, in one `terminal.keys` call, with the keys its agent's part
/// gives (AgentProgram.queuePull): Claude's Up, then Ctrl+U and Backspace
/// in pairs. What it answers comes from the transcript's lines, never from
/// the box.
final class QueuePulls {
  QueuePulls({
    required this.agents,
    required this.transcripts,
    this.accountWait = const Duration(seconds: 2),
    this.boxWait = const Duration(milliseconds: 500),
    this.boxEvery = const Duration(milliseconds: 100),
  });

  final AgentService agents;
  final TranscriptService transcripts;

  /// How long a pull waits for each message queued at Up to be accounted
  /// for, pulled or taken; one still unaccounted then counts as pulled, as
  /// Up takes the whole queue. Its lines came in 0.14 s (S57's probe).
  final Duration accountWait;

  /// How long a pull reads Claude's screen for an empty box, every
  /// [boxEvery]: a message hc just typed sits in the box until Claude takes
  /// it into its queue, within 0.1 s (S57's probe).
  final Duration boxWait;
  final Duration boxEvery;

  /// The empty lines a pull's emptying clears past those it expects back:
  /// what Up recalls from history when nothing came back, a prompt of a
  /// line or a few.
  static const spareLines = 6;

  /// Pulls chat [chatId]'s queued messages back, as Up does in Claude's box,
  /// and answers your messages that came back, oldest first, each as you
  /// sent it (SPEC §9.4, pastes whole), joined with a line break as
  /// Claude's box holds them, with the images they carried (S72): each
  /// one's words as its queued item shows them, Claude's placeholders left
  /// out. Claude's box is left empty. Answers null when none came back:
  /// the agent took them first, or nothing of yours was queued, and then
  /// no key is pressed.
  ///
  /// Another agent's message, the server's typed note or hc's notice that
  /// Up pulled back with yours is typed back at once, in order
  /// ([AgentService.typeBack]); one Ruddr didn't type, as Claude's own,
  /// isn't (S220). One pull at a time: a second waits for the first, then
  /// takes what of yours was queued since.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for a chat whose agent's queue isn't verified, as
  /// Codex's ([AgentCan.queuePull]); `stopped` with no live agent;
  /// `blocked` while a dialog is open, as Up would move its choice;
  /// `failed` when Claude's box holds text typed in its terminal, or the
  /// screen shows no box; `unavailable` when hc can't be reached.
  Future<PulledMessages?> pull(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    final program = programOf(chat.agentKind);
    final queue = program?.queuePull;
    if (program == null || queue == null) {
      final name = program?.name ?? 'Its agent';
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$name\'s queue isn\'t verified: Up takes nothing back yet',
      );
    }
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) {
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId has no live agent',
        says: 'This chat has no agent running.',
      );
    }
    return agents.pulling(
      agent.id,
      () => _pull(chatId, agent.id, program.name, queue),
    );
  }

  Future<PulledMessages?> _pull(
    int chatId,
    String agentId,
    String name,
    QueuePull queue,
  ) async {
    // The chat's one tail, its rail's, from where it stands (S520): what
    // was queued is never read back again for a pull.
    final tail = await transcripts.tailOf(chatId);
    if (tail == null) {
      // Its agent runs on: the server stops.
      if (transcripts.isStopping) throw ReadsOver();
      throw refusal(
        AgentErrorKind.stopped,
        'chat $chatId has no live agent',
        says: 'This chat has no agent running.',
      );
    }
    // What left the queue once Up was on its way, and whether Up pulled it.
    final left = <QueuedMessage, bool>{};
    var pressing = false;
    void Function()? moved;
    final subscription = tail.events.listen((event) {
      if (!pressing) return;
      if (event case TailDequeued(:final message, :final pulled)) {
        left[message] = pulled;
        moved?.call();
      }
    });
    try {
      if (tail.queued.isEmpty) return null;
      // A dialog's screen holds no box: it answers blocked at once, and
      // again should one open as the box empties.
      _refuseBlocked(chatId, agentId);
      await _emptyBox(agentId, name, queue);
      _refuseBlocked(chatId, agentId);
      // Up takes what is queued now, but a background task's notice.
      final queued = [
        for (final message in tail.queuedMessages)
          if (!message.taskNotice) message,
      ];
      if (!queued.any((message) => message.item != null)) return null;
      final accounted = Completer<void>();
      moved = () {
        if (!accounted.isCompleted && queued.every(left.containsKey)) {
          accounted.complete();
        }
      };
      pressing = true;
      final lines = queued.fold(0, (sum, message) => sum + message.boxLines);
      await agents.pressAll(agentId, queue.keysFor(lines + spareLines));
      moved();
      // Its queue goes with its agent, which accounts for none of it then.
      await Future.any([
        accounted.future,
        agents.gateway.whileRuns(agentId, within: accountWait),
      ]);
      // Each queued at Up that Up pulled or that never left, then any
      // other it pulled, in the order they came.
      final pulled = [
        for (final message in queued)
          if (left[message] ?? true) message,
        for (final MapEntry(key: message, value: wasPulled) in left.entries)
          if (wasPulled && !queued.contains(message)) message,
      ];
      final yours = [
        for (final message in pulled) ?message.item,
      ];
      // Another agent's and the server's, each by itself where Claude's box
      // joined them, to yours too (L103, S697), go back into the agent; one
      // Ruddr didn't type, as Claude's own, goes with Up (S220).
      await agents.typeBack(chatId, agentId, [
        for (final message in pulled)
          if (message.typedAgain) ...message.others,
      ]);
      return yours.isEmpty
          ? null
          : PulledMessages(
              text: [for (final item in yours) item.text ?? ''].join('\n'),
              images: [for (final item in yours) ...?item.images],
            );
    } finally {
      await subscription.cancel();
      await tail.close();
    }
  }

  /// Throws [AgentException] `blocked` while a dialog is open in chat
  /// [chatId]'s agent [agentId]: Up would move its choice.
  void _refuseBlocked(int chatId, String agentId) {
    if (agents.agentOf(chatId)?.status?.state == AgentState.blocked) {
      throw refusal(
        AgentErrorKind.blocked,
        'a dialog is open in $agentId: Up would move its choice',
        says: 'Its agent is asking something. Answer it first.',
      );
    }
  }

  /// Waits, up to [boxWait], for the box of [name], the agent on
  /// [agentId]'s screen, to be empty, as [queue] reads it. Throws
  /// [AgentException] `failed` when it holds text throughout, as one typed
  /// in its terminal does, or when the screen shows no box.
  Future<void> _emptyBox(String agentId, String name, QueuePull queue) async {
    final waited = Stopwatch()..start();
    while (true) {
      final box = queue.boxOn((await agents.screen(agentId)).text);
      if (box != null && box.isEmpty) return;
      if (waited.elapsed >= boxWait) {
        throw refusal(
          AgentErrorKind.failed,
          box == null
              ? '$name\'s box isn\'t on $agentId\'s screen'
              : '$name\'s box holds text typed in its terminal',
          says: box == null
              ? '$name\'s box isn\'t on its screen. Try again.'
              : '$name\'s box holds text typed in its terminal. Clear it there first.',
        );
      }
      await Future<void>.delayed(boxEvery);
    }
  }
}
