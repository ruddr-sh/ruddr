/// What an agent's interruption says (agents.md, *Auto resume*; S146): why its
/// turn ended short, and, once Ruddr leaves it to you, for how long it tried.
/// The one reading the app's cards and rows show and the server writes into a
/// stop's call (S834). It takes plain values, each side's models mapped onto
/// these. Apart from the client's main library, as it holds no protocol.
library;

/// Why an agent's turn ended short, as the server read it from its
/// transcript (S146; agents.md, *Auto resume*): each one Ruddr resumes on
/// its own.
enum InterruptionCause {
  /// The agent couldn't reach its API, or lost it.
  connection,

  /// The provider at capacity.
  capacity,

  /// The account's own usage limit, until its reset.
  usageLimit,

  /// The login the API refused.
  login,

  /// The model it ran on isn't in its agent's plan (S506, A348): Grok's
  /// screen that asks you to buy credits or switch, which Ruddr answers
  /// none of. It waits for you at once, by the model's name as its agent
  /// names it, until you pick another model in it, which Ruddr resumes it
  /// on.
  notInPlan,

  /// A restart stopped it in its turn (S233; startup.md, *The agents after
  /// a restart*): its terminal went with WSL or hc, and the restart paused
  /// it. It goes on from that pause by itself, as an interrupted one does.
  restart,

  /// One a newer server tells that this app doesn't know.
  other,
}

/// Why an interruption of [agent] stopped it, its [cause], by the agent's
/// name (A147): "Lost connection", "Claude is at capacity", "Codex's usage
/// limit ran out", "Claude needs you to sign in again"; a restart's "Stopped by
/// a restart" (A180); a model its plan leaves out, [model], as the agent names
/// it, "GPT-6 Luna isn't in Grok's plan" (A348).
String interruptionCauseWords(
  InterruptionCause cause, {
  required String agent,
  String? model,
}) => switch (cause) {
  InterruptionCause.connection => 'Lost connection',
  InterruptionCause.capacity => '$agent is at capacity',
  InterruptionCause.usageLimit => "$agent's usage limit ran out",
  InterruptionCause.login => '$agent needs you to sign in again',
  InterruptionCause.notInPlan =>
    "${model ?? 'Its model'} isn't in $agent's plan",
  InterruptionCause.restart => 'Stopped by a restart',
  InterruptionCause.other => 'Stopped unexpectedly',
};

/// What an interruption whose model its plan leaves out asks of you, after
/// why it stopped (A348): its stop card's Pick another model opens its
/// agent's card, whose Model row picks it.
const pickAnotherModel = 'pick another model';

/// What an interruption of [agent] that waits for you, its [cause] since
/// [since], says as its stop: "Lost connection for 6 hours", "Claude was at
/// capacity for 6 hours"; for a model its plan leaves out, which waits for
/// you at once, its words then what it asks of you, "GPT-6 Luna isn't in
/// Grok's plan · pick another model" (A348); or for another cause, its words
/// then how long Ruddr tried, until [until].
String gaveUpWords(
  InterruptionCause cause, {
  required String agent,
  String? model,
  required DateTime? since,
  required DateTime? until,
}) {
  final hours = hoursTried(since, until);
  return switch (cause) {
    InterruptionCause.connection => 'Lost connection for $hours',
    InterruptionCause.capacity => '$agent was at capacity for $hours',
    final cause => [
      interruptionCauseWords(cause, agent: agent, model: model),
      switch (cause) {
        InterruptionCause.notInPlan => pickAnotherModel,
        _ => 'no success in $hours',
      },
    ].join(' · '),
  };
}

/// How long Ruddr tried an interruption, from [since] until [until], in whole
/// hours, at least one: "6 hours", which it tries for, where either isn't
/// known.
String hoursTried(DateTime? since, DateTime? until) {
  final hours = since == null || until == null
      ? 6
      : until.difference(since).inMinutes / 60;
  final whole = hours.round() < 1 ? 1 : hours.round();
  return '$whole ${whole == 1 ? 'hour' : 'hours'}';
}
