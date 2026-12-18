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
    this.since,
    this.resetsAt,
    this.window,
    this.line,
    this.words,
    this.model,
  });

  final InterruptionCause? cause;
  final DateTime at;

  /// When its turn first failed, for an agent that tries in its turn
  /// itself before it stops, as Antigravity (S359): its first try's line,
  /// from which its run's line stands for each of its tries, none of them
  /// Ruddr's; its next try still counts from [at]. Null for [at].
  final DateTime? since;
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

  /// The model its account's plan doesn't include, as the agent names it,
  /// for a failure of `notInPlan` (S506): Grok's "GPT-6 Luna"; null for
  /// any other.
  final String? model;

  /// This failure, told by the line that draws item [id], in the agent's
  /// [words] when given.
  TurnFailure toldBy(String id, {String? words}) => TurnFailure(
    at: at,
    cause: cause,
    since: since,
    resetsAt: resetsAt,
    window: window,
    line: id,
    words: words ?? this.words,
    model: model,
  );
}

/// What hc's `error` rest tells of a turn that failed, for an agent whose
/// transcript writes no end of such a turn (S359; AgentProgram.stopAtError):
/// when hc said it, [at]; hc's words then, [words], and its last words
/// while that turn worked, [worked], null for none; and the lines of its
/// own failures the turn drew since it began, in order, [tries], each
/// marked with the cause its adapter read ([ChatItem.failureCause]).
typedef ErrorRest = ({
  DateTime at,
  String? words,
  String? worked,
  List<ChatItem> tries,
});
