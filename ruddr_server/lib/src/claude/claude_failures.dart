import '../generated/protocol.dart';
import '../transcripts/turn_failures.dart';

/// The failure Claude's API error line [json] tells, at [at]; null for a
/// line that isn't one. Claude Code 2.1.330 ends a turn whose request
/// failed, once its own retries gave up, with an assistant line of its own
/// (S146's probe): `isApiErrorMessage`, its model `<synthetic>`, the
/// error's kind in `error`, and its typed cause in `apiError`, which Claude
/// documents and adds to over time:
///
/// - **A lost connection:** `server_error` with `apiError`
///   `connection_failed` (a refused connection, as the probe's dead proxy),
///   `no_response`, `stream_idle_timeout` or `computer_slept`.
/// - **Capacity:** any other `server_error` (a 5xx, overloaded, the
///   client's own timeout), and a `rate_limit` that names no limit of
///   yours.
/// - **A usage limit:** `rate_limit` with `apiError` `usage_limit_reached`,
///   its reset in `apiErrorParams.rate_limit_info.resetsAt`.
/// - **The login:** `authentication_failed`, as the probe's refused key,
///   and the gateway's own sign-in kinds.
///
/// Every other one, as a request too large, a model you can't use, or a
/// limit that needs usage credits, is a failure of no cause Ruddr
/// resumes.
TurnFailure? claudeFailureOf(Map<String, Object?> json, DateTime at) {
  if (json['isApiErrorMessage'] != true) return null;
  final apiError = json['apiError'];
  final cause = switch ((json['error'], apiError)) {
    (
      _,
      'connection_failed' ||
          'no_response' ||
          'stream_idle_timeout' ||
          'computer_slept',
    ) =>
      InterruptionCause.connection,
    ('authentication_failed', _) ||
    (
      _,
      'gateway_signin_required' || 'gateway_session_expired',
    ) => InterruptionCause.login,
    ('rate_limit', 'usage_limit_reached') => InterruptionCause.usageLimit,
    ('rate_limit' || 'server_error', null) => InterruptionCause.capacity,
    _ => null,
  };
  return TurnFailure(
    at: at,
    cause: cause,
    resetsAt: cause == InterruptionCause.usageLimit
        ? _resetOf(json['apiErrorParams'])
        : null,
  );
}

/// The reset a usage limit's `apiErrorParams` names: its
/// `rate_limit_info.resetsAt`, in seconds since the epoch as Claude's rate
/// limits give it, or an ISO 8601 date.
DateTime? _resetOf(Object? params) {
  final reset = switch (params) {
    {'rate_limit_info': {'resetsAt': final Object reset}} => reset,
    _ => null,
  };
  return switch (reset) {
    final num seconds => DateTime.fromMillisecondsSinceEpoch(
      (seconds * 1000).round(),
      isUtc: true,
    ),
    final String text => DateTime.tryParse(text)?.toUtc(),
    _ => null,
  };
}
