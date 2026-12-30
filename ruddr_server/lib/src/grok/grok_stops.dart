import '../generated/protocol.dart';
import '../transcripts/turn_failures.dart';

/// How Grok's turn stops beyond its login (S359; agents.md, Auto resume;
/// other-agents.md, How it stops), as Grok 2.0.9 stops one (S359's probe):
/// it tries a failed request again in its turn itself, telling hc it works
/// with words of its own, "Connection failed | Retrying (2/10)", then says
/// `error` in its words of why. Neither its store, its session's files nor
/// its own transcript hold anything of that turn. Its words tell the cause
/// ([grokCauseOf]); its login's refusal is its sign-in, hc's block on
/// `auth`, which its transcript's `stop` line reads (S318).
///
/// - **A lost connection:** "Connection failed: Check your network and
///   try again.", after ten tries over minutes; and a connection that went
///   silent, as a computer's that slept: "Connection stalled", "No response
///   from the model" and "Request timed out" (S866, read in its binary's
///   titles, never met).
/// - **Capacity:** "Server error (500): Something went wrong on our side.
///   Wait a minute and send again.", or "Service unavailable (503)"; and a
///   rate limit, whose error is its provider's own words, after its tries'
///   "Rate limited | Retrying (1/15)": Grok counts a full service as one.
/// - **A model its plan doesn't include** (S506's probe, 2.0.21): "GPT-6
///   Luna is not included in your weekly usage: Buy credits or switch to a
///   Grok model to continue.", at once, with no try, its own screen
///   offering Switch to Grok 4.7, Buy Credits and Try Again. Ruddr answers
///   none of them: the chat waits for your pick of another model.
/// - **None Ruddr resumes:** "Response truncated: The model hit its output
///   limit.", and any other.
///
/// Words of Grok's own ([isGroksStop]) decide, any title it has: only a
/// provider's words, as its rate limit's, leave the cause to its words
/// while it tried ([grokStopAt]).
InterruptionCause? grokCauseOf(String? words) => switch (words) {
  null => null,
  _ when grokModelNotInPlan(words) != null => InterruptionCause.notInPlan,
  _
      when words.startsWith('Connection failed') ||
          words.startsWith('Connection stalled') ||
          words.startsWith('No response from the model') ||
          words.startsWith('Request timed out') =>
    InterruptionCause.connection,
  _
      when words.startsWith('Server error (') ||
          words.startsWith('Service unavailable') ||
          words.startsWith('Rate limited') =>
    InterruptionCause.capacity,
  _ => null,
};

/// The titles Grok 2.0.9 gives a failed request, as its binary holds them:
/// its error reads as its title, then its status in brackets or none, a
/// colon and why, as "Server error (500): Something went wrong on our
/// side.".
const _grokTitles = [
  'Authentication temporarily unavailable',
  'Server error',
  'Connection failed',
  'No response from the model',
  'Empty response',
  'Couldn\'t read the response',
  'Rate limited',
  'Response truncated',
  'Connection stalled',
  'Request failed',
  'Bad request',
  'Request denied',
  'Not found',
  'Request timed out',
  'Conflict',
  'Request too large',
  'Service unavailable',
];

final _grokStop = RegExp(
  '^(?:${_grokTitles.map(RegExp.escape).join('|')})(?: \\([^)]*\\))?:',
);

/// Whether [words] are Grok's own words of a failed request, one of its
/// titles first, or of a model its plan doesn't include; not its
/// provider's.
bool isGroksStop(String? words) =>
    words != null &&
    (_grokStop.hasMatch(words) || grokModelNotInPlan(words) != null);

/// The model Grok's [words] say its plan doesn't include, by the name it
/// gives it, as "GPT-6 Luna" (S506's probe, 2.0.21); null for any other
/// words.
String? grokModelNotInPlan(String? words) =>
    _notInPlan.firstMatch(words ?? '')?[1];

final _notInPlan = RegExp(r'^(.+?) is not included in your weekly usage\b');

/// Why Grok's turn stopped at hc's error [rest] (S359;
/// AgentProgram.stopAtError): the cause hc's words tell when they're
/// Grok's own, as its output limit's tell none; else, a provider's words,
/// the cause its words while it tried tell. In hc's words, when hc said
/// it.
TurnFailure grokStopAt(ErrorRest rest) => TurnFailure(
  at: rest.at,
  cause: isGroksStop(rest.words)
      ? grokCauseOf(rest.words)
      : grokCauseOf(rest.worked),
  words: rest.words,
  model: grokModelNotInPlan(rest.words),
);
