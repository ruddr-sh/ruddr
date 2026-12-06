import '../generated/protocol.dart';
import '../transcripts/turn_failures.dart';

/// How Antigravity's turn stops (S359; agents.md, Auto resume;
/// other-agents.md, How it stops), as agy 1.5.25 stops one (S359's probe):
/// it tries a failed request again in its turn itself, nine times over
/// minutes, its screen saying "Model unavailable (attempt 8/9), retrying in
/// 20s…". Each failed try but the last is a step of its transcript's,
/// `ERROR_MESSAGE`, its `error` agy's words of the request's failure, "API
/// error (attempt 1): request failed: Post …: connect: connection refused"
/// ([antigravityCauseOf]). Its turn's end writes no step: hc says `error`,
/// in agy's words, "There was a network issue connecting to the server,
/// please try again.", and stays so until the next message, which ends it
/// ([antigravityStopAt]).
///
/// The cause [words], a try's or hc's, tell, as agy's own reader of its
/// steps reads one: its quota's when they match its pattern,
/// `RESOURCE_EXHAUSTED|quota|\b429\b|exhausted your capacity|rate.?limit`.
/// Of those, a spent quota, which stops its turn at once, "You have
/// exhausted your quota on this model.", is a usage limit, at its window's
/// reset; the others, a per-minute limit it waits out in its turn, are
/// capacity, as a full service is, `503`, `UNAVAILABLE`,
/// `MODEL_CAPACITY_EXHAUSTED` or overloaded. A refused login is
/// `UNAUTHENTICATED` or `401`; a request that reached no server, a lost
/// connection. Any other, as "Your AI credits balance is too low to
/// continue.", is none Ruddr resumes. Null [words] tell none.
InterruptionCause? antigravityCauseOf(String? words) {
  if (words == null) return null;
  if (_login.hasMatch(words)) return InterruptionCause.login;
  if (_quota.hasMatch(words)) {
    return _spent.hasMatch(words)
        ? InterruptionCause.usageLimit
        : InterruptionCause.capacity;
  }
  if (_full.hasMatch(words)) return InterruptionCause.capacity;
  if (_unreached.hasMatch(words)) return InterruptionCause.connection;
  return null;
}

/// agy's own pattern of a step that stopped on its quota.
final _quota = RegExp(
  r'RESOURCE_EXHAUSTED|quota|\b429\b|exhausted your capacity|rate.?limit',
  caseSensitive: false,
);

/// Its quota spent, of what [_quota] matches.
final _spent = RegExp(r'quota|exhausted your capacity', caseSensitive: false);

/// A service too full to answer.
final _full = RegExp(
  r'\b503\b|\bUNAVAILABLE\b|MODEL_CAPACITY_EXHAUSTED|overloaded',
  caseSensitive: false,
);

/// A login the server refused.
final _login = RegExp(r'\bUNAUTHENTICATED\b|\b401\b');

/// A request that reached no server: agy's own words of it at its turn's
/// end, and the network's under its tries'.
final _unreached = RegExp(
  r'network issue connecting to the server|request failed: \w+ "[^"]*": |'
  r'connection refused|connection reset|no such host|network is unreachable|'
  r'i/o timeout|TLS handshake timeout|broken pipe|http2: client connection lost',
  caseSensitive: false,
);

/// Why Antigravity's turn stopped at hc's error [rest] (S359;
/// AgentProgram.stopAtError), when hc said it: the cause of its last try's
/// line, else of hc's words; since its first try, so its run's line stands
/// for each of its tries, which are no tries of Ruddr's; told in hc's
/// words, else its last try's.
TurnFailure antigravityStopAt(ErrorRest rest) {
  final last = rest.tries.lastOrNull;
  return TurnFailure(
    at: rest.at,
    since: rest.tries.firstOrNull?.at,
    cause: last?.failureCause ?? antigravityCauseOf(rest.words),
    line: last?.id,
    words: rest.words ?? last?.text,
  );
}
