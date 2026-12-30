/// The minute an agent that waits resumes at, as every place says it (L619;
/// agents.md, *Auto resume*): one rule for the server, which keeps it on a
/// wait's line, and the app, which draws it.
library;

/// When an agent resumes that waits until [until], the reset its usage limit
/// waits for, null for none: at Ruddr's next try, [nextTryAt], a minute past
/// that reset; or, where Ruddr answered its limit's question at [answeredAt],
/// at that reset, as the agent resumes by itself then, long before Ruddr's
/// own try, unless that try comes first, as you resumed it (S855). One that
/// [moves] to another subscription is Ruddr's to resume, answered or not.
/// Null for no time known.
DateTime? resumeMinute({
  required DateTime? until,
  required DateTime? nextTryAt,
  required DateTime? answeredAt,
  required bool moves,
}) {
  final byItself =
      until != null &&
      answeredAt != null &&
      !moves &&
      until.isAfter(answeredAt) &&
      !(nextTryAt?.isBefore(until) ?? false);
  return byItself ? until : nextTryAt ?? until;
}
