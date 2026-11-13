import '../agents/settings_file.dart';

/// Claude's auto-compact window for a model (SPEC §22), as Claude's own
/// [settings] set it: `modelSettings.<model>.autoCompactWindow` for the
/// model a transcript's assistant entries name, else the top-level
/// `autoCompactWindow`, else none. The server only reads the file, again
/// whenever its size or modification time changes, and never copies it.
final class ClaudeWindows {
  ClaudeWindows({required this.settings});

  /// `~/.claude/settings.json` ([claudeSettingsFile]).
  final SettingsFile<Map<Object?, Object?>> settings;

  /// The window for [model], in tokens, or null when the settings set none.
  int? of(String? model) {
    final current = settings.current;
    if (current['modelSettings'] case final Map<Object?, Object?> models) {
      if (models[model] case final Map<Object?, Object?> settings) {
        if (_window(settings['autoCompactWindow']) case final window?) {
          return window;
        }
      }
    }
    return _window(current['autoCompactWindow']);
  }

  static int? _window(Object? value) =>
      value is int && value > 0 ? value : null;
}
