import '../generated/protocol.dart';

/// A turn that ended short, as its transcript tells why (S146; agents.md,
/// Auto resume): its [cause], one Ruddr resumes, or null for any other
/// failure, which waits for you as before; when it was read, [at]; a
/// usage limit's reset, and which of its windows ran out ([window]), when
/// the agent names them; the id of the line of the transcript that told
/// it, when it draws one ([line]); and the agent's own words of it
/// ([words]).
final class TurnFailure {
  const TurnFailure({
    required this.at,
    this.cause,
    this.resetsAt,
    this.window,
    this.line,
    this.words,
  });

  final InterruptionCause? cause;
  final DateTime at;
  final DateTime? resetsAt;

  /// A usage limit's window, as the agent's own line labels it (S219): its
  /// five hours or its week; null when it names none.
  final UsageWindowKind? window;

  /// The id of the item its line draws, Claude's own words of it: a usage
  /// limit's line takes its place (S204); null for a line that draws none.
  final String? line;

  /// The agent's own words of it, whole, as its line or its turn's end
  /// tells them: a lost connection's line shows the latest as its tip
  /// (S244). Null for none.
  final String? words;

  /// This failure, told by the line that draws item [id], in the agent's
  /// [words] when given.
  TurnFailure toldBy(String id, {String? words}) => TurnFailure(
    at: at,
    cause: cause,
    resetsAt: resetsAt,
    window: window,
    line: id,
    words: words ?? this.words,
  );
}
