import '../generated/protocol.dart';
import '../transcripts/turn_failures.dart';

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
/// failure of no cause Ruddr resumes. Its words are the error's `message`
/// (S244).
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
  return TurnFailure(
    at: at,
    cause: cause,
    words: switch (error['message']) {
      final String words when words.trim().isNotEmpty => words,
      _ => null,
    },
  );
}
