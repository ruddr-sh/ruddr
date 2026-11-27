import 'dart:convert';

import '../agents/settings_file.dart';

/// Claude's own settings at [path], `~/.claude/settings.json`: its JSON
/// object.
SettingsFile<Map<Object?, Object?>> claudeSettingsFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(path: path, parse: _jsonObject, empty: const {}, log: log);

/// The JSON object [text] holds. Throws [FormatException] for any other
/// text.
Map<Object?, Object?> _jsonObject(String text) => switch (jsonDecode(text)) {
  final Map<Object?, Object?> settings => settings,
  _ => throw const FormatException('it is not a JSON object'),
};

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

/// Claude's own settings (S98, §22): its `model` and `effortLevel`, and
/// its auto-compact windows ([ClaudeWindows]), in its [file],
/// `~/.claude/settings.json`.
final class ClaudeSettings implements AgentSettings {
  ClaudeSettings(this.file) : _windows = ClaudeWindows(settings: file);

  final SettingsFile<Map<Object?, Object?>> file;
  final ClaudeWindows _windows;

  @override
  ({String? model, String? effort}) get named => (
    model: settingText(file.current['model']),
    effort: settingText(file.current['effortLevel']),
  );

  @override
  int? windowOf(String? model) => _windows.of(model);
}
