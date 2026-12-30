import '../generated/protocol.dart' show ReviewChecksState;

/// How GitHub ends a check (S897): a check run's conclusion, a job's or a
/// run's of Actions, and a commit status's state, in one table for whoever
/// reads one, a pull request's row, its review and a land.
///
/// | GitHub's word | What it says of it | A pull request | A land |
/// |---|---|---|---|
/// | `success` | completed successfully | passed | goes on |
/// | `failure`, a status's `error` | failed | failed | fails |
/// | `timed_out` | timed out | failed | fails |
/// | `startup_failure` | failed during startup | failed | ends, by that word |
/// | `cancelled` | cancelled before it completed | cancelled | ends, cancelled |
/// | `skipped` | skipped, treated as a success | skipped | goes on |
/// | `neutral` | a neutral result, treated as a success | neutral | goes on |
/// | `action_required` | provided required actions | neutral | fails |
/// | `stale` | marked stale, as it took too long | neutral | ends, by that word |
///
/// GitHub's page of a pull request counts one cancelled among those not
/// successful, and names it apart from those that failed. Its words are of
/// docs.github.com, *About status checks*.
enum CheckEnd {
  passed(ReviewChecksState.passed, failsNothing: true),
  failed(ReviewChecksState.failed),
  timedOut(ReviewChecksState.failed),
  neverStarted(ReviewChecksState.failed),
  cancelled(ReviewChecksState.cancelled),
  skipped(ReviewChecksState.skipped, failsNothing: true),
  neutral(ReviewChecksState.neutral, failsNothing: true),
  waitsForHand(ReviewChecksState.neutral),
  stale(ReviewChecksState.neutral);

  const CheckEnd(this.stands, {this.failsNothing = false});

  /// How a pull request's row and its review have it.
  final ReviewChecksState stands;

  /// Whether a run that ended so failed nothing, and a land goes on by it.
  final bool failsNothing;

  /// Whether a job that ended so failed or was cancelled, as a land's findings
  /// tell of it: nothing is known to have failed of one gone stale.
  bool get failsItsRun => !failsNothing && this != stale;

  /// The end GitHub names by [word], as REST writes it or as GraphQL does, in
  /// capitals; null for one that isn't an end, or that this server doesn't
  /// know.
  static CheckEnd? of(Object? word) => switch ('$word'.toLowerCase()) {
    'success' => passed,
    'failure' || 'error' => failed,
    'timed_out' => timedOut,
    'startup_failure' => neverStarted,
    'cancelled' => cancelled,
    'skipped' => skipped,
    'neutral' => neutral,
    'action_required' => waitsForHand,
    'stale' => stale,
    _ => null,
  };
}
