import 'claude_settings.dart' show claudeSettingsFile;

/// Claude's suggestion of your next message (S680; Claude Code's docs,
/// interactive-mode.md, *Prompt suggestions*): after a turn, Claude drafts
/// one in a background request of its own and draws it grey in its
/// terminal's box, which Ruddr's box never shows. Its variable set to
/// `false` turns them off, over the `promptSuggestionEnabled` setting
/// (env-vars.md, its row).
abstract final class ClaudeSuggestions {
  /// The variable that turns them off with `false`.
  static const variable = 'CLAUDE_CODE_ENABLE_PROMPT_SUGGESTION';

  /// What a launch's environment gives Claude for them: off, unless your
  /// own settings in Claude's [home] say otherwise in words ([chosenIn]). A
  /// variable your login shell's profile exports is set after this one, so
  /// it wins too.
  static Map<String, String> offIn(String? home) =>
      chosenIn(home) ? const {} : const {variable: 'false'};

  /// Whether your own settings in Claude's [home], its `settings.json`
  /// ([claudeSettingsFile]), choose them in words: `promptSuggestionEnabled`
  /// true, or their `env` naming [variable]. Read as each launch is made,
  /// so a choice reaches the next launch.
  ///
  /// `/config`'s Prompt suggestions writes no such words: on, it takes its
  /// `false` out of the file, which then reads as one that never chose, so
  /// they stay off.
  static bool chosenIn(String? home) => switch (claudeSettingsFile(
    home == null ? null : '$home/settings.json',
  ).current) {
    {'promptSuggestionEnabled': true} => true,
    {'env': final Map<Object?, Object?> env} => env.containsKey(variable),
    _ => false,
  };
}
