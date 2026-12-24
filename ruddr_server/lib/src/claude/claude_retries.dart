import 'claude_settings.dart';

/// How many times Claude tries a request again before it stops its turn
/// (S716; Claude Code's docs, errors.md, *Tune retry behavior*): with none
/// named, 2.1.358 tries a lost connection 22 times, for 61 minutes, its
/// screen alone saying so, where 2.1.332 stopped after 10, in 3 (S710's live
/// run). Every launch names 10, so its turn stops as soon as it did, and
/// Ruddr's line and its own tries take over from there (agents.md, *Auto
/// resume*), as for a provider at capacity.
abstract final class ClaudeRetries {
  /// The variable that names how many.
  static const variable = 'CLAUDE_CODE_MAX_RETRIES';

  /// What a launch's environment gives Claude for them: 10, unless your own
  /// settings in Claude's [home] name the variable in their `env`. One your
  /// login shell's profile exports is set after this one, so it wins too.
  static Map<String, String> namedFor(String? home) =>
      claudeEnvNames(claudeSettingsIn(home), variable)
      ? const {}
      : const {variable: '10'};
}
