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
  const ItemEntry(
    this.item, {
    this.transient = false,
    this.context,
    this.peer,
    this.runsNoCommand = false,
  });

  final ChatItem item;

  /// A call that runs no command of its own, as a Codex `exec` script that
  /// polls a running one with write_stdin (S58): drawn running as any call,
  /// but never the row's running call, which keeps the command it waits on.
  final bool runsNoCommand;

  /// The other Claude session a message from it, or a message to it,
  /// names (S49): its process, and its socket, for the server to find its
  /// chat.
  final PeerSession? peer;

  /// Drawn only until its call ends ([CallEnded] with its `toolCallId`):
  /// Codex's call lines, whose CommandExecution item carries the result.
  final bool transient;

  /// The agent's context the line tells, as Claude's assistant lines do.
  final ContextReading? context;
}

/// Another Claude session, as a peer message names it: its process and its
/// socket.
typedef PeerSession = ({int? pid, String? socket});

/// The agent's context as a line tells it (SPEC §22): its size in
/// [tokens], and, when the line names them, the [model] it ran on and the
/// [window] it is measured against.
final class ContextReading {
  const ContextReading({
    required this.tokens,
    required this.at,
    this.model,
    this.window,
  });

  final int tokens;
  final DateTime at;

  /// Claude's model, whose auto-compact window the settings may set.
  final String? model;

  /// Codex's model window.
  final int? window;
}

/// A line that draws nothing and tells the agent's context: Codex's
/// `token_count`.
final class ContextEntry extends TranscriptEntry {
  const ContextEntry(this.reading);

  final ContextReading reading;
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
/// hc, a notice: Claude Code's own of a background task's end, or hc's
/// own, or the server's typed note (§25). Only yours shows queued; the
/// others hold their place in the queue (SPEC §9.4).
final class Enqueued extends TranscriptEntry {
  const Enqueued({
    required this.text,
    required this.at,
    this.fromAgent = false,
    this.notice = false,
    this.taskNotice = false,
    this.typedNote = false,
    this.boxLines = 1,
  });

  final String text;
  final DateTime at;

  /// Whether another agent sent it.
  final bool fromAgent;

  /// Whether it is a notice: Claude Code's of a background task's end, or
  /// hc's own.
  final bool notice;

  /// Whether it is Claude Code's notice of a background task's end, which
  /// Up never pulls back into the input (S57's probe).
  final bool taskNotice;

  /// The lines it takes in Claude's input box once Up pulls it back: each
  /// of its lines, and each paste one, as `[Pasted text #1 +5 lines]`
  /// (S57's probe).
  final int boxLines;

  /// Whether it is the server's typed note of your notes and answers on a
  /// decision (isTypedNote): never your message.
  final bool typedNote;

  /// Whether it is yours, so it shows queued.
  bool get yours => !fromAgent && !notice && !typedNote;
}

/// A message leaves the queue (S56): the oldest (Claude's `dequeue`), taken
/// at the turn's end or into the turn an Esc stopped; or, with [text], the
/// first queued of that text: taken mid-turn (`remove`), or pulled back into
/// the input to edit (`popAll`, one per message). The line that draws it, if
/// any, comes on its own.
final class Dequeued extends TranscriptEntry {
  const Dequeued({this.text, this.pulled = false});

  /// The text of the message that leaves, as its [Enqueued.text] has it;
  /// null for the oldest.
  final String? text;

  /// Whether Up pulled it back into the input (`popAll`, S57): no line
  /// draws it, and it may come back as a new message.
  final bool pulled;
}
