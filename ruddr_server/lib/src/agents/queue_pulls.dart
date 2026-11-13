import 'dart:async';

import '../generated/protocol.dart';
import '../transcripts/chat_tail.dart';
import '../transcripts/transcript_service.dart';
import 'agent_service.dart';

/// Up in an empty composer takes a chat's queued messages back into it, as
/// Up does in Claude's own box (S57, shell.md's "Up takes the queue back").
///
/// A pull presses Up in Claude's empty box, then empties the box, in one
/// `terminal.keys` call: Up pulls every queued prompt back into the input,
/// one `popAll` line each, and Ctrl+U and Backspace, in pairs, clear it
/// line by line, and do nothing on an empty box (S57's probes). What it
/// answers comes from the transcript's lines, never from the box.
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
  /// ([AgentService.typeBack]). One pull at a time: a second waits for the
  /// first, then takes what of yours was queued since.
  ///
  /// Throws [AgentException]: `notFound` for a chat this server doesn't
  /// have; `invalid` for a Codex chat, whose queue isn't verified; `stopped`
  /// with no live agent; `blocked` while a dialog is open, as Up would move
  /// its choice; `failed` when Claude's box holds text typed in its
  /// terminal, or the screen shows no box; `unavailable` when hc can't be
  /// reached.
  Future<PulledMessages?> pull(int chatId) async {
    if (!agents.isLoaded) await agents.loaded;
    final chat = agents.chat(chatId);
    if (chat == null) {
      throw AgentException(
        kind: AgentErrorKind.notFound,
        message: 'no chat $chatId',
      );
    }
    if (chat.agentKind == AgentKind.codex) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'Codex\'s queue isn\'t verified: Up takes nothing back yet',
      );
    }
    final agent = agents.agentOf(chatId);
    if (agent == null || !agent.live) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no live agent',
      );
    }
    return agents.pulling(agent.id, () => _pull(chatId, agent.id));
  }

  Future<PulledMessages?> _pull(int chatId, String agentId) async {
    final tail = await transcripts.follow(chatId);
    if (tail == null) {
      throw AgentException(
        kind: AgentErrorKind.stopped,
        message: 'chat $chatId has no live agent',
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
      await tail.ready;
      if (tail.queued.isEmpty) return null;
      // A dialog's screen holds no box: it answers blocked at once, and
      // again should one open as the box empties.
      _refuseBlocked(chatId, agentId);
      await _emptyBox(agentId);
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
      await agents.pressAll(agentId, [
        'up',
        for (var i = 0; i < lines + spareLines; i++) ...['ctrl+u', 'backspace'],
      ]);
      moved();
      await accounted.future.timeout(accountWait, onTimeout: () {});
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
      // Another agent's, and what Claude's box joined to yours of another
      // agent's or the server's (L103), go back into the agent.
      await agents.typeBack(chatId, agentId, [
        for (final message in pulled)
          if (message.item == null) message.text else ?message.joined,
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
      throw AgentException(
        kind: AgentErrorKind.blocked,
        message: 'a dialog is open in $agentId: Up would move its choice',
      );
    }
  }

  /// Waits, up to [boxWait], for Claude's box on [agentId]'s screen to be
  /// empty. Throws [AgentException] `failed` when it holds text throughout,
  /// as one typed in its terminal does, or when the screen shows no box.
  Future<void> _emptyBox(String agentId) async {
    final waited = Stopwatch()..start();
    while (true) {
      final box = claudeBox((await agents.screen(agentId)).text);
      if (box != null && box.isEmpty) return;
      if (waited.elapsed >= boxWait) {
        throw AgentException(
          kind: AgentErrorKind.failed,
          message: box == null
              ? 'Claude\'s box isn\'t on $agentId\'s screen'
              : 'Claude\'s box holds text typed in its terminal',
        );
      }
      await Future<void>.delayed(boxEvery);
    }
  }
}

/// Claude's hint in its empty box while messages are queued (2.1.322).
const _queueHint = 'Press up to edit queued messages';

/// The text in Claude's input box on [screen], as hc reads it (S57's
/// probe): the lines between the box's two rules, its `❯` and each line's
/// indent left out. Empty for an empty box, Claude's hint for its queue
/// included; null when the screen shows no box.
String? claudeBox(String screen) {
  bool isRule(String line) {
    final text = line.trim();
    return text.length >= 10 && text.startsWith('─') && text.endsWith('─');
  }

  final lines = screen.split('\n');
  final rules = [
    for (final (index, line) in lines.indexed)
      if (isRule(line)) index,
  ];
  if (rules.length < 2) return null;
  final inside = lines.sublist(rules[rules.length - 2] + 1, rules.last);
  final first = inside.firstOrNull?.trimLeft();
  if (first == null || !first.startsWith('❯')) return null;
  final text = [
    first.substring(1),
    ...inside.skip(1),
  ].map((line) => line.trim()).join('\n').trim();
  return text == _queueHint ? '' : text;
}
