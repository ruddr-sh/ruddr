import '../generated/protocol.dart';

/// What one transcript line means to the chat (SPEC §9.4, §9.5): at most one
/// chat item, or a mark the live tail follows.
sealed class TranscriptEntry {
  const TranscriptEntry();
}

/// A line with nothing for the chat.
final class Skipped extends TranscriptEntry {
  const Skipped();
}

/// A line drawn as [item].
final class ItemEntry extends TranscriptEntry {
  const ItemEntry(this.item, {this.transient = false});

  final ChatItem item;

  /// Drawn only until its call ends ([CallEnded] with its `toolCallId`):
  /// Codex's call lines, whose CommandExecution item carries the result.
  final bool transient;
}

/// A call's output that draws nothing itself: it ends the transient item of
/// [callId].
final class CallEnded extends TranscriptEntry {
  const CallEnded(this.callId);

  final String callId;
}

/// The transcript's end-of-turn marker (§9.6): Claude's
/// `system/turn_duration`, Codex's `event_msg/task_complete`.
final class TurnFinished extends TranscriptEntry {
  const TurnFinished({required this.at, this.duration});

  final DateTime at;
  final Duration? duration;
}

/// The chat's title: Claude's `ai-title`, the last one wins.
final class TitleEntry extends TranscriptEntry {
  const TitleEntry(this.title);

  final String title;
}

/// A message sent while the agent works, queued (Claude's
/// `queue-operation` `enqueue`, D11): yours, one another agent sent through
/// hc, or Claude Code's own notice of a background task's end. Only yours
/// shows queued; the others hold their place in the queue (SPEC §9.4).
final class Enqueued extends TranscriptEntry {
  const Enqueued({
    required this.text,
    required this.at,
    this.fromAgent = false,
    this.notice = false,
  });

  final String text;
  final DateTime at;

  /// Whether another agent sent it.
  final bool fromAgent;

  /// Whether it is Claude Code's notice of a background task's end.
  final bool notice;

  /// Whether it is yours, so it shows queued.
  bool get yours => !fromAgent && !notice;
}

/// The queue's oldest message leaves it: taken mid-turn, taken at the turn's
/// end, or put back in the agent's input. The line that draws it, if any,
/// comes on its own.
final class Dequeued extends TranscriptEntry {
  const Dequeued();
}
