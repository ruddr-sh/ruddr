import '../generated/protocol.dart';

/// A turn that ended short, as its transcript tells why (S146; agents.md,
/// Auto resume): its [cause], one Ruddr resumes, or null for any other
/// failure, which waits for you as before; when it was read, [at]; a
/// usage limit's reset, when the agent names it; and the id of the line of
/// the transcript that told it, when it draws one ([line]).
final class TurnFailure {
  const TurnFailure({required this.at, this.cause, this.resetsAt, this.line});

  final InterruptionCause? cause;
  final DateTime at;
  final DateTime? resetsAt;

  /// The id of the item its line draws, Claude's own words of it: a usage
  /// limit's line takes its place (S204); null for a line that draws none.
  final String? line;

  /// This failure, told by the line that draws item [id].
  TurnFailure toldBy(String id) =>
      TurnFailure(at: at, cause: cause, resetsAt: resetsAt, line: id);
}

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

/// The failure a Codex turn's end tells, `task_complete`'s [error], at
/// [at]; null for a turn that didn't fail. Codex 0.169 ends a failed turn
/// with its `task_complete` holding `error: {message, codex_error_info}`
/// (S146's probe: a refused login came as `{http_connection_failed:
/// {http_status_code: 401}}`), the kind a word or a map of one key:
///
/// - **A lost connection:** a connection or stream kind with no HTTP
///   status. Codex waits for the network itself, mid-turn, so a lost
///   connection seldom ends its turn.
/// - **Capacity:** `server_overloaded`, `internal_server_error`, or a
///   connection or stream kind with a status of 429 or 5xx.
/// - **A usage limit:** `usage_limit_exceeded`; Codex names its reset
///   only in its message's words, so the Providers window gives it.
/// - **The login:** `unauthorized`, or a connection or stream kind with a
///   status of 401.
///
/// Every other kind, as a context window exceeded or a bad request, is a
/// failure of no cause Ruddr resumes.
TurnFailure? codexFailureOf(Object? error, DateTime at) {
  if (error is! Map) return null;
  final info = error['codex_error_info'];
  final (kind, status) = switch (info) {
    final String kind => (kind, null),
    final Map map when map.length == 1 => (
      '${map.keys.single}',
      switch (map.values.single) {
        {'http_status_code': final int status} => status,
        _ => null,
      },
    ),
    _ => (null, null),
  };
  const reaching = {
    'http_connection_failed',
    'response_stream_connection_failed',
    'response_stream_disconnected',
    'response_too_many_failed_attempts',
  };
  final cause = switch (kind) {
    'usage_limit_exceeded' => InterruptionCause.usageLimit,
    'server_overloaded' ||
    'internal_server_error' => InterruptionCause.capacity,
    'unauthorized' => InterruptionCause.login,
    final kind? when reaching.contains(kind) => switch (status) {
      null => InterruptionCause.connection,
      401 => InterruptionCause.login,
      429 => InterruptionCause.capacity,
      final status when status >= 500 => InterruptionCause.capacity,
      _ => null,
    },
    _ => null,
  };
  return TurnFailure(at: at, cause: cause);
}
